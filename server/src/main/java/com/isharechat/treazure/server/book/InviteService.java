package com.isharechat.treazure.server.book;

import com.isharechat.treazure.server.common.ApiException;
import com.isharechat.treazure.server.config.TreazureProperties;
import com.isharechat.treazure.server.util.Hashing;
import com.isharechat.treazure.server.util.UuidV7;
import java.security.SecureRandom;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.Optional;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * 一次性邀请码：8 位、7 天有效、限 1 次；同账本同一时刻只有一张有效码（uq_book_invite_live）。
 * 服务端只存哈希（HMAC-SHA256，密钥来自配置），明文只在创建响应里返回一次。
 */
@Service
public class InviteService {

    /** 去掉易混淆字符（0/O/1/I），降低口头传递与手输错误。 */
    private static final String ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";

    private final JdbcTemplate jdbc;
    private final BookGuard guard;
    private final BookEventRepository events;
    private final TreazureProperties props;
    private final SecureRandom random = new SecureRandom();

    public InviteService(JdbcTemplate jdbc, BookGuard guard, BookEventRepository events, TreazureProperties props) {
        this.jdbc = jdbc;
        this.guard = guard;
        this.events = events;
        this.props = props;
    }

    @Transactional
    public InviteCreated createInvite(UUID bookId, UUID userId) {
        guard.lockBook(bookId);
        guard.requireBookAlive(bookId);
        guard.requireOwner(bookId, userId);

        // 重新生成必须先作废旧码（同一事务内 UPDATE 再 INSERT），否则 uq_book_invite_live 冲突
        jdbc.update("UPDATE book_invites SET revoked_at = NOW() WHERE book_id = ? AND revoked_at IS NULL", bookId);

        String code = generateCode();
        UUID inviteId = UuidV7.randomUuid();
        Instant expiresAt = Instant.now().plus(props.getInvite().getTtl());
        jdbc.update("""
                INSERT INTO book_invites (id, book_id, code_hash, role, created_by, max_uses, used_count, expires_at)
                VALUES (?, ?, ?, 'EDITOR', ?, ?, 0, ?)
                """, inviteId, bookId, hashCode(code), userId, props.getInvite().getMaxUses(), Timestamp.from(expiresAt));

        return new InviteCreated(inviteId, code, "EDITOR", expiresAt);
    }

    @Transactional
    public void revokeInvite(UUID bookId, UUID inviteId, UUID userId) {
        guard.lockBook(bookId);
        guard.requireBookAlive(bookId);
        guard.requireOwner(bookId, userId);
        int n = jdbc.update("UPDATE book_invites SET revoked_at = NOW() WHERE id = ? AND book_id = ? AND revoked_at IS NULL",
                inviteId, bookId);
        if (n == 0) {
            throw ApiException.of(HttpStatus.NOT_FOUND, "INVITE_NOT_FOUND", "邀请码不存在或已作废");
        }
    }

