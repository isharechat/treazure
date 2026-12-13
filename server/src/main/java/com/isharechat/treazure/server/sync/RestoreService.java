package com.isharechat.treazure.server.sync;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.isharechat.treazure.server.book.BookEventRepository;
import com.isharechat.treazure.server.common.ApiException;
import com.isharechat.treazure.server.config.TreazureProperties;
import com.isharechat.treazure.server.ops.SnapshotService;
import com.isharechat.treazure.server.ops.SnapshotStorage;
import com.isharechat.treazure.server.util.UuidV7;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

/**
 * POST /books/{book_id}/sync/restore 与 GET /books/{book_id}/sync/restore/impact（06 §5）。
 *
 * 三阶段，红线「绝不在行锁内做快照文件 I/O」：
 *   阶段 1  锁外读取目标快照文件（校验和 + 解密 + 格式版本）
 *   阶段 2  锁外 REPEATABLE READ READ ONLY 取一致基线，并在事务外把基线写成 PRE_RESTORE_GUARD 防护快照
 *   阶段 3  FOR UPDATE + CAS 原子替换：权限复核 → 幂等表清空 → OPEN 冲突 INVALIDATED →
 *           清空业务数据 → 写入快照行 → epoch + 1 → min_valid_seq 推进 → 还原审计
 *
 * 成员表 / 邀请码 / 转让请求 / 冲突 / 事件不进快照，也不被还原回滚（否则被移除的成员会复活）。
 */
@Service
public class RestoreService {

    private static final Logger log = LoggerFactory.getLogger(RestoreService.class);

    private final JdbcTemplate jdbc;
    private final SyncGuard guard;
    private final SyncTx tx;
    private final SyncRowCodec codec;
    private final SnapshotService snapshots;
    private final SnapshotStorage storage;
    private final BookEventRepository events;
    private final TreazureProperties props;
    private final ObjectMapper mapper;

    public RestoreService(JdbcTemplate jdbc, SyncGuard guard, SyncTx tx, SyncRowCodec codec,
                          SnapshotService snapshots, SnapshotStorage storage, BookEventRepository events,
                          TreazureProperties props, ObjectMapper mapper) {
        this.jdbc = jdbc;
        this.guard = guard;
        this.tx = tx;
        this.codec = codec;
        this.snapshots = snapshots;
        this.storage = storage;
        this.events = events;
        this.props = props;
        this.mapper = mapper;
    }

    /** CAS 失败：回到阶段 2 重新取基线。 */
    private static final class CasConflict extends RuntimeException {
        private CasConflict(String message) {
            super(message);
        }
    }

    private record RestoreLog(UUID restoreRequestId, UUID snapshotId, UUID guardSnapshotId,
                              int fromEpoch, int toEpoch, long restoredSeq) {
    }

    private record Baseline(RestoreLog idempotent, int epoch, long currentSeq, SnapshotService.Payload payload) {
    }

