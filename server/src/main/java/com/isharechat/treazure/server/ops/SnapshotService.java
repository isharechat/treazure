package com.isharechat.treazure.server.ops;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.isharechat.treazure.server.config.TreazureProperties;
import com.isharechat.treazure.server.util.UuidV7;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * 每日自动快照与保留策略。
 *
 * 三阶段（红线：绝不在数据库行锁内做快照文件 I/O）：
 *   1. REPEATABLE READ READ ONLY 事务读 current_seq 与四张业务表，事务提交后才进入下一阶段；
 *   2. 事务外序列化 → 加密 → 写本地快照目录；
 *   3. 短事务把元数据行置 READY（带校验和与字节数）。
 * 成员表 / 邀请码 / 转让请求 / 冲突 / 事件一律不进快照。
 */
@Service
public class SnapshotService {

    private static final Logger log = LoggerFactory.getLogger(SnapshotService.class);

    private static final String BOOKS_COLUMNS = """
            id, name, currency, icon, sort_order, version, sync_seq, is_deleted, deleted_at,
            created_at, updated_at, server_updated_at, last_device_id, created_by, updated_by
            """;
    private static final String ACCOUNTS_COLUMNS = """
            book_id, id, name, account_type, currency, initial_balance, include_in_net, sort_order,
            version, sync_seq, is_deleted, deleted_at, created_at, updated_at, server_updated_at,
            last_device_id, created_by, updated_by
            """;
    private static final String CATEGORIES_COLUMNS = """
            book_id, id, parent_id, name, tx_type, icon, color_hex, sort_order,
            version, sync_seq, is_deleted, deleted_at, created_at, updated_at, server_updated_at,
            last_device_id, created_by, updated_by
            """;
    private static final String TRANSACTIONS_COLUMNS = """
            book_id, id, account_id, to_account_id, category_id, tx_type, amount, to_amount,
            occurred_at, tz_offset_min, note, metadata::text AS metadata,
            version, sync_seq, is_deleted, deleted_at, created_at, updated_at, server_updated_at,
            last_device_id, created_by, updated_by
            """;

    private final JdbcTemplate jdbc;
    private final SnapshotStorage storage;
    private final TreazureProperties props;
    private final ObjectMapper objectMapper;
    private final TransactionTemplate tx;
    private final TransactionTemplate readOnlyTx;

    public SnapshotService(JdbcTemplate jdbc, SnapshotStorage storage, TreazureProperties props,
                           ObjectMapper objectMapper, PlatformTransactionManager txManager) {
        this.jdbc = jdbc;
        this.storage = storage;
        this.props = props;
        this.objectMapper = objectMapper;
        this.tx = new TransactionTemplate(txManager);
        this.readOnlyTx = new TransactionTemplate(txManager);
        this.readOnlyTx.setIsolationLevel(TransactionDefinition.ISOLATION_REPEATABLE_READ);
        this.readOnlyTx.setReadOnly(true);
    }

    /** 生成一本账的 AUTO_DAILY 快照；不需要生成时返回 empty。 */
    public Optional<UUID> createAutoDailySnapshot(UUID bookId) {
        Payload payload = readOnlyTx.execute(status -> readPayload(bookId));
        if (payload == null) {
            return Optional.empty();
        }

        UUID snapshotId = UuidV7.randomUuid();
        tx.executeWithoutResult(status -> jdbc.update("""
                INSERT INTO cloud_snapshots (id, book_id, sync_epoch, snapshot_seq, format_version,
                                             trigger_type, status, created_at)
                VALUES (?, ?, ?, ?, ?, 'AUTO_DAILY', 'PENDING', NOW())
                """, snapshotId, bookId, payload.epoch(), payload.snapshotSeq(), props.getSnapshot().getFormatVersion()));

        // —— 以下无事务、无行锁 ——
        byte[] plaintext;
        try {
            plaintext = objectMapper.writeValueAsBytes(payload.document());
        } catch (Exception e) {
            markFailed(snapshotId);
            throw new IllegalStateException("快照序列化失败", e);
        }

        SnapshotStorage.WrittenFile written;
        try {
            written = storage.write(bookId, snapshotId, plaintext);
        } catch (RuntimeException e) {
            markFailed(snapshotId);
            throw e;
        }

        tx.executeWithoutResult(status -> jdbc.update("""
                UPDATE cloud_snapshots
                SET status = 'READY', storage_key = ?, checksum_sha256 = ?, size_bytes = ?, row_counts = ?::jsonb
                WHERE id = ? AND status = 'PENDING'
                """, written.storageKey(), written.checksumSha256(), written.sizeBytes(),
                toJson(payload.rowCounts()), snapshotId));

        log.info("auto_snapshot_created book_id={} snapshot_id={} snapshot_seq={} size_bytes={}",
                bookId, snapshotId, payload.snapshotSeq(), written.sizeBytes());
        return Optional.of(snapshotId);
    }

