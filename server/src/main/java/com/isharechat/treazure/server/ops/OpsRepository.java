package com.isharechat.treazure.server.ops;

import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

/** 运维任务的 SQL 落点（全部可审计、可压测；与 01 文档运维任务 1–4 一一对应）。 */
@Repository
public class OpsRepository {

    public record BookOpenConflicts(UUID bookId, long openCount) {
    }

    private final JdbcTemplate jdbc;

    public OpsRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /** 运维任务 1：批次幂等表清理（7 天）。 */
    public int deleteOldPushBatches(Instant cutoff) {
        return jdbc.update("DELETE FROM sync_push_batches WHERE created_at < ?", Timestamp.from(cutoff));
    }

    public int deleteExpiredRefreshTokens(Instant cutoff) {
        return jdbc.update("DELETE FROM refresh_tokens WHERE expires_at < ?", Timestamp.from(cutoff));
    }

    /** 运维任务 4：合并记录保留 90 天；OPEN 冲突绝不清理。 */
    public int deleteOldConflicts(Instant cutoff) {
        return jdbc.update("""
                DELETE FROM sync_conflicts
                WHERE status <> 'OPEN' AND COALESCE(resolved_at, created_at) < ?
                """, Timestamp.from(cutoff));
    }

    public int deleteOldBookEvents(Instant cutoff) {
        return jdbc.update("DELETE FROM book_events WHERE created_at < ?", Timestamp.from(cutoff));
    }

    public int deleteOldMemberEvents(Instant cutoff) {
        return jdbc.update("DELETE FROM book_member_events WHERE created_at < ?", Timestamp.from(cutoff));
    }

    public int deleteOldRevokedInvites(Instant cutoff) {
        return jdbc.update("DELETE FROM book_invites WHERE created_at < ? AND revoked_at IS NOT NULL",
                Timestamp.from(cutoff));
    }

    /** OPEN 冲突只增不减，必须监控未决数量。 */
    public List<BookOpenConflicts> openConflictCounts() {
        return jdbc.query("""
                SELECT book_id, count(*) AS open_count FROM sync_conflicts
                WHERE status = 'OPEN' GROUP BY book_id ORDER BY open_count DESC
                """, (rs, n) -> new BookOpenConflicts(rs.getObject("book_id", UUID.class), rs.getLong("open_count")));
    }

    public List<UUID> listActiveBooks() {
        return jdbc.query("SELECT id FROM books WHERE is_deleted = FALSE",
                (rs, n) -> rs.getObject(1, UUID.class));
    }
}
