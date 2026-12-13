package com.isharechat.treazure.server.sync;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ArrayNode;
import com.fasterxml.jackson.databind.node.ObjectNode;
import com.isharechat.treazure.server.book.BookEventRepository;
import com.isharechat.treazure.server.book.MemberRow;
import com.isharechat.treazure.server.common.ApiException;
import com.isharechat.treazure.server.config.TreazureProperties;
import com.isharechat.treazure.server.util.Hashing;
import com.isharechat.treazure.server.util.UuidV7;
import java.nio.charset.StandardCharsets;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DataAccessException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

/**
 * POST /books/{book_id}/sync/push（02 §3）。
 *
 * 算法顺序不可调换：
 *   1. 锁账本行（book_sync_state FOR UPDATE）
 *   2. 纪元校验（纪元优先于幂等缓存）
 *   3. 成员资格与角色（锁内、同一事务）
 *   4. 幂等缓存（pusher 不符或 request_hash 不符 → 422 BATCH_ID_REUSED）
 *   5. 逐行 SAVEPOINT：授权 → 跨账本 → 字段校验 → 引用校验 → 版本判定
 *   6. 推进 current_seq
 *   7. 写入批次幂等表
 *
 * 一个 Push 批次只属于一本账：任意请求最多锁一行 book_sync_state，不存在多行加锁死锁。
 * 整批 403（成员资格失败）与逐行 REJECTED 走不同通道；权限失败绝不渲染成冲突。
 */
@Service
public class PushService {

    private static final Logger log = LoggerFactory.getLogger(PushService.class);
    private static final String SAVEPOINT = "SAVEPOINT treazure_sync_row";
    private static final String ROLLBACK_TO = "ROLLBACK TO SAVEPOINT treazure_sync_row";
    private static final String RELEASE = "RELEASE SAVEPOINT treazure_sync_row";

    private final JdbcTemplate jdbc;
    private final SyncGuard guard;
    private final SyncTx tx;
    private final SyncRows rows;
    private final SyncRowWriter writer;
    private final SyncRowCodec codec;
    private final SyncMetrics metrics;
    private final BookEventRepository events;
    private final TreazureProperties props;
    private final ObjectMapper mapper;

    public PushService(JdbcTemplate jdbc, SyncGuard guard, SyncTx tx, SyncRows rows, SyncRowWriter writer,
                       SyncRowCodec codec, SyncMetrics metrics, BookEventRepository events,
                       TreazureProperties props, ObjectMapper mapper) {
        this.jdbc = jdbc;
        this.guard = guard;
        this.tx = tx;
        this.rows = rows;
        this.writer = writer;
        this.codec = codec;
        this.metrics = metrics;
        this.events = events;
        this.props = props;
        this.mapper = mapper;
    }

    public Map<String, Object> push(UUID bookId, UUID userId, String deviceId, int headerEpoch,
                                    PushRequest req, long contentLength) {
        validateEnvelope(req, headerEpoch, contentLength);
        String canonical = canonicalRequest(req, headerEpoch);
        if (canonical.getBytes(StandardCharsets.UTF_8).length > props.getSync().getMaxBatchBytes()) {
            throw ApiException.of(HttpStatus.PAYLOAD_TOO_LARGE, "PAYLOAD_TOO_LARGE",
                    "单批次最大 " + props.getSync().getMaxBatchBytes() + " 字节，请拆分批次")
                    .with("max_bytes", props.getSync().getMaxBatchBytes());
        }
        String requestHash = Hashing.sha256Hex(canonical);
        return tx.inWrite(bookId, () -> doPush(bookId, userId, deviceId, headerEpoch, req, requestHash));
    }

