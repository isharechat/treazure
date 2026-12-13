package com.isharechat.treazure.server.book;

import com.isharechat.treazure.server.common.ApiException;
import com.isharechat.treazure.server.config.TreazureProperties;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

@Service
public class BookService {

    /** 级联软删除的顺序：子表优先。 */
    private enum ChildTable {
        TRANSACTIONS("transactions"),
        CATEGORIES("categories"),
        ACCOUNTS("accounts");

        private final String name;

        ChildTable(String name) {
            this.name = name;
        }
    }

    private final JdbcTemplate jdbc;
    private final BookGuard guard;
    private final BookEventRepository events;
    private final TreazureProperties props;
    private final TransactionTemplate tx;

    public BookService(JdbcTemplate jdbc, BookGuard guard, BookEventRepository events,
                       TreazureProperties props, TransactionTemplate tx) {
        this.jdbc = jdbc;
        this.guard = guard;
        this.events = events;
        this.props = props;
        this.tx = tx;
    }

    /**
     * 账本注册（02 §8.1）：不走 Push，单事务建 books + book_sync_state + book_members(OWNER, ACTIVE) + 审计。
     * 不允许 Push 隐式建账——那等于隐式授予成员资格（S5）。
     */
    public BookRegistrationResult register(RegisterBookRequest req, UUID userId, String deviceId) {
        try {
            return tx.execute(status -> doRegister(req, userId, deviceId));
        } catch (DuplicateKeyException e) {
            // 并发注册同一个 ID：当前事务已回滚，重新读一次现状再判定
            return new BookRegistrationResult(resolveExisting(req.id(), userId), false);
        }
    }

    private BookRegistrationResult doRegister(RegisterBookRequest req, UUID userId, String deviceId) {
        if (bookExists(req.id())) {
            return new BookRegistrationResult(resolveExisting(req.id(), userId), false);
        }
        if (countActiveBooks(userId) >= props.getLimits().getMaxBooksPerUser()) {
            throw ApiException.of(HttpStatus.FORBIDDEN, "QUOTA_EXCEEDED",
                    "账本数已达上限 " + props.getLimits().getMaxBooksPerUser())
                    .with("limit", props.getLimits().getMaxBooksPerUser());
        }

        Instant now = Instant.now();
        Instant createdAt = req.createdAt() != null ? req.createdAt() : now;
        Instant updatedAt = req.updatedAt() != null ? req.updatedAt() : now;
        String currency = req.currency() == null ? "CNY" : req.currency().toUpperCase();
        int sortOrder = req.sortOrder() == null ? 0 : req.sortOrder();

        // 账本行本身是本账本流里的第一条变更，占用 seq = 1
        jdbc.update("""
                INSERT INTO books (id, name, currency, icon, sort_order, version, sync_seq, is_deleted,
                                   created_at, updated_at, server_updated_at, last_device_id, created_by, updated_by)
                VALUES (?, ?, ?, ?, ?, 1, 1, FALSE, ?, ?, NOW(), ?, ?, ?)
                """, req.id(), req.name(), currency, req.icon(), sortOrder,
                Timestamp.from(createdAt), Timestamp.from(updatedAt), deviceId, userId, userId);

        jdbc.update("""
                INSERT INTO book_sync_state (book_id, sync_epoch, current_seq, min_valid_seq)
                VALUES (?, 1, 1, 0)
                """, req.id());

        jdbc.update("""
                INSERT INTO book_members (book_id, user_id, role, status, joined_at, updated_at)
                VALUES (?, ?, 'OWNER', 'ACTIVE', NOW(), NOW())
                """, req.id(), userId);

        events.appendMemberEvent(req.id(), userId, "JOINED", userId,
                "{\"role\":\"OWNER\",\"via\":\"BOOK_REGISTER\"}");

        return new BookRegistrationResult(new BookRegistrationResponse(req.id(), 1, 1, "OWNER"), true);
    }

    private BookRegistrationResponse resolveExisting(UUID bookId, UUID userId) {
        Optional<MemberRow> member = guard.findMember(bookId, userId);
        if (member.isPresent() && "ACTIVE".equals(member.get().status())) {
            return jdbc.query("SELECT sync_epoch, current_seq FROM book_sync_state WHERE book_id = ?",
                            (rs, n) -> new BookRegistrationResponse(bookId, rs.getInt(1), rs.getLong(2), member.get().role()),
                            bookId)
                    .stream().findFirst()
                    .orElseThrow(() -> ApiException.of(HttpStatus.CONFLICT, "BOOK_ID_TAKEN", "账本 ID 已被占用"));
        }
        throw ApiException.of(HttpStatus.CONFLICT, "BOOK_ID_TAKEN", "账本 ID 已被占用");
    }

    private boolean bookExists(UUID bookId) {
        return jdbc.query("SELECT 1 FROM books WHERE id = ?", (rs, n) -> 1, bookId).stream().findFirst().isPresent();
    }

    private long countActiveBooks(UUID userId) {
        Long n = jdbc.queryForObject("""
                SELECT count(*) FROM book_members bm
                JOIN books b ON b.id = bm.book_id
                WHERE bm.user_id = ? AND bm.status = 'ACTIVE' AND b.is_deleted = FALSE
                """, Long.class, userId);
        return n == null ? 0L : n;
    }

