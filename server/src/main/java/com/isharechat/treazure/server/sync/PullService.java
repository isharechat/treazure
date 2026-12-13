package com.isharechat.treazure.server.sync;

import com.isharechat.treazure.server.common.ApiException;
import com.isharechat.treazure.server.config.TreazureProperties;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

/**
 * GET /books/{book_id}/sync/pull（02 §4）。
 *
 * REPEATABLE READ READ ONLY + high_watermark：四张表按 sync_seq 归并，
 * 分页不会越过任何未提交或未看到的 seq（P0 #6）。
 * 游标超前 / 过期返回 force_full_resync，客户端走 Snapshot（P0 #12）。
 */
@Service
public class PullService {

    private final JdbcTemplate jdbc;
    private final SyncGuard guard;
    private final SyncTx tx;
    private final SyncRows rows;
    private final SyncMetrics metrics;
    private final TreazureProperties props;

    public PullService(JdbcTemplate jdbc, SyncGuard guard, SyncTx tx, SyncRows rows,
                       SyncMetrics metrics, TreazureProperties props) {
        this.jdbc = jdbc;
        this.guard = guard;
        this.tx = tx;
        this.rows = rows;
        this.metrics = metrics;
        this.props = props;
    }

    public Map<String, Object> pull(UUID bookId, UUID userId, int epoch, long cursor, Integer limitParam) {
        if (cursor < 0) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "cursor 不能为负");
        }
        int limit = limitParam == null ? props.getSync().getPullDefaultLimit()
                : Math.min(Math.max(limitParam, 1), props.getSync().getPullMaxLimit());

        return tx.inReadOnly(() -> {
            SyncGuard.BookState state = guard.readState(bookId);
            guard.requireEpoch(bookId, state, epoch);
            guard.requireActiveMember(bookId, userId);

            Map<String, Object> body = new LinkedHashMap<>();
            body.put("epoch", state.epoch());
            body.put("high_watermark", state.currentSeq());

            String resyncReason = null;
            if (cursor > state.currentSeq()) {
                resyncReason = "CURSOR_AHEAD";
            } else if (cursor < state.minValidSeq()) {
                resyncReason = "CURSOR_EXPIRED";
            }
            if (resyncReason != null) {
                metrics.forceFullResync(bookId, resyncReason, cursor, state.currentSeq(), state.minValidSeq());
                body.put("changes", List.of());
                body.put("next_cursor", cursor);     // 不推进游标
                body.put("has_more", false);
                body.put("force_full_resync", true);
                body.put("resync_reason", resyncReason);
                return body;
            }

            long highWatermark = state.currentSeq();
            List<Map<String, Object>> merged = new ArrayList<>();
            for (SyncTable table : SyncTable.values()) {
                String sql = rows.selectWithActors(table)
                        + " WHERE " + (table == SyncTable.BOOKS ? "t.id = ?" : "t.book_id = ?")
                        + " AND t.sync_seq > ? AND t.sync_seq <= ?"
                        + " ORDER BY t.sync_seq LIMIT ?";
                Object[] args = table == SyncTable.BOOKS
                        ? new Object[]{bookId, cursor, highWatermark, limit}
                        : new Object[]{bookId, cursor, highWatermark, limit};
                for (Map<String, Object> db : jdbc.queryForList(sql, args)) {
                    merged.add(rows.toSyncRow(table, db));
                }
            }
            merged.sort(Comparator.comparingLong(row -> ((Number) row.get("sync_seq")).longValue()));
            if (merged.size() > limit) {
                merged = new ArrayList<>(merged.subList(0, limit));
            }

            long nextCursor;
            boolean hasMore;
            if (merged.size() < limit) {
                nextCursor = highWatermark;
                hasMore = false;
            } else {
                nextCursor = ((Number) merged.getLast().get("sync_seq")).longValue();
                hasMore = nextCursor < highWatermark;
            }

            body.put("changes", merged);
            body.put("next_cursor", nextCursor);
            body.put("has_more", hasMore);
            body.put("force_full_resync", false);
            body.put("resync_reason", null);
            return body;
        });
    }
}