    @Transactional
    public AcceptInviteResponse accept(String rawCode, UUID userId) {
        String code = rawCode == null ? "" : rawCode.trim().toUpperCase();
        InviteRow invite = findByCode(code)
                .orElseThrow(() -> ApiException.of(HttpStatus.NOT_FOUND, "INVITE_NOT_FOUND", "邀请码无效"));

        // 硬规则：成员状态变更先锁账本行
        guard.lockBook(invite.bookId());
        guard.requireBookAlive(invite.bookId());

        if (invite.revokedAt() != null) {
            throw ApiException.of(HttpStatus.FORBIDDEN, "INVITE_REVOKED", "邀请码已作废");
        }
        if (invite.expiresAt().isBefore(Instant.now())) {
            throw ApiException.of(HttpStatus.FORBIDDEN, "INVITE_EXPIRED", "邀请码已过期");
        }
        if (invite.usedCount() >= invite.maxUses()) {
            throw ApiException.of(HttpStatus.FORBIDDEN, "INVITE_EXHAUSTED", "邀请码已被使用");
        }
        if (!"EDITOR".equals(invite.role())) {
            // OWNER 邀请码只用于转让流程，加入接口一律不接受
            throw ApiException.of(HttpStatus.FORBIDDEN, "FORBIDDEN_ROLE", "该邀请码不能用于加入账本");
        }

        Optional<MemberRow> existing = guard.findMember(invite.bookId(), userId);
        if (existing.isPresent() && "ACTIVE".equals(existing.get().status())) {
            throw ApiException.of(HttpStatus.FORBIDDEN, "ALREADY_MEMBER", "你已经是该账本的成员");
        }
        int activeMembers = guard.countActiveMembers(invite.bookId());
        if (activeMembers >= props.getLimits().getMaxMembersPerBook()) {
            throw ApiException.of(HttpStatus.FORBIDDEN, "QUOTA_EXCEEDED",
                    "账本成员数已达上限 " + props.getLimits().getMaxMembersPerBook())
                    .with("limit", props.getLimits().getMaxMembersPerBook());
        }

        jdbc.update("""
                INSERT INTO book_members (book_id, user_id, role, status, invited_by, invited_at, joined_at, updated_at)
                VALUES (?, ?, 'EDITOR', 'ACTIVE', ?, NOW(), NOW(), NOW())
                ON CONFLICT (book_id, user_id) DO UPDATE
                SET role = 'EDITOR', status = 'ACTIVE', invited_by = EXCLUDED.invited_by, invited_at = NOW(),
                    joined_at = NOW(), left_at = NULL, removed_by = NULL, updated_at = NOW()
                """, invite.bookId(), userId, invite.createdBy());

        jdbc.update("UPDATE book_invites SET used_count = used_count + 1, revoked_at = NOW() WHERE id = ?", invite.id());

        events.appendMemberEvent(invite.bookId(), userId, "JOINED", userId,
                "{\"role\":\"EDITOR\",\"via\":\"INVITE\"}");
        events.appendBookEvent(invite.bookId(), "MEMBER_JOINED", "{\"user_id\":\"" + userId + "\"}");

        return jdbc.query("SELECT sync_epoch, current_seq FROM book_sync_state WHERE book_id = ?",
                        (rs, n) -> new AcceptInviteResponse(invite.bookId(), "EDITOR", rs.getInt(1), rs.getLong(2),
                                activeMembers + 1),
                        invite.bookId())
                .stream().findFirst()
                .orElseThrow(() -> ApiException.of(HttpStatus.NOT_FOUND, "BOOK_NOT_FOUND", "账本不存在"));
    }

    private Optional<InviteRow> findByCode(String code) {
        if (code.isEmpty()) {
            return Optional.empty();
        }
        return jdbc.query("""
                SELECT id, book_id, role, created_by, max_uses, used_count, expires_at, revoked_at
                FROM book_invites WHERE code_hash = ?
                """,
                (rs, n) -> new InviteRow(
                        rs.getObject("id", UUID.class),
                        rs.getObject("book_id", UUID.class),
                        rs.getString("role"),
                        rs.getObject("created_by", UUID.class),
                        rs.getInt("max_uses"),
                        rs.getInt("used_count"),
                        rs.getTimestamp("expires_at").toInstant(),
                        rs.getTimestamp("revoked_at") == null ? null : rs.getTimestamp("revoked_at").toInstant()),
                hashCode(code)).stream().findFirst();
    }

    private String hashCode(String code) {
        String pepper = props.getInvite().getPepper();
        if (pepper == null || pepper.isBlank()) {
            pepper = props.getJwt().getSecret();
        }
        return Hashing.hmacSha256Hex(pepper, code);
    }

    private String generateCode() {
        int len = props.getInvite().getCodeLength();
        StringBuilder sb = new StringBuilder(len);
        for (int i = 0; i < len; i++) {
            sb.append(ALPHABET.charAt(random.nextInt(ALPHABET.length())));
        }
        return sb.toString();
    }

    private record InviteRow(UUID id, UUID bookId, String role, UUID createdBy, int maxUses, int usedCount,
                             Instant expiresAt, Instant revokedAt) {
    }
}
