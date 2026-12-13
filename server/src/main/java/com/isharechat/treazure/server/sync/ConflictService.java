package com.isharechat.treazure.server.sync;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.isharechat.treazure.server.book.BookEventRepository;
import com.isharechat.treazure.server.book.MemberRow;
import com.isharechat.treazure.server.common.ApiException;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

/**
 * 冲突接口（02 §9）：冲突是服务端一等资源，不进 sync_seq 流。
 *
 * - 查询：status=OPEN 与 changed_since 必须都支持，后者让客户端得知「工单在服务端已消失」
 *   （被他人消解 / 还原后 INVALIDATED），否则该行永久冻结。
 * - 消解：单事务、锁内原子写入；必须列出该行全部 OPEN 冲突，否则 409 CONFLICT_SET_CHANGED
 *   （S4：防止「只消解一半，另一方的版本被静默丢弃」）。
 */
@Service
public class ConflictService {

    private static final Logger log = LoggerFactory.getLogger(ConflictService.class);
    private static final Set<String> RESOLUTIONS = Set.of("MERGED", "KEEP_SERVER", "KEEP_INCOMING");
    private static final Set<String> STATUSES = Set.of("OPEN", "RESOLVED", "INVALIDATED");

    private final JdbcTemplate jdbc;
    private final SyncGuard guard;
    private final SyncTx tx;
    private final SyncRows rows;
    private final SyncRowWriter writer;
    private final SyncRowCodec codec;
    private final SyncMetrics metrics;
    private final BookEventRepository events;
    private final ObjectMapper mapper;

    public ConflictService(JdbcTemplate jdbc, SyncGuard guard, SyncTx tx, SyncRows rows, SyncRowWriter writer,
                           SyncRowCodec codec, SyncMetrics metrics, BookEventRepository events,
                           ObjectMapper mapper) {
        this.jdbc = jdbc;
        this.guard = guard;
        this.tx = tx;
        this.rows = rows;
        this.writer = writer;
        this.codec = codec;
        this.metrics = metrics;
        this.events = events;
        this.mapper = mapper;
    }