    public Map<String, Object> restore(UUID bookId, UUID userId, String deviceId, RestoreRequest req) {
        if (req == null || req.restoreRequestId() == null || req.snapshotId() == null || req.expectedEpoch() == null) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED",
                    "restore_request_id / snapshot_id / expected_epoch 必填");
        }

        // 阶段 0：先校验账本存在、OWNER 权限、幂等与纪元（不触碰快照文件，防止越权探测或无效 I/O）
        Optional<RestoreLog> preIdempotent = tx.inReadOnly(() -> {
            SyncGuard.BookState state = guard.readState(bookId);
            guard.requireOwner(bookId, userId);
            Optional<RestoreLog> existing = findRestoreLog(bookId, req.restoreRequestId());
            if (existing.isPresent()) {
                if (!existing.get().snapshotId().equals(req.snapshotId())) {
                    throw ApiException.of(HttpStatus.UNPROCESSABLE_ENTITY, "RESTORE_REQUEST_ID_REUSED",
                            "同一 restore_request_id 指向不同的 snapshot_id");
                }
                return existing;
            }
            if (state.epoch() != req.expectedEpoch()) {
                throw ApiException.of(HttpStatus.CONFLICT, "EPOCH_MISMATCH", "账本纪元已变更，请刷新后重试")
                        .with("server_epoch", state.epoch())
                        .with("last_epoch_change", guard.lastEpochChange(bookId));
            }
            snapshots.requireReadyMetadata(bookId, req.snapshotId());
            return Optional.empty();
        });
        if (preIdempotent.isPresent()) {
            return idempotentResponse(preIdempotent.get());
        }

        // 阶段 1：锁外读取目标快照（无数据库长锁）
        Map<String, Object> target = snapshots.loadDocument(bookId, req.snapshotId());

        int maxRetries = props.getSync().getRestoreMaxRetries();
        for (int attempt = 0; attempt <= maxRetries; attempt++) {
            // 阶段 2：锁外一致基线
            Baseline baseline = tx.inReadOnly(() -> {
                Optional<RestoreLog> existing = findRestoreLog(bookId, req.restoreRequestId());
                if (existing.isPresent()) {
                    return new Baseline(existing.get(), 0, 0L, null);
                }
                SyncGuard.BookState state = guard.readState(bookId);
                if (state.epoch() != req.expectedEpoch()) {
                    throw ApiException.of(HttpStatus.CONFLICT, "EPOCH_MISMATCH", "账本纪元已变更，请刷新后重试")
                            .with("server_epoch", state.epoch())
                            .with("last_epoch_change", guard.lastEpochChange(bookId));
                }
                SnapshotService.Payload payload = snapshots.readCurrentPayload(bookId)
                        .orElseThrow(() -> ApiException.of(HttpStatus.NOT_FOUND, "BOOK_NOT_FOUND", "账本不存在或已删除"));
                return new Baseline(null, state.epoch(), state.currentSeq(), payload);
            });

            if (baseline.idempotent() != null) {
                return idempotentResponse(baseline.idempotent());
            }

            // 事务外：把基线写成防护快照文件
            UUID guardId = UuidV7.randomUuid();
            SnapshotStorage.WrittenFile guardFile =
                    snapshots.writeSnapshotFile(bookId, guardId, baseline.payload().document());
            boolean guardUsed = false;
            try {
                // 阶段 3：FOR UPDATE + CAS 原子替换
                Map<String, Object> result = tx.inWrite(bookId, () ->
                        applyRestore(bookId, userId, deviceId, req, target, baseline, guardId, guardFile));
                guardUsed = true;
                return result;
            } catch (CasConflict e) {
                log.warn("restore_cas_conflict book_id={} attempt={} reason={}", bookId, attempt, e.getMessage());
            } finally {
                if (!guardUsed) {
                    storage.delete(guardFile.storageKey());   // 事务外清理临时防护快照
                }
            }
        }
        throw ApiException.of(HttpStatus.SERVICE_UNAVAILABLE, "UNAVAILABLE", "账本正忙，还原未执行，请稍后重试")
                .with("retry_after", props.getSync().getRetryAfterSeconds());
    }

    private Map<String, Object> applyRestore(UUID bookId, UUID userId, String deviceId, RestoreRequest req,
                                             Map<String, Object> target, Baseline baseline,
                                             UUID guardId, SnapshotStorage.WrittenFile guardFile) {
        SyncGuard.BookState state = guard.lockState(bookId);

        // 并发同 ID 请求在阶段 2 期间抢先提交
        Optional<RestoreLog> existing = findRestoreLog(bookId, req.restoreRequestId());
        if (existing.isPresent()) {
            return idempotentResponse(existing.get());
        }

        // CAS：阶段 2 的基线必须仍然成立
        if (state.epoch() != baseline.epoch() || state.currentSeq() != baseline.currentSeq()) {
            throw new CasConflict("epoch/seq changed since baseline");
        }

        // 权限复核：阶段 2 无锁，中间可能被移除或转让
        guard.requireOwner(bookId, userId);

        // 防护快照元数据（文件已在事务外落盘）
        jdbc.update("""
                INSERT INTO cloud_snapshots (id, book_id, sync_epoch, snapshot_seq, format_version,
                                             trigger_type, status, storage_key, checksum_sha256, size_bytes,
                                             row_counts, created_at)
                VALUES (?, ?, ?, ?, ?, 'PRE_RESTORE_GUARD', 'READY', ?, ?, ?, ?::jsonb, NOW())
                """, guardId, bookId, baseline.epoch(), baseline.currentSeq(),
                props.getSnapshot().getFormatVersion(), guardFile.storageKey(), guardFile.checksumSha256(),
                guardFile.sizeBytes(), toJson(baseline.payload().rowCounts()));

        // 清空旧纪元幂等缓存：否则旧纪元重试会命中缓存返回伪成功
        jdbc.update("DELETE FROM sync_push_batches WHERE book_id = ?", bookId);

        // OPEN 冲突全部失效（它们引用的行可能已被快照覆盖，版本号也对不上）
        jdbc.update("""
                UPDATE sync_conflicts SET status = 'INVALIDATED', invalidated_reason = 'EPOCH_CHANGED',
                                          updated_at = NOW()
                WHERE book_id = ? AND status = 'OPEN'
                """, bookId);

        // 子表优先清空业务数据。books 行不删除：book_sync_state / cloud_snapshots / book_members
        // 对 books 是 IMMEDIATE 外键，删掉会直接违例；账本行改用 UPDATE 还原。
        jdbc.update("DELETE FROM transactions WHERE book_id = ?", bookId);
        jdbc.update("DELETE FROM categories   WHERE book_id = ?", bookId);
        jdbc.update("DELETE FROM accounts     WHERE book_id = ?", bookId);

        long seq = state.currentSeq();
        seq = restoreBooksRow(bookId, target, seq);
        seq = restoreChildRows(bookId, SyncTable.ACCOUNTS, target, seq);
        seq = restoreChildRows(bookId, SyncTable.CATEGORIES, target, seq);
        seq = restoreChildRows(bookId, SyncTable.TRANSACTIONS, target, seq);

        jdbc.update("""
                UPDATE book_sync_state
                SET sync_epoch = ?, current_seq = ?, min_valid_seq = ?,
                    last_epoch_change_reason = 'RESTORE', last_epoch_changed_by = ?, last_epoch_changed_at = NOW(),
                    last_epoch_snapshot_id = ?, updated_at = NOW()
                WHERE book_id = ?
                """, baseline.epoch() + 1, seq, seq, userId, req.snapshotId(), bookId);

        jdbc.update("""
                INSERT INTO sync_restore_logs (book_id, restore_request_id, snapshot_id, guard_snapshot_id,
                                               from_epoch, to_epoch, restored_seq, requested_by, device_id)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                """, bookId, req.restoreRequestId(), req.snapshotId(), guardId,
                baseline.epoch(), baseline.epoch() + 1, seq, userId, deviceId);

        events.appendBookEvent(bookId, "EPOCH_CHANGED", toJson(Map.of(
                "from_epoch", baseline.epoch(),
                "to_epoch", baseline.epoch() + 1,
                "by", userId.toString(),
                "snapshot_id", req.snapshotId().toString())));

        long discarded = countDiscarded(baseline.payload().document(), target);

        Map<String, Object> body = new LinkedHashMap<>();
        body.put("new_epoch", baseline.epoch() + 1);
        body.put("restored_seq", seq);
        body.put("guard_snapshot_id", guardId);
        body.put("discarded_rows", discarded);
        log.info("restore_applied book_id={} from_epoch={} to_epoch={} restored_seq={} discarded_rows={}",
                bookId, baseline.epoch(), baseline.epoch() + 1, seq, discarded);
        return body;
    }

    private long restoreBooksRow(UUID bookId, Map<String, Object> target, long seq) {
        List<Map<String, Object>> rows = tableRows(target, SyncTable.BOOKS);
        if (rows.isEmpty()) {
            throw ApiException.of(HttpStatus.UNPROCESSABLE_ENTITY, "SNAPSHOT_FORMAT_INVALID", "快照缺少账本行");
        }
        Map<String, Object> row = rows.getFirst();
        if (!bookId.toString().equals(String.valueOf(row.get("id")))) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "SNAPSHOT_BOOK_MISMATCH", "快照账本行与路径 book_id 不一致");
        }
        long newSeq = seq + 1;
        List<String> assignments = new ArrayList<>();
        List<Object> args = new ArrayList<>();
        for (SyncTable.Column column : SyncTable.BOOKS.columns()) {
            assignments.add(column.name() + " = " + SyncTable.BOOKS.placeholder(column));
            args.add(codec.fromDocument(column, row.get(column.name())));
        }
        assignments.add("version = ?");
        args.add(versionOf(row));
        assignments.add("sync_seq = ?");
        args.add(newSeq);
        assignments.add("server_updated_at = NOW()");
        assignments.add("last_device_id = ?");
        args.add(row.get("last_device_id"));
        assignments.add("created_by = ?");
        args.add(UUID.fromString(String.valueOf(row.get("created_by"))));
        assignments.add("updated_by = ?");
        args.add(UUID.fromString(String.valueOf(row.get("updated_by"))));
        jdbc.update("UPDATE books SET " + String.join(", ", assignments) + " WHERE id = ?", append(args, bookId));
        return newSeq;
    }

    private long restoreChildRows(UUID bookId, SyncTable table, Map<String, Object> target, long seq) {
        long current = seq;
        for (Map<String, Object> row : tableRows(target, table)) {
            current++;
            List<String> columns = new ArrayList<>();
            List<String> placeholders = new ArrayList<>();
            List<Object> args = new ArrayList<>();
            columns.add("book_id");
            placeholders.add("?");
            args.add(bookId);
            columns.add("id");
            placeholders.add("?");
            args.add(UUID.fromString(String.valueOf(row.get("id"))));
            for (SyncTable.Column column : table.columns()) {
                columns.add(column.name());
                placeholders.add(table.placeholder(column));
                args.add(codec.fromDocument(column, row.get(column.name())));
            }
            columns.add("version");
            placeholders.add("?");
            args.add(versionOf(row));
            columns.add("sync_seq");
            placeholders.add("?");
            args.add(current);
            columns.add("server_updated_at");
            placeholders.add("NOW()");
            columns.add("last_device_id");
            placeholders.add("?");
            args.add(row.get("last_device_id"));
            columns.add("created_by");
            placeholders.add("?");
            args.add(UUID.fromString(String.valueOf(row.get("created_by"))));
            columns.add("updated_by");
            placeholders.add("?");
            args.add(UUID.fromString(String.valueOf(row.get("updated_by"))));
            jdbc.update("INSERT INTO " + table.tableName() + " (" + String.join(", ", columns) + ") VALUES ("
                    + String.join(", ", placeholders) + ")", args.toArray());
        }
        return current;
    }

    private static long versionOf(Map<String, Object> row) {
        Object version = row.get("version");
        long value = version == null ? 1L : ((Number) version).longValue();
        return Math.max(value, 1L);
    }

    @SuppressWarnings("unchecked")
    private List<Map<String, Object>> tableRows(Map<String, Object> document, SyncTable table) {
        Object tables = document.get("tables");
        if (!(tables instanceof Map)) {
            return List.of();
        }
        Object rows = ((Map<String, Object>) tables).get(table.tableName());
        if (rows instanceof List<?> list) {
            List<Map<String, Object>> result = new ArrayList<>();
            for (Object row : list) {
                if (row instanceof Map<?, ?> map) {
                    result.add((Map<String, Object>) map);
                }
            }
            return result;
        }
        return List.of();
    }

    private Optional<RestoreLog> findRestoreLog(UUID bookId, UUID restoreRequestId) {
        return jdbc.query("""
                SELECT restore_request_id, snapshot_id, guard_snapshot_id, from_epoch, to_epoch, restored_seq
                FROM sync_restore_logs WHERE book_id = ? AND restore_request_id = ?
                """,
                (rs, n) -> new RestoreLog(rs.getObject("restore_request_id", UUID.class),
                        rs.getObject("snapshot_id", UUID.class), rs.getObject("guard_snapshot_id", UUID.class),
                        rs.getInt("from_epoch"), rs.getInt("to_epoch"), rs.getLong("restored_seq")),
                bookId, restoreRequestId).stream().findFirst();
    }

    private Map<String, Object> idempotentResponse(RestoreLog log) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("new_epoch", log.toEpoch());
        body.put("restored_seq", log.restoredSeq());
        body.put("guard_snapshot_id", log.guardSnapshotId());
        body.put("discarded_rows", null);
        body.put("idempotent_replay", true);
        return body;
    }

    // ------------------------------------------------------------ 影响面预览

    /** GET /books/{book_id}/sync/restore/impact：只读、不加锁，任何 ACTIVE 成员都可调用。 */
    public Map<String, Object> impact(UUID bookId, UUID userId, int epoch, UUID snapshotId) {
        tx.inReadOnly(() -> {
            SyncGuard.BookState state = guard.readState(bookId);
            guard.requireEpoch(bookId, state, epoch);
            guard.requireActiveMember(bookId, userId);
            snapshots.requireReadyMetadata(bookId, snapshotId);
            return null;
        });

        Map<String, Object> target = snapshots.loadDocument(bookId, snapshotId);

        return tx.inReadOnly(() -> {
            SyncGuard.BookState state = guard.readState(bookId);
            guard.requireEpoch(bookId, state, epoch);
            guard.requireActiveMember(bookId, userId);

            Map<String, Object> snapshotMeta = jdbc.queryForList("""
                    SELECT snapshot_seq, created_at FROM cloud_snapshots WHERE id = ? AND book_id = ?
                    """, snapshotId, bookId).stream().findFirst()
                    .orElseThrow(() -> ApiException.of(HttpStatus.NOT_FOUND, "SNAPSHOT_NOT_FOUND", "快照不存在"));

            Map<String, Object> current = new LinkedHashMap<>();
            current.put("tables", readAllRows(bookId));

            Impact impact = computeImpact(current, target);

            Map<String, Object> body = new LinkedHashMap<>();
            body.put("snapshot_id", snapshotId);
            body.put("snapshot_seq", snapshotMeta.get("snapshot_seq"));
            body.put("snapshot_created_at", codec.normalize(snapshotMeta.get("created_at")));
            body.put("current_seq", state.currentSeq());
            body.put("will_disappear", Map.of(
                    "count", impact.disappear().size(),
                    "by_member", impact.byMember(),
                    "samples", impact.samples()));
            body.put("will_revert", Map.of("count", impact.revertCount()));
            body.put("will_resurrect", Map.of("count", impact.resurrectCount()));
            return body;
        });
    }

    private record Impact(List<Map<String, Object>> disappear, List<Map<String, Object>> byMember,
                          List<Map<String, Object>> samples, long revertCount, long resurrectCount) {
    }

    private Map<String, Object> readAllRows(UUID bookId) {
        Map<String, Object> tables = new LinkedHashMap<>();
        tables.put(SyncTable.BOOKS.tableName(), jdbc.queryForList(
                "SELECT * FROM books WHERE id = ?", bookId));
        for (SyncTable table : List.of(SyncTable.ACCOUNTS, SyncTable.CATEGORIES, SyncTable.TRANSACTIONS)) {
            tables.put(table.tableName(), jdbc.queryForList(
                    "SELECT * FROM " + table.tableName() + " WHERE book_id = ?", bookId));
        }
        return tables;
    }

    @SuppressWarnings("unchecked")
    private Impact computeImpact(Map<String, Object> current, Map<String, Object> target) {
        Map<String, Object> currentTables = (Map<String, Object>) current.get("tables");
        List<Map<String, Object>> disappear = new ArrayList<>();
        Map<UUID, Integer> byMemberCount = new HashMap<>();
        List<Map<String, Object>> samples = new ArrayList<>();
        long revert = 0;
        long resurrect = 0;

        for (SyncTable table : SyncTable.values()) {
            Map<String, Map<String, Object>> targetRows = index(tableRows(target, table));
            List<Map<String, Object>> currentRows = currentTables.get(table.tableName()) instanceof List<?> list
                    ? (List<Map<String, Object>>) list : List.of();
            for (Map<String, Object> row : currentRows) {
                String id = String.valueOf(row.get("id"));
                Map<String, Object> targetRow = targetRows.get(id);
                boolean currentDeleted = Boolean.TRUE.equals(row.get("is_deleted"));
                if (targetRow == null) {
                    if (!currentDeleted) {
                        disappear.add(row);
                        UUID updatedBy = asUuid(row.get("updated_by"));
                        if (updatedBy != null) {
                            byMemberCount.merge(updatedBy, 1, Integer::sum);
                        }
                        if (table == SyncTable.TRANSACTIONS && samples.size() < 20) {
                            Map<String, Object> sample = new LinkedHashMap<>();
                            sample.put("table", table.tableName());
                            sample.put("id", id);
                            sample.put("amount", row.get("amount"));
                            sample.put("occurred_at", codec.normalize(row.get("occurred_at")));
                            sample.put("note", row.get("note"));
                            samples.add(sample);
                        }
                    }
                } else {
                    long currentVersion = ((Number) row.get("version")).longValue();
                    long targetVersion = versionOf(targetRow);
                    if (currentVersion != targetVersion) {
                        revert++;
                    }
                    boolean targetDeleted = Boolean.TRUE.equals(targetRow.get("is_deleted"));
                    if (currentDeleted && !targetDeleted) {
                        resurrect++;
                    }
                }
            }
        }

        List<Map<String, Object>> byMember = new ArrayList<>();
        for (Map.Entry<UUID, Integer> entry : byMemberCount.entrySet()) {
            Map<String, Object> member = new LinkedHashMap<>();
            member.put("user_id", entry.getKey());
            member.put("display_name", displayName(entry.getKey()));
            member.put("count", entry.getValue());
            byMember.add(member);
        }
        byMember.sort((a, b) -> Integer.compare((Integer) b.get("count"), (Integer) a.get("count")));
        return new Impact(disappear, byMember, samples, revert, resurrect);
    }

    private long countDiscarded(Map<String, Object> baseline, Map<String, Object> target) {
        Impact impact = computeImpact(baseline, target);
        return impact.disappear().size() + impact.revertCount();
    }

    private Map<String, Map<String, Object>> index(List<Map<String, Object>> rows) {
        Map<String, Map<String, Object>> result = new HashMap<>();
        for (Map<String, Object> row : rows) {
            result.put(String.valueOf(row.get("id")), row);
        }
        return result;
    }

    private static UUID asUuid(Object value) {
        if (value == null) {
            return null;
        }
        return value instanceof UUID uuid ? uuid : UUID.fromString(value.toString());
    }

    private String displayName(UUID userId) {
        return jdbc.query("SELECT display_name FROM users WHERE id = ?", (rs, n) -> rs.getString(1), userId)
                .stream().findFirst().orElse(null);
    }

    private static Object[] append(List<Object> args, Object extra) {
        Object[] all = new Object[args.size() + 1];
        System.arraycopy(args.toArray(), 0, all, 0, args.size());
        all[args.size()] = extra;
        return all;
    }

    private String toJson(Object value) {
        try {
            return mapper.writeValueAsString(value);
        } catch (Exception e) {
            throw new IllegalStateException("JSON 序列化失败", e);
        }
    }
}