    private void validateEnvelope(PushRequest req, int headerEpoch, long contentLength) {
        if (req == null || req.batchId() == null) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "缺少 batch_id");
        }
        if (req.changes() == null) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "缺少 changes");
        }
        if (req.changes().size() > props.getSync().getMaxBatchRows()) {
            throw ApiException.of(HttpStatus.PAYLOAD_TOO_LARGE, "PAYLOAD_TOO_LARGE",
                    "单批次最多 " + props.getSync().getMaxBatchRows() + " 行，请拆分批次")
                    .with("max_rows", props.getSync().getMaxBatchRows());
        }
        if (contentLength > props.getSync().getMaxBatchBytes()) {
            throw ApiException.of(HttpStatus.PAYLOAD_TOO_LARGE, "PAYLOAD_TOO_LARGE",
                    "单批次最大 " + props.getSync().getMaxBatchBytes() + " 字节，请拆分批次")
                    .with("max_bytes", props.getSync().getMaxBatchBytes());
        }
        if (req.epoch() != null && req.epoch() != headerEpoch) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "请求体 epoch 与 X-Sync-Epoch 不一致");
        }
    }

    private String canonicalRequest(PushRequest req, int headerEpoch) {
        ObjectNode root = mapper.createObjectNode();
        root.put("batch_id", req.batchId().toString());
        root.put("epoch", headerEpoch);
        ArrayNode changes = root.putArray("changes");
        for (PushRequest.PushChange change : req.changes()) {
            ObjectNode node = changes.addObject();
            node.put("table", change.table());
            node.put("id", change.id() == null ? null : change.id().toString());
            node.put("base_version", change.baseVersion());
            node.set("fields", change.fields() == null ? mapper.nullNode() : change.fields());
        }
        return codec.canonical(root);
    }

    private Map<String, Object> doPush(UUID bookId, UUID userId, String deviceId, int headerEpoch,
                                       PushRequest req, String requestHash) {
        // 1. 锁账本行
        SyncGuard.BookState state = guard.lockState(bookId);
        // 2. 纪元优先于幂等缓存
        guard.requireEpoch(bookId, state, headerEpoch);
        // 3. 成员资格与角色
        MemberRow member = guard.requireActiveMember(bookId, userId);
        // 4. 幂等缓存
        Map<String, Object> cached = findBatch(bookId, req.batchId());
        if (cached != null) {
            UUID pusher = (UUID) cached.get("pusher_user_id");
            String hash = ((String) cached.get("request_hash")).trim();
            if (!pusher.equals(userId) || !hash.equals(requestHash)) {
                throw ApiException.of(HttpStatus.UNPROCESSABLE_ENTITY, "BATCH_ID_REUSED",
                        "同一 batch_id 携带了不同内容或来自不同推送者，视为毒丸");
            }
            log.info("sync_push_idempotent_hit book_id={} batch_id={}", bookId, req.batchId());
            return readJson(cached.get("payload"));
        }

        // 5. 逐行
        long seq = state.currentSeq();
        List<Map<String, Object>> results = new ArrayList<>();
        Set<String> acceptedInBatch = new HashSet<>();
        for (PushRequest.PushChange change : req.changes()) {
            SyncTable table;
            try {
                table = SyncTable.of(change.table());
            } catch (ApiException e) {
                results.add(rejected(change.table(), change.id(), "VALIDATION_FAILED", "未知的表名"));
                metrics.rejected(bookId, change.table(), change.id(), "VALIDATION_FAILED", "未知的表名");
                continue;
            }

            jdbc.execute(SAVEPOINT);
            boolean release = true;
            try {
                RowOutcome outcome = applyRow(bookId, userId, deviceId, member, table, change, seq, acceptedInBatch);
                results.add(outcome.result());
                if (outcome.accepted()) {
                    seq = outcome.newSeq();
                    acceptedInBatch.add(table.tableName() + ":" + change.id());
                }
            } catch (RowRejected rejected) {
                jdbc.execute(ROLLBACK_TO);
                results.add(rejected(table.tableName(), change.id(), rejected.reason(), rejected.detail()));
                metrics.rejected(bookId, table.tableName(), change.id(), rejected.reason(), rejected.detail());
            } catch (DataAccessException e) {
                if (isLockFailure(e)) {
                    release = false;
                    throw e;   // 锁超时 / 死锁必须整批 503，不能伪装成逐行拒绝
                }
                jdbc.execute(ROLLBACK_TO);
                String detail = "数据库约束拒绝: " + rootMessage(e);
                results.add(rejected(table.tableName(), change.id(), "VALIDATION_FAILED", detail));
                metrics.rejected(bookId, table.tableName(), change.id(), "VALIDATION_FAILED", detail);
            } finally {
                if (release) {
                    jdbc.execute(RELEASE);
                }
            }
        }

        // 6. 推进游标
        if (seq != state.currentSeq()) {
            jdbc.update("UPDATE book_sync_state SET current_seq = ?, updated_at = NOW() WHERE book_id = ?",
                    seq, bookId);
        }

        Map<String, Object> response = new LinkedHashMap<>();
        response.put("epoch", state.epoch());
        response.put("current_seq", seq);
        response.put("results", results);

        // 7. 批次幂等
        jdbc.update("""
                INSERT INTO sync_push_batches (book_id, batch_id, pusher_user_id, device_id, sync_epoch,
                                               request_hash, response_payload)
                VALUES (?, ?, ?, ?, ?, ?, ?::jsonb)
                """, bookId, req.batchId(), userId, deviceId, state.epoch(), requestHash, writeJson(response));

        log.info("sync_push book_id={} batch_id={} rows={} current_seq={}", bookId, req.batchId(),
                req.changes().size(), seq);
        return response;
    }

    private record RowOutcome(Map<String, Object> result, boolean accepted, long newSeq) {
    }

    private RowOutcome applyRow(UUID bookId, UUID userId, String deviceId, MemberRow member, SyncTable table,
                                PushRequest.PushChange change, long seq, Set<String> acceptedInBatch) {
        if (change.id() == null) {
            throw RowRejected.validation("缺少 id");
        }
        if (change.baseVersion() == null || change.baseVersion() < 0) {
            throw RowRejected.validation("base_version 必须是非负整数");
        }
        JsonNode fields = change.fields();
        if (fields == null || !fields.isObject()) {
            throw RowRejected.validation("fields 必须是 JSON 对象");
        }

        // 授权：骨架仅 OWNER（02 §3，S9）
        if (table.skeleton() && !member.isOwner()) {
            throw new RowRejected("FORBIDDEN_ENTITY", table.tableName() + " requires OWNER");
        }
        // 跨账本引用（S6）
        JsonNode bookField = fields.get("book_id");
        if (bookField != null && !bookField.isNull() && !bookField.asText().equals(bookId.toString())) {
            throw new RowRejected("CROSS_BOOK_REFERENCE", "fields.book_id");
        }
        if (table == SyncTable.BOOKS && !change.id().equals(bookId)) {
            throw RowRejected.validation("books 行 id 必须等于路径 book_id");
        }

        // 字段存在性语义：只转换并写入出现的键
        Map<String, Object> provided = writer.convertProvided(table, fields);

        Map<String, Object> existing = rows.load(table, bookId, change.id());
        boolean insert = existing == null;
        if (insert && change.baseVersion() != 0) {
            // CONFLICT / GONE：服务端没有可保留的对端版本，不落 sync_conflicts
            return new RowOutcome(gone(table, change), false, seq);
        }

        // 02 §3 第 5 步：字段校验与引用校验先于版本冲突判断，避免非法行污染 sync_conflicts
        Map<String, Object> effective = insert
                ? writer.insertEffective(table, change.id(), provided)
                : writer.updateEffective(table, existing, provided);
        codec.validateEffective(table, effective, insert);
        writer.checkReferences(bookId, table, effective, acceptedInBatch);

        if (!insert && ((Number) existing.get("version")).longValue() != change.baseVersion()) {
            return new RowOutcome(conflict(bookId, userId, deviceId, table, change), false, seq);
        }

        long newSeq = seq + 1;
        long newVersion = insert ? 1L : ((Number) existing.get("version")).longValue() + 1;
        if (insert) {
            writer.insertRow(bookId, userId, deviceId, table, change.id(), effective, newSeq);
        } else {
            writer.updateRow(bookId, userId, deviceId, table, change.id(), provided, newSeq);
        }

        Map<String, Object> result = new LinkedHashMap<>();
        result.put("table", table.tableName());
        result.put("id", change.id());
        result.put("status", "ACCEPTED");
        result.put("version", newVersion);
        result.put("sync_seq", newSeq);
        return new RowOutcome(result, true, newSeq);
    }

    private Map<String, Object> conflict(UUID bookId, UUID userId, String deviceId, SyncTable table,
                                         PushRequest.PushChange change) {
        Map<String, Object> withActors = rows.loadWithActors(table, bookId, change.id());
        Map<String, Object> serverRow = rows.toServerRow(table, withActors);
        long serverVersion = ((Number) withActors.get("version")).longValue();

        UUID conflictId = UuidV7.randomUuid();
        jdbc.update("""
                INSERT INTO sync_conflicts (id, book_id, entity, row_id, base_version, server_version,
                                            server_row, incoming_fields, pusher_user_id, pusher_device_id, status)
                VALUES (?, ?, ?, ?, ?, ?, ?::jsonb, ?::jsonb, ?, ?, 'OPEN')
                """, conflictId, bookId, table.tableName(), change.id(), change.baseVersion(), serverVersion,
                writeJson(serverRow), change.fields().toString(), userId, deviceId);

        events.appendBookEvent(bookId, "CONFLICT_OPENED", writeJson(Map.of(
                "conflict_id", conflictId.toString(),
                "entity", table.tableName(),
                "row_id", change.id().toString())));
        metrics.conflictOpened(bookId, table.tableName(), change.id(), conflictId);

        Map<String, Object> result = new LinkedHashMap<>();
        result.put("table", table.tableName());
        result.put("id", change.id());
        result.put("status", "CONFLICT");
        result.put("reason", "VERSION_MISMATCH");
        result.put("conflict_id", conflictId);
        result.put("base_version", change.baseVersion());
        result.put("server_version", serverVersion);
        result.put("server_row", serverRow);
        return result;
    }

    private Map<String, Object> gone(SyncTable table, PushRequest.PushChange change) {
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("table", table.tableName());
        result.put("id", change.id());
        result.put("status", "CONFLICT");
        result.put("reason", "GONE");
        result.put("server_row", null);
        return result;
    }

    private Map<String, Object> rejected(String table, UUID id, String reason, String detail) {
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("table", table);
        result.put("id", id);
        result.put("status", "REJECTED");
        result.put("reason", reason);
        result.put("detail", detail);
        return result;
    }

    private Map<String, Object> findBatch(UUID bookId, UUID batchId) {
        List<Map<String, Object>> found = jdbc.queryForList("""
                SELECT pusher_user_id, request_hash, response_payload::text AS payload
                FROM sync_push_batches WHERE book_id = ? AND batch_id = ?
                """, bookId, batchId);
        return found.isEmpty() ? null : found.getFirst();
    }

    private String writeJson(Object value) {
        try {
            return mapper.writeValueAsString(value);
        } catch (Exception e) {
            throw new IllegalStateException("JSON 序列化失败", e);
        }
    }

    @SuppressWarnings("unchecked")
    private Map<String, Object> readJson(Object value) {
        try {
            return mapper.readValue(value.toString(), Map.class);
        } catch (Exception e) {
            throw new IllegalStateException("缓存响应解析失败", e);
        }
    }

    private static boolean isLockFailure(DataAccessException e) {
        Throwable cursor = e;
        while (cursor != null) {
            if (cursor instanceof SQLException sql) {
                String state = sql.getSQLState();
                return "55P03".equals(state) || "40P01".equals(state);
            }
            cursor = cursor.getCause();
        }
        return false;
    }

    private static String rootMessage(Throwable e) {
        Throwable cursor = e;
        while (cursor.getCause() != null) {
            cursor = cursor.getCause();
        }
        return cursor.getMessage();
    }
}