    public List<Map<String, Object>> list(UUID bookId, UUID userId, int epoch, String status,
                                          Instant changedSince, Integer limit) {
        if (status != null && !status.isBlank() && !STATUSES.contains(status)) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED",
                    "status 必须是 OPEN / RESOLVED / INVALIDATED");
        }
        return tx.inReadOnly(() -> {
            SyncGuard.BookState state = guard.readState(bookId);
            guard.requireEpoch(bookId, state, epoch);
            guard.requireActiveMember(bookId, userId);

            StringBuilder sql = new StringBuilder("""
                    SELECT c.id, c.entity, c.row_id, c.base_version, c.server_version,
                           c.server_row::text AS server_row, c.incoming_fields::text AS incoming_fields,
                           c.pusher_user_id, u.display_name AS pusher_display_name,
                           c.status, c.resolution, c.resolved_by, c.resolved_at, c.invalidated_reason,
                           c.created_at, c.updated_at
                    FROM sync_conflicts c LEFT JOIN users u ON u.id = c.pusher_user_id
                    WHERE c.book_id = ?
                    """);
            List<Object> args = new ArrayList<>();
            args.add(bookId);
            if (status != null && !status.isBlank()) {
                sql.append(" AND c.status = ?");
                args.add(status);
            }
            if (changedSince != null) {
                sql.append(" AND c.updated_at > ?");
                args.add(Timestamp.from(changedSince));
            }
            sql.append(" ORDER BY c.updated_at DESC, c.id DESC LIMIT ?");
            args.add(limit == null ? 200 : Math.min(Math.max(limit, 1), 1000));

            List<Map<String, Object>> result = new ArrayList<>();
            for (Map<String, Object> row : jdbc.queryForList(sql.toString(), args.toArray())) {
                result.add(toView(row));
            }
            return result;
        });
    }

    private Map<String, Object> toView(Map<String, Object> row) {
        Map<String, Object> view = new LinkedHashMap<>();
        view.put("conflict_id", row.get("id"));
        view.put("entity", row.get("entity"));
        view.put("row_id", row.get("row_id"));
        view.put("base_version", row.get("base_version"));
        view.put("server_version", row.get("server_version"));
        view.put("server_row", readJson(row.get("server_row")));
        view.put("incoming_fields", readJson(row.get("incoming_fields")));
        view.put("pusher_user_id", row.get("pusher_user_id"));
        view.put("pusher_display_name", row.get("pusher_display_name"));
        view.put("status", row.get("status"));
        view.put("resolution", row.get("resolution"));
        view.put("resolved_by", row.get("resolved_by"));
        view.put("resolved_at", codec.normalize(row.get("resolved_at")));
        view.put("invalidated_reason", row.get("invalidated_reason"));
        view.put("created_at", codec.normalize(row.get("created_at")));
        view.put("updated_at", codec.normalize(row.get("updated_at")));
        return view;
    }

    public Map<String, Object> resolve(UUID bookId, UUID userId, String deviceId, int epoch,
                                       UUID conflictId, ResolveRequest req) {
        if (req == null || req.resolution() == null || !RESOLUTIONS.contains(req.resolution())) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED",
                    "resolution 必须是 MERGED / KEEP_SERVER / KEEP_INCOMING");
        }
        if (req.expectedServerVersion() == null) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "缺少 expected_server_version");
        }

        return tx.inWrite(bookId, () -> {
            SyncGuard.BookState state = guard.lockState(bookId);
            guard.requireEpoch(bookId, state, epoch);
            MemberRow member = guard.requireActiveMember(bookId, userId);

            Map<String, Object> conflict = jdbc.queryForList("""
                    SELECT id, entity, row_id, status FROM sync_conflicts WHERE id = ? AND book_id = ?
                    """, conflictId, bookId).stream().findFirst()
                    .orElseThrow(() -> ApiException.of(HttpStatus.NOT_FOUND, "CONFLICT_NOT_FOUND", "冲突不存在"));

            if (!"OPEN".equals(conflict.get("status"))) {
                throw setChanged(bookId, "冲突已不是 OPEN 状态");
            }

            SyncTable table = SyncTable.of((String) conflict.get("entity"));
            if (table.skeleton() && !member.isOwner()) {
                metrics.forbidden(bookId, "FORBIDDEN_ROLE");
                throw ApiException.of(HttpStatus.FORBIDDEN, "FORBIDDEN_ROLE", "账本骨架的冲突仅所有者可消解");
            }
            UUID rowId = (UUID) conflict.get("row_id");

            Map<String, Object> existing = rows.load(table, bookId, rowId);
            if (existing == null) {
                throw setChanged(bookId, "冲突引用的行已不存在");
            }
            long currentVersion = ((Number) existing.get("version")).longValue();
            if (currentVersion != req.expectedServerVersion()) {
                throw setChanged(bookId, "服务端版本已变化");
            }

            List<UUID> openIds = jdbc.queryForList("""
                    SELECT id FROM sync_conflicts
                    WHERE book_id = ? AND entity = ? AND row_id = ? AND status = 'OPEN'
                    """, UUID.class, bookId, table.tableName(), rowId);
            Set<UUID> expected = new HashSet<>(req.expectedOpenConflictIds() == null
                    ? List.of() : req.expectedOpenConflictIds());
            if (!expected.equals(new HashSet<>(openIds))) {
                throw setChanged(bookId, "该行 OPEN 冲突集合已变化")
                        .with("open_conflict_ids", openIds);
            }

            Long newVersion = null;
            Long newSeq = null;
            String resolvedFieldsJson = null;
            if (!"KEEP_SERVER".equals(req.resolution())) {
                if (req.fields() == null || !req.fields().isObject()) {
                    throw ApiException.of(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED",
                            "MERGED / KEEP_INCOMING 必须携带 fields");
                }
                JsonNode bookField = req.fields().get("book_id");
                if (bookField != null && !bookField.isNull() && !bookField.asText().equals(bookId.toString())) {
                    throw ApiException.of(HttpStatus.BAD_REQUEST, "CROSS_BOOK_REFERENCE",
                            "fields.book_id 与路径 book_id 不一致");
                }
                newSeq = state.currentSeq() + 1;
                try {
                    newVersion = writer.applyResolvedFields(bookId, userId, deviceId, table, rowId,
                            existing, req.fields(), newSeq);
                } catch (RowRejected rejected) {
                    throw ApiException.of(HttpStatus.BAD_REQUEST, rejected.reason(), rejected.getMessage())
                            .with("detail", rejected.detail());
                } catch (DataIntegrityViolationException e) {
                    throw ApiException.of(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED",
                            "消解字段违反数据约束");
                }
                resolvedFieldsJson = req.fields().toString();
                jdbc.update("UPDATE book_sync_state SET current_seq = ?, updated_at = NOW() WHERE book_id = ?",
                        newSeq, bookId);
            }

            Instant resolvedAt = Instant.now();
            jdbc.update("""
                    UPDATE sync_conflicts
                    SET status = 'RESOLVED', resolution = ?, resolved_fields = ?::jsonb, resolved_by = ?,
                        resolved_at = ?, updated_at = ?
                    WHERE book_id = ? AND entity = ? AND row_id = ? AND status = 'OPEN'
                    """, req.resolution(),
                    resolvedFieldsJson,
                    userId, Timestamp.from(resolvedAt), Timestamp.from(resolvedAt),
                    bookId, table.tableName(), rowId);

            String resolverDisplayName = jdbc.query(
                    "SELECT display_name FROM users WHERE id = ?",
                    (rs, n) -> rs.getString("display_name"), userId).stream().findFirst().orElse(null);

            events.appendBookEvent(bookId, "CONFLICT_RESOLVED", toJson(Map.of(
                    "conflict_id", conflictId.toString(),
                    "entity", table.tableName(),
                    "row_id", rowId.toString(),
                    "resolution", req.resolution(),
                    "by", userId.toString())));

            long finalVersion = newVersion == null ? currentVersion : newVersion;
            Map<String, Object> body = new LinkedHashMap<>();
            body.put("conflict_id", conflictId);
            body.put("status", "RESOLVED");
            body.put("resolution", req.resolution());
            body.put("version", finalVersion);
            body.put("new_version", finalVersion);
            body.put("sync_seq", newSeq);
            body.put("resolved_at", codec.normalize(resolvedAt));
            body.put("resolved_by", userId);
            body.put("resolved_by_display_name", resolverDisplayName);
            log.info("conflict_resolved book_id={} conflict_id={} resolution={}", bookId, conflictId, req.resolution());
            return body;
        });
    }

    private ApiException setChanged(UUID bookId, String message) {
        metrics.conflictSetChanged(bookId, message);
        return ApiException.of(HttpStatus.CONFLICT, "CONFLICT_SET_CHANGED", message);
    }

    private Object readJson(Object value) {
        if (value == null) {
            return null;
        }
        try {
            return mapper.readTree(value.toString());
        } catch (Exception e) {
            throw new IllegalStateException("冲突 JSON 解析失败", e);
        }
    }

    private String toJson(Object value) {
        try {
            return mapper.writeValueAsString(value);
        } catch (Exception e) {
            throw new IllegalStateException("JSON 序列化失败", e);
        }
    }
}
