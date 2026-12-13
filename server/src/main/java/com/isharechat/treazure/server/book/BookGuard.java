package com.isharechat.treazure.server.book;

import com.isharechat.treazure.server.common.ApiException;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.Optional;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.stereotype.Component;

/**
 * 账本行锁与成员资格校验。
 *
 * 硬规则（02 §8.4 / S1）：所有成员状态变更与所有同步写入都必须先
 * {@code SELECT ... FROM book_sync_state WHERE book_id = $1 FOR UPDATE}，
 * 成员资格校验必须在同一把锁、同一事务内完成，否则「校验通过 → 写入前被移除」会留下越权写入。
 */
@Component
public class BookGuard {

    private static final RowMapper<MemberRow> MEMBER_MAPPER = (rs, n) -> new MemberRow(
            rs.getObject("book_id", UUID.class),
            rs.getObject("user_id", UUID.class),
            rs.getString("role"),
            rs.getString("status"),
            toInstant(rs.getTimestamp("joined_at")),
            toInstant(rs.getTimestamp("left_at")),
            rs.getObject("removed_by", UUID.class),
            rs.getTimestamp("updated_at").toInstant());

    private final JdbcTemplate jdbc;

    public BookGuard(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /** 锁账本同步控制行；返回当前 current_seq。账本不存在 → 404 BOOK_NOT_FOUND。 */
    public long lockBook(UUID bookId) {
        return jdbc.query("SELECT current_seq FROM book_sync_state WHERE book_id = ? FOR UPDATE",
                        (rs, n) -> rs.getLong(1), bookId)
                .stream().findFirst()
                .orElseThrow(() -> ApiException.of(HttpStatus.NOT_FOUND, "BOOK_NOT_FOUND", "账本不存在或已硬删除"));
    }

    /** 账本已软删除时，成员变更类接口一律拒绝（成员本地保留只读副本）。 */
    public void requireBookAlive(UUID bookId) {
        Boolean deleted = jdbc.query("SELECT is_deleted FROM books WHERE id = ?",
                        (rs, n) -> rs.getBoolean(1), bookId)
                .stream().findFirst()
                .orElseThrow(() -> ApiException.of(HttpStatus.NOT_FOUND, "BOOK_NOT_FOUND", "账本不存在或已硬删除"));
        if (deleted) {
            throw ApiException.of(HttpStatus.NOT_FOUND, "BOOK_NOT_FOUND", "账本已删除");
        }
    }

    public Optional<MemberRow> findMember(UUID bookId, UUID userId) {
        return jdbc.query("""
                SELECT book_id, user_id, role, status, joined_at, left_at, removed_by, updated_at
                FROM book_members WHERE book_id = ? AND user_id = ?
                """, MEMBER_MAPPER, bookId, userId).stream().findFirst();
    }

    /** 成员资格校验；403 与 409 走不同 code，客户端据此走不同通道。 */
    public MemberRow requireActiveMember(UUID bookId, UUID userId) {
        MemberRow m = findMember(bookId, userId).orElseThrow(() ->
                ApiException.of(HttpStatus.FORBIDDEN, "NOT_A_MEMBER", "你不是该账本的成员"));
        switch (m.status()) {
            case "ACTIVE":
                return m;
            case "INVITED":
                throw ApiException.of(HttpStatus.FORBIDDEN, "INVITE_NOT_ACCEPTED", "请先接受邀请");
            case "LEFT":
            case "REMOVED":
                throw ApiException.of(HttpStatus.FORBIDDEN, "MEMBER_REMOVED", "你已退出或被移出该账本")
                        .with("removed_at", m.leftAt() != null ? m.leftAt() : m.updatedAt())
                        .with("removed_by", m.removedBy());
            default:
                throw ApiException.of(HttpStatus.FORBIDDEN, "NOT_A_MEMBER", "你不是该账本的成员");
        }
    }

    public MemberRow requireOwner(UUID bookId, UUID userId) {
        MemberRow m = requireActiveMember(bookId, userId);
        if (!m.isOwner()) {
            throw ApiException.of(HttpStatus.FORBIDDEN, "FORBIDDEN_ROLE", "该操作仅账本所有者可执行");
        }
        return m;
    }

    public int countActiveMembers(UUID bookId) {
        Integer n = jdbc.queryForObject(
                "SELECT count(*) FROM book_members WHERE book_id = ? AND status = 'ACTIVE'", Integer.class, bookId);
        return n == null ? 0 : n;
    }

    private static Instant toInstant(Timestamp ts) {
        return ts == null ? null : ts.toInstant();
    }
}