    /** GET /api/v1/books：成员关系的唯一真相。 */
    public List<BookSummary> listMyBooks(UUID userId) {
        List<BookSummary> result = new ArrayList<>();
        jdbc.query("""
                SELECT b.id, b.name, b.currency, b.icon, b.sort_order, b.is_deleted,
                       bm.role, bm.status, bm.left_at, bm.removed_by, bm.updated_at AS member_updated_at,
                       s.sync_epoch, s.current_seq,
                       (SELECT count(*) FROM book_members m2 WHERE m2.book_id = b.id AND m2.status = 'ACTIVE') AS member_count
                FROM book_members bm
                JOIN books b ON b.id = bm.book_id
                LEFT JOIN book_sync_state s ON s.book_id = b.id
                WHERE bm.user_id = ?
                ORDER BY b.sort_order, b.id
                """,
                rs -> {
                    UUID bookId = rs.getObject("id", UUID.class);
                    Timestamp leftAt = rs.getTimestamp("left_at");
                    Timestamp memberUpdatedAt = rs.getTimestamp("member_updated_at");
                    Instant removedAt = leftAt != null ? leftAt.toInstant()
                            : ("ACTIVE".equals(rs.getString("status")) ? null : memberUpdatedAt.toInstant());
                    result.add(new BookSummary(
                            bookId,
                            rs.getString("name"),
                            rs.getString("currency"),
                            rs.getString("icon"),
                            rs.getInt("sort_order"),
                            rs.getBoolean("is_deleted"),
                            rs.getString("role"),
                            rs.getString("status"),
                            rs.getInt("member_count"),
                            (Integer) rs.getObject("sync_epoch"),
                            (Long) rs.getObject("current_seq"),
                            removedAt,
                            rs.getObject("removed_by", UUID.class),
                            listMembers(bookId, userId)));
                }, userId);
        return result;
    }

    private List<MemberView> listMembers(UUID bookId, UUID callerId) {
        return jdbc.query("""
                SELECT m.user_id, u.display_name, m.role, m.status
                FROM book_members m
                JOIN users u ON u.id = m.user_id
                WHERE m.book_id = ? AND (m.status IN ('ACTIVE', 'INVITED') OR m.user_id = ?)
                ORDER BY (m.role = 'OWNER') DESC, m.joined_at NULLS LAST, m.user_id
                """,
                (rs, n) -> new MemberView(rs.getObject("user_id", UUID.class), rs.getString("display_name"),
                        rs.getString("role"), rs.getString("status")),
                bookId, callerId);
    }

    /**
     * 删除账本（OWNER）：软删除账本并级联软删除其下账户 / 分类 / 账单。
     * 每一行变更都消耗一个独立 seq，账本行锁持有到 COMMIT，保证 seq 提交顺序与数值顺序一致。
     */
    @Transactional
    public void deleteBook(UUID bookId, UUID userId, String deviceId) {
        long seq = guard.lockBook(bookId);
        guard.requireBookAlive(bookId);
        guard.requireOwner(bookId, userId);

        for (ChildTable table : ChildTable.values()) {
            int n = softDeleteChildren(table, bookId, seq, userId, deviceId);
            seq += n;
        }

        int bookRows = jdbc.update("""
                UPDATE books
                SET is_deleted = TRUE, deleted_at = NOW(), version = version + 1, sync_seq = ?,
                    updated_at = NOW(), server_updated_at = NOW(), last_device_id = ?, updated_by = ?
                WHERE id = ? AND is_deleted = FALSE
                """, seq + 1, deviceId, userId, bookId);
        if (bookRows == 0) {
            throw ApiException.of(HttpStatus.NOT_FOUND, "BOOK_NOT_FOUND", "账本已删除");
        }
        seq += 1;

        jdbc.update("UPDATE book_sync_state SET current_seq = ?, updated_at = NOW() WHERE book_id = ?", seq, bookId);
        jdbc.update("""
                UPDATE book_transfer_requests SET status = 'CANCELLED', decided_at = NOW()
                WHERE book_id = ? AND status = 'PENDING'
                """, bookId);
        jdbc.update("UPDATE book_invites SET revoked_at = NOW() WHERE book_id = ? AND revoked_at IS NULL", bookId);
        events.appendBookEvent(bookId, "BOOK_DELETED", "{\"by\":\"" + userId + "\"}");
    }

    private int softDeleteChildren(ChildTable table, UUID bookId, long baseSeq, UUID userId, String deviceId) {
        String sql = """
                UPDATE %1$s t
                SET is_deleted = TRUE, deleted_at = NOW(), version = t.version + 1, sync_seq = ? + o.rn,
                    updated_at = NOW(), server_updated_at = NOW(), last_device_id = ?, updated_by = ?
                FROM (SELECT id, row_number() OVER (ORDER BY id) AS rn
                      FROM %1$s WHERE book_id = ? AND is_deleted = FALSE) o
                WHERE t.book_id = ? AND t.id = o.id
                """.formatted(table.name);
        return jdbc.update(sql, baseSeq, deviceId, userId, bookId, bookId);
    }
}