    private Payload readPayload(UUID bookId) {
        record Head(int epoch, long seq, boolean deleted, long lastReadySeq) {
        }
        Optional<Head> head = jdbc.query("""
                SELECT s.sync_epoch, s.current_seq, b.is_deleted,
                       COALESCE((SELECT MAX(snapshot_seq) FROM cloud_snapshots
                                 WHERE book_id = s.book_id AND status = 'READY'), 0) AS last_ready_seq
                FROM book_sync_state s JOIN books b ON b.id = s.book_id
                WHERE s.book_id = ?
                """,
                (rs, n) -> new Head(rs.getInt("sync_epoch"), rs.getLong("current_seq"),
                        rs.getBoolean("is_deleted"), rs.getLong("last_ready_seq")),
                bookId).stream().findFirst();

        if (head.isEmpty() || head.get().deleted()) {
            return null;
        }
        if (head.get().seq() <= head.get().lastReadySeq()) {
            return null;
        }

        List<Map<String, Object>> books = jdbc.queryForList(
                "SELECT " + BOOKS_COLUMNS + " FROM books WHERE id = ?", bookId);
        List<Map<String, Object>> accounts = jdbc.queryForList(
                "SELECT " + ACCOUNTS_COLUMNS + " FROM accounts WHERE book_id = ? ORDER BY id", bookId);
        List<Map<String, Object>> categories = jdbc.queryForList(
                "SELECT " + CATEGORIES_COLUMNS + " FROM categories WHERE book_id = ? ORDER BY id", bookId);
        // 账单只含存活行；账本 / 账户 / 分类连同墓碑一起保存，保证还原时外键完整
        List<Map<String, Object>> transactions = jdbc.queryForList(
                "SELECT " + TRANSACTIONS_COLUMNS + " FROM transactions WHERE book_id = ? AND is_deleted = FALSE ORDER BY id",
                bookId);

        Map<String, Object> document = new LinkedHashMap<>();
        document.put("format_version", props.getSnapshot().getFormatVersion());
        document.put("book_id", bookId.toString());
        document.put("epoch", head.get().epoch());
        document.put("snapshot_seq", head.get().seq());
        document.put("generated_at", Instant.now().toString());
        Map<String, Object> tables = new LinkedHashMap<>();
        tables.put("books", books);
        tables.put("accounts", accounts);
        tables.put("categories", categories);
        tables.put("transactions", transactions);
        document.put("tables", tables);

        Map<String, Object> rowCounts = new LinkedHashMap<>();
        rowCounts.put("books", books.size());
        rowCounts.put("accounts", accounts.size());
        rowCounts.put("categories", categories.size());
        rowCounts.put("transactions", transactions.size());

        return new Payload(head.get().epoch(), head.get().seq(), document, rowCounts);
    }

    private void markFailed(UUID snapshotId) {
        tx.executeWithoutResult(status -> jdbc.update(
                "UPDATE cloud_snapshots SET status = 'FAILED' WHERE id = ? AND status = 'PENDING'", snapshotId));
    }

    /**
     * 快照保留策略：先把元数据行置 EXPIRED（短事务提交），再在事务外删本地文件。
     * 元数据行保留，避免破坏 sync_restore_logs 的引用与审计链。
     */
    public int applyRetentionPolicy() {
        Instant now = Instant.now();
        List<SnapshotRef> candidates = new ArrayList<>(jdbc.query("""
                SELECT id, storage_key FROM cloud_snapshots
                WHERE status = 'READY' AND (
                    (trigger_type = 'AUTO_DAILY'        AND created_at < ?)
                 OR (trigger_type = 'PRE_RESTORE_GUARD' AND created_at < ?)
                 OR (trigger_type = 'CLIENT_UPLOAD'     AND created_at < ?))
                """,
                (rs, n) -> new SnapshotRef(rs.getObject("id", UUID.class), rs.getString("storage_key")),
                Timestamp.from(now.minus(props.getOps().getAutoDailyRetention())),
                Timestamp.from(now.minus(props.getOps().getGuardRetention())),
                Timestamp.from(now.minus(props.getOps().getClientUploadRetention()))));

        candidates.addAll(jdbc.query("""
                SELECT id, storage_key FROM (
                    SELECT id, storage_key,
                           row_number() OVER (PARTITION BY book_id ORDER BY created_at DESC) AS rn
                    FROM cloud_snapshots WHERE status = 'READY' AND trigger_type = 'MANUAL') t
                WHERE rn > ?
                """,
                (rs, n) -> new SnapshotRef(rs.getObject("id", UUID.class), rs.getString("storage_key")),
                props.getOps().getManualKeep()));

        if (candidates.isEmpty()) {
            return 0;
        }

        tx.executeWithoutResult(status -> {
            for (SnapshotRef ref : candidates) {
                jdbc.update("UPDATE cloud_snapshots SET status = 'EXPIRED' WHERE id = ? AND status = 'READY'", ref.id());
            }
        });

        int deleted = 0;
        for (SnapshotRef ref : candidates) {
            storage.delete(ref.storageKey());
            deleted++;
        }
        log.info("snapshot_retention_applied expired={}", deleted);
        return deleted;
    }

    private String toJson(Map<String, Object> value) {
        try {
            return objectMapper.writeValueAsString(value);
        } catch (Exception e) {
            throw new IllegalStateException("row_counts 序列化失败", e);
        }
    }

    private record Payload(int epoch, long snapshotSeq, Map<String, Object> document, Map<String, Object> rowCounts) {
    }

    private record SnapshotRef(UUID id, String storageKey) {
    }
}
