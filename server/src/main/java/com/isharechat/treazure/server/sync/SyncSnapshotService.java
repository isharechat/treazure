package com.isharechat.treazure.server.sync;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.isharechat.treazure.server.common.ApiException;
import com.isharechat.treazure.server.config.TreazureProperties;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

/**
 * GET /books/{book_id}/sync/snapshot（02 §5）：全量有效数据分页下载。
 *
 * - 分页键 (表序号, id)，表顺序 books → accounts → categories → transactions；
 * - 每页返回行的当前最新状态；水位 snapshot_watermark 固化在签名游标里，
 *   客户端下载完毕后 last_sync_seq = snapshot_watermark，再从该水位补一轮增量 Pull（P0 #7）；
 * - 墓碑规则：transactions 只含存活行，父表连同墓碑一起下发（P0 #10：存活账单可以引用已软删除的账户 / 分类）；
 * - 成员表 / 邀请码 / 转让 / 冲突 / 事件一律不出现在快照里。
 */
@Service
public class SyncSnapshotService {

    private final JdbcTemplate jdbc;
    private final SyncGuard guard;
    private final SyncTx tx;
    private final SyncRows rows;
    private final TreazureProperties props;
    private final ObjectMapper mapper;

    public SyncSnapshotService(JdbcTemplate jdbc, SyncGuard guard, SyncTx tx, SyncRows rows,
                               TreazureProperties props, ObjectMapper mapper) {
        this.jdbc = jdbc;
        this.guard = guard;
        this.tx = tx;
        this.rows = rows;
        this.props = props;
        this.mapper = mapper;
    }

    public Map<String, Object> snapshot(UUID bookId, UUID userId, int epoch, String cursor, Integer limitParam) {
        int limit = limitParam == null ? props.getSync().getSnapshotDefaultLimit()
                : Math.min(Math.max(limitParam, 1), props.getSync().getSnapshotMaxLimit());

        return tx.inReadOnly(() -> {
            SyncGuard.BookState state = guard.readState(bookId);
            guard.requireEpoch(bookId, state, epoch);
            guard.requireActiveMember(bookId, userId);

            int startOrder = 0;
            UUID afterId = null;
            long watermark = state.currentSeq();
            if (cursor != null && !cursor.isBlank()) {
                SnapshotCursor.Decoded decoded =
                        SnapshotCursor.decode(mapper, props.getJwt().getSecret(), bookId, cursor);
                if (decoded.epoch() != state.epoch()
                        || decoded.watermark() < 0
                        || decoded.watermark() > state.currentSeq()) {
                    throw invalidCursor();
                }
                startOrder = decoded.tableOrder();
                afterId = decoded.rowId();
                watermark = decoded.watermark();
            }

            List<Map<String, Object>> out = new ArrayList<>();
            int remaining = limit;
            int lastOrder = -1;
            UUID lastId = null;
            for (int order = startOrder; order < SyncTable.values().length && remaining > 0; order++) {
                SyncTable table = SyncTable.byOrder(order);
                UUID after = order == startOrder ? afterId : null;
                for (Map<String, Object> db : queryPage(table, bookId, after, remaining)) {
                    out.add(rows.toSyncRow(table, db));
                    remaining--;
                    lastOrder = order;
                    lastId = (UUID) db.get("id");
                }
            }

            boolean hasMore = remaining == 0 && lastId != null && probeMore(bookId, lastOrder, lastId);
            String nextCursor = hasMore
                    ? SnapshotCursor.encode(mapper, props.getJwt().getSecret(), bookId, lastOrder, lastId,
                            watermark, state.epoch())
                    : null;

            Map<String, Object> body = new LinkedHashMap<>();
            body.put("epoch", state.epoch());
            body.put("snapshot_watermark", watermark);
            body.put("rows", out);
            body.put("next_cursor", nextCursor);
            body.put("has_more", hasMore);
            return body;
        });
    }

    private List<Map<String, Object>> queryPage(SyncTable table, UUID bookId, UUID afterId, int limit) {
        StringBuilder sql = new StringBuilder(rows.selectWithActors(table));
        sql.append(" WHERE ").append(table == SyncTable.BOOKS ? "t.id = ?" : "t.book_id = ?");
        List<Object> args = new ArrayList<>();
        args.add(bookId);
        if (afterId != null) {
            sql.append(" AND t.id > ?");
            args.add(afterId);
        }
        if (table == SyncTable.TRANSACTIONS) {
            sql.append(" AND t.is_deleted = FALSE");
        }
        sql.append(" ORDER BY t.id LIMIT ?");
        args.add(limit);
        return jdbc.queryForList(sql.toString(), args.toArray());
    }

    private boolean probeMore(UUID bookId, int lastOrder, UUID lastId) {
        for (int order = lastOrder; order < SyncTable.values().length; order++) {
            SyncTable table = SyncTable.byOrder(order);
            StringBuilder sql = new StringBuilder("SELECT 1 FROM " + table.tableName() + " t WHERE ")
                    .append(table == SyncTable.BOOKS ? "t.id = ?" : "t.book_id = ?");
            List<Object> args = new ArrayList<>();
            args.add(bookId);
            if (order == lastOrder) {
                sql.append(" AND t.id > ?");
                args.add(lastId);
            }
            if (table == SyncTable.TRANSACTIONS) {
                sql.append(" AND t.is_deleted = FALSE");
            }
            sql.append(" LIMIT 1");
            if (!jdbc.query(sql.toString(), (rs, n) -> 1, args.toArray()).isEmpty()) {
                return true;
            }
        }
        return false;
    }

    /** 供还原阶段 2 复用的一致性读取（与本接口同口径）。 */
    public Map<String, Object> snapshotWatermark(UUID bookId) {
        SyncGuard.BookState state = guard.readState(bookId);
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("epoch", state.epoch());
        body.put("snapshot_watermark", state.currentSeq());
        return body;
    }

    static ApiException invalidCursor() {
        return ApiException.of(HttpStatus.BAD_REQUEST, "INVALID_CURSOR", "快照游标无效或已过期");
    }
}
