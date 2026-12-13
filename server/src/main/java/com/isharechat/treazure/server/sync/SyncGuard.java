package com.isharechat.treazure.server.sync;

import com.isharechat.treazure.server.book.BookGuard;
import com.isharechat.treazure.server.book.MemberRow;
import com.isharechat.treazure.server.common.ApiException;
import java.sql.Timestamp;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

/**
 * 同步接口的公共前置：账本存在性、纪元校验、成员资格。
 *
 * 顺序（02 §3，不可调换）：锁账本行 → 纪元 → 成员资格与角色 → 幂等缓存 → 逐行。
 * 账本已软删除时一律 404 BOOK_NOT_FOUND（成员本地保留只读副本，云端不再有任何读写）。
 */
@Component
public class SyncGuard {

    public record BookState(int epoch, long currentSeq, long minValidSeq) {
    }

    private final JdbcTemplate jdbc;
    private final BookGuard bookGuard;
    private final SyncMetrics metrics;

    public SyncGuard(JdbcTemplate jdbc, BookGuard bookGuard, SyncMetrics metrics) {
        this.jdbc = jdbc;
        this.bookGuard = bookGuard;
        this.metrics = metrics;
    }

    /** 锁内读取同步控制行；账本不存在或已软删除 → 404。 */
    public BookState lockState(UUID bookId) {
        BookState state = jdbc.query("""
                SELECT s.sync_epoch, s.current_seq, s.min_valid_seq, b.is_deleted
                FROM book_sync_state s JOIN books b ON b.id = s.book_id
                WHERE s.book_id = ? FOR UPDATE OF s
                """,
                (rs, n) -> {
                    if (rs.getBoolean("is_deleted")) {
                        throw ApiException.of(HttpStatus.NOT_FOUND, "BOOK_NOT_FOUND", "账本已删除");
                    }
                    return new BookState(rs.getInt("sync_epoch"), rs.getLong("current_seq"), rs.getLong("min_valid_seq"));
                }, bookId).stream().findFirst()
                .orElseThrow(() -> ApiException.of(HttpStatus.NOT_FOUND, "BOOK_NOT_FOUND", "账本不存在或已硬删除"));
        return state;
    }

    /** 无锁读取同步控制行（只读事务内使用）。 */
    public BookState readState(UUID bookId) {
        return jdbc.query("""
                SELECT s.sync_epoch, s.current_seq, s.min_valid_seq, b.is_deleted
                FROM book_sync_state s JOIN books b ON b.id = s.book_id
                WHERE s.book_id = ?
                """,
                (rs, n) -> {
                    if (rs.getBoolean("is_deleted")) {
                        throw ApiException.of(HttpStatus.NOT_FOUND, "BOOK_NOT_FOUND", "账本已删除");
                    }
                    return new BookState(rs.getInt("sync_epoch"), rs.getLong("current_seq"), rs.getLong("min_valid_seq"));
                }, bookId).stream().findFirst()
                .orElseThrow(() -> ApiException.of(HttpStatus.NOT_FOUND, "BOOK_NOT_FOUND", "账本不存在或已硬删除"));
    }

    /** 纪元校验：409 带 server_epoch 与 last_epoch_change（409 文案的数据来源）。 */
    public void requireEpoch(UUID bookId, BookState state, int clientEpoch) {
        if (state.epoch() != clientEpoch) {
            metrics.epochMismatch(bookId, clientEpoch, state.epoch());
            throw ApiException.of(HttpStatus.CONFLICT, "EPOCH_MISMATCH", "账本纪元已变更，需要重新对齐")
                    .with("server_epoch", state.epoch())
                    .with("last_epoch_change", lastEpochChange(bookId));
        }
    }

    public MemberRow requireActiveMember(UUID bookId, UUID userId) {
        try {
            return bookGuard.requireActiveMember(bookId, userId);
        } catch (ApiException e) {
            metrics.forbidden(bookId, e.code());
            throw e;
        }
    }

    public MemberRow requireOwner(UUID bookId, UUID userId) {
        MemberRow member = requireActiveMember(bookId, userId);
        if (!member.isOwner()) {
            metrics.forbidden(bookId, "FORBIDDEN_ROLE");
            throw ApiException.of(HttpStatus.FORBIDDEN, "FORBIDDEN_ROLE", "该操作仅账本所有者可执行");
        }
        return member;
    }

    /** last_epoch_change：reason / changed_by / display_name / changed_at / snapshot_id。 */
    public Map<String, Object> lastEpochChange(UUID bookId) {
        return jdbc.query("""
                SELECT s.last_epoch_change_reason, s.last_epoch_changed_by, u.display_name,
                       s.last_epoch_changed_at, s.last_epoch_snapshot_id
                FROM book_sync_state s LEFT JOIN users u ON u.id = s.last_epoch_changed_by
                WHERE s.book_id = ?
                """,
                (rs, n) -> {
                    String reason = rs.getString("last_epoch_change_reason");
                    if (reason == null) {
                        return null;
                    }
                    Map<String, Object> change = new LinkedHashMap<>();
                    change.put("reason", reason);
                    change.put("changed_by_user_id", rs.getObject("last_epoch_changed_by", UUID.class));
                    change.put("changed_by_display_name", rs.getString("display_name"));
                    Timestamp at = rs.getTimestamp("last_epoch_changed_at");
                    change.put("changed_at", at == null ? null : at.toInstant().toString());
                    change.put("snapshot_id", rs.getObject("last_epoch_snapshot_id", UUID.class));
                    return change;
                }, bookId).stream().filter(java.util.Objects::nonNull).findFirst().orElse(null);
    }
}
