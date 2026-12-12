package com.isharechat.treazure.server.book;

import com.isharechat.treazure.server.common.ApiException;
import com.isharechat.treazure.server.util.UuidV7;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.UUID;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * 所有者转让：需对方接受才生效；原所有者降为 EDITOR（不自动移除，避免账本失去所有者）。
 * 转移与成员状态变更一样先锁账本行；先降级再升级，uq_book_single_owner 保证不会出现两个 ACTIVE 所有者。
 */
@Service
public class TransferService {

    private final JdbcTemplate jdbc;
    private final BookGuard guard;
    private final BookEventRepository events;

    public TransferService(JdbcTemplate jdbc, BookGuard guard, BookEventRepository events) {
        this.jdbc = jdbc;
        this.guard = guard;
        this.events = events;
    }

    @Transactional
    public TransferRequestView create(UUID bookId, UUID toUserId, UUID userId) {
        guard.lockBook(bookId);
        guard.requireBookAlive(bookId);
        guard.requireOwner(bookId, userId);

        if (toUserId == null || toUserId.equals(userId)) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "INVALID_TARGET", "转让对象无效");
        }
        guard.findMember(bookId, toUserId)
                .filter(m -> "ACTIVE".equals(m.status()))
                .orElseThrow(() -> ApiException.of(HttpStatus.NOT_FOUND, "MEMBER_NOT_FOUND", "转让对象不是该账本的成员"));

        UUID id = UuidV7.randomUuid();
        try {
            jdbc.update("""
                    INSERT INTO book_transfer_requests (id, book_id, from_user_id, to_user_id, status)
                    VALUES (?, ?, ?, ?, 'PENDING')
                    """, id, bookId, userId, toUserId);
        } catch (DuplicateKeyException e) {
            throw ApiException.of(HttpStatus.CONFLICT, "TRANSFER_ALREADY_PENDING", "该账本已有待处理的转让请求");
        }
        return new TransferRequestView(id, bookId, userId, toUserId, "PENDING", Instant.now(), null);
    }

    @Transactional
    public void accept(UUID bookId, UUID requestId, UUID userId) {
        guard.lockBook(bookId);
        guard.requireBookAlive(bookId);
        guard.requireActiveMember(bookId, userId);

        TransferRequestView request = loadPending(bookId, requestId);
        if (!request.toUserId().equals(userId)) {
            throw ApiException.of(HttpStatus.FORBIDDEN, "FORBIDDEN_ROLE", "只有被转让方可以接受转让");
        }
        MemberRow from = guard.findMember(bookId, request.fromUserId())
                .filter(m -> "ACTIVE".equals(m.status()) && m.isOwner())
                .orElseThrow(() -> ApiException.of(HttpStatus.CONFLICT, "TRANSFER_STALE", "发起方已不是账本所有者"));

        int demoted = jdbc.update("""
                UPDATE book_members SET role = 'EDITOR', updated_at = NOW()
                WHERE book_id = ? AND user_id = ? AND role = 'OWNER' AND status = 'ACTIVE'
                """, bookId, from.userId());
        if (demoted != 1) {
            throw ApiException.of(HttpStatus.CONFLICT, "TRANSFER_STALE", "发起方已不是账本所有者");
        }
        int promoted = jdbc.update("""
                UPDATE book_members SET role = 'OWNER', updated_at = NOW()
                WHERE book_id = ? AND user_id = ? AND status = 'ACTIVE'
                """, bookId, userId);
        if (promoted != 1) {
            throw ApiException.of(HttpStatus.CONFLICT, "TRANSFER_STALE", "被转让方已不在账本中");
        }
        jdbc.update("UPDATE book_transfer_requests SET status = 'ACCEPTED', decided_at = NOW() WHERE id = ?", requestId);

        events.appendMemberEvent(bookId, from.userId(), "TRANSFERRED", userId,
                "{\"from_role\":\"OWNER\",\"to_role\":\"EDITOR\"}");
        events.appendMemberEvent(bookId, userId, "TRANSFERRED", userId,
                "{\"from_role\":\"EDITOR\",\"to_role\":\"OWNER\"}");
        events.appendBookEvent(bookId, "OWNER_TRANSFERRED",
                "{\"from\":\"" + from.userId() + "\",\"to\":\"" + userId + "\"}");
    }

    @Transactional
    public void decline(UUID bookId, UUID requestId, UUID userId) {
        guard.lockBook(bookId);
        guard.requireBookAlive(bookId);
        guard.requireActiveMember(bookId, userId);
        TransferRequestView request = loadPending(bookId, requestId);
        if (!request.toUserId().equals(userId)) {
            throw ApiException.of(HttpStatus.FORBIDDEN, "FORBIDDEN_ROLE", "只有被转让方可以拒绝转让");
        }
        jdbc.update("UPDATE book_transfer_requests SET status = 'DECLINED', decided_at = NOW() WHERE id = ?", requestId);
    }

    @Transactional
    public void cancel(UUID bookId, UUID requestId, UUID userId) {
        guard.lockBook(bookId);
        guard.requireBookAlive(bookId);
        guard.requireActiveMember(bookId, userId);
        TransferRequestView request = loadPending(bookId, requestId);
        if (!request.fromUserId().equals(userId)) {
            throw ApiException.of(HttpStatus.FORBIDDEN, "FORBIDDEN_ROLE", "只有发起方可以取消转让");
        }
        jdbc.update("UPDATE book_transfer_requests SET status = 'CANCELLED', decided_at = NOW() WHERE id = ?", requestId);
    }

    private TransferRequestView loadPending(UUID bookId, UUID requestId) {
        return jdbc.query("""
                SELECT id, book_id, from_user_id, to_user_id, status, created_at, decided_at
                FROM book_transfer_requests WHERE id = ? AND book_id = ?
                """,
                (rs, n) -> new TransferRequestView(
                        rs.getObject("id", UUID.class),
                        rs.getObject("book_id", UUID.class),
                        rs.getObject("from_user_id", UUID.class),
                        rs.getObject("to_user_id", UUID.class),
                        rs.getString("status"),
                        rs.getTimestamp("created_at").toInstant(),
                        toInstant(rs.getTimestamp("decided_at"))),
                requestId, bookId).stream().findFirst()
                .map(req -> {
                    if (!"PENDING".equals(req.status())) {
                        throw ApiException.of(HttpStatus.CONFLICT, "TRANSFER_NOT_PENDING", "该转让请求已处理");
                    }
                    return req;
                })
                .orElseThrow(() -> ApiException.of(HttpStatus.NOT_FOUND, "TRANSFER_NOT_FOUND", "转让请求不存在"));
    }

    private static Instant toInstant(Timestamp ts) {
        return ts == null ? null : ts.toInstant();
    }
}
