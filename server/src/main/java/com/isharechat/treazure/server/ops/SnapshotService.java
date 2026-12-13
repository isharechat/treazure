package com.isharechat.treazure.server.ops;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.isharechat.treazure.server.common.ApiException;
import com.isharechat.treazure.server.config.TreazureProperties;
import com.isharechat.treazure.server.util.Hashing;
import com.isharechat.treazure.server.util.UuidV7;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.ArrayList;
import java.util.HexFormat;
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
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * 快照的生成、读取与保留策略。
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

    /** 一致性读出的快照内容：文档 + 行数统计。 */
    public record Payload(int epoch, long snapshotSeq, Map<String, Object> document, Map<String, Object> rowCounts) {
    }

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

    /** 生成一本账的 AUTO_DAILY 快照；没有新变更时不重复生成。 */
    public Optional<UUID> createAutoDailySnapshot(UUID bookId) {
        Payload payload = readOnlyTx.execute(status -> readPayload(bookId, true));
        if (payload == null) {
            return Optional.empty();
        }
        return Optional.of(persist(bookId, payload, "AUTO_DAILY", null, null));
    }

    /** 手动快照（OWNER）：同步生成并返回 READY 的快照 ID。 */
    public UUID createManualSnapshot(UUID bookId, UUID userId, String deviceId) {
        Payload payload = readPayload(bookId, false);
        if (payload == null) {
            throw ApiException.of(HttpStatus.NOT_FOUND, "BOOK_NOT_FOUND", "账本不存在或已删除");
        }
        return persist(bookId, payload, "MANUAL", userId, deviceId);
    }

    /** 供调用方在同一个只读事务里校验权限/纪元并读取快照数据后，再在事务外落盘。 */
    public Payload readManualPayload(UUID bookId) {
        Payload payload = readPayload(bookId, false);
        if (payload == null) {
            throw ApiException.of(HttpStatus.NOT_FOUND, "BOOK_NOT_FOUND", "账本不存在或已删除");
        }
        return payload;
    }

    public UUID persistManual(UUID bookId, Payload payload, UUID userId, String deviceId) {
        return persist(bookId, payload, "MANUAL", userId, deviceId);
    }

    /**
     * 客户端上传（OWNER）：上传的必须是此前从本服务端下载的快照文件（服务端密文格式）。
     * 校验 SHA-256、可解密、文档归属该账本后才落盘，避免把无法还原的垃圾文件写进快照目录。
     */
    public UUID createClientUploadSnapshot(UUID bookId, UUID userId, String deviceId,
                                           byte[] fileBytes, String expectedChecksum) {
        if (expectedChecksum == null || expectedChecksum.isBlank()) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "MISSING_HEADER", "缺少 X-Checksum-Sha256");
        }
        String actual = HexFormat.of().formatHex(Hashing.digest("SHA-256", fileBytes));
        if (!actual.equalsIgnoreCase(expectedChecksum.trim())) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "CHECKSUM_MISMATCH", "上传文件校验和与声明不一致");
        }

        byte[] plaintext;
        Map<String, Object> document;
        try {
            // 优先按明文 JSON 解析（download 接口返回的格式）；兼容旧密文格式。
            plaintext = fileBytes;
            document = parseDocument(fileBytes);
        } catch (RuntimeException plainErr) {
            try {
                plaintext = storage.decrypt(fileBytes);
                document = parseDocument(plaintext);
            } catch (RuntimeException e) {
                throw ApiException.of(HttpStatus.BAD_REQUEST, "SNAPSHOT_FORMAT_INVALID",
                        "上传文件不是有效的快照格式");
            }
        }
        requireDocumentForBook(document, bookId);

        UUID snapshotId = UuidV7.randomUuid();
        if (!(document.get("snapshot_seq") instanceof Number seqNum)
                || !(document.get("epoch") instanceof Number epochNum)) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "SNAPSHOT_FORMAT_INVALID",
                    "上传快照缺少合法的 snapshot_seq 或 epoch");
        }
        long snapshotSeq = seqNum.longValue();
        int epoch = epochNum.intValue();
        if (snapshotSeq < 0 || epoch < 1) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "SNAPSHOT_FORMAT_INVALID",
                    "上传快照的 snapshot_seq 或 epoch 非法");
        }
        int formatVersion = ((Number) document.getOrDefault("format_version",
                props.getSnapshot().getFormatVersion())).intValue();
        Map<String, Object> rowCounts = countRows(document);

        tx.executeWithoutResult(status -> jdbc.update("""
                INSERT INTO cloud_snapshots (id, book_id, sync_epoch, snapshot_seq, format_version,
                                             trigger_type, status, created_at, source_device_id, created_by)
                VALUES (?, ?, ?, ?, ?, 'CLIENT_UPLOAD', 'PENDING', NOW(), ?, ?)
                """, snapshotId, bookId, epoch, snapshotSeq, formatVersion,
                deviceId, userId));

        // —— 事务外文件 I/O（服务端落盘始终 AES-256-GCM 加密） ——
        SnapshotStorage.WrittenFile written = storage.write(bookId, snapshotId, plaintext);

        tx.executeWithoutResult(status -> jdbc.update("""
                UPDATE cloud_snapshots
                SET status = 'READY', storage_key = ?, checksum_sha256 = ?, size_bytes = ?, row_counts = ?::jsonb
                WHERE id = ? AND status = 'PENDING'
                """, written.storageKey(), written.checksumSha256(), written.sizeBytes(),
                toJson(rowCounts), snapshotId));

        log.info("client_upload_snapshot book_id={} snapshot_id={} size_bytes={}",
                bookId, snapshotId, written.sizeBytes());
        return snapshotId;
    }

    /** 还原阶段 2 复用：一致性读出当前账本内容（不做「无新变更」判断）。 */
    public Optional<Payload> readCurrentPayload(UUID bookId) {
        return Optional.ofNullable(readOnlyTx.execute(status -> readPayload(bookId, false)));
    }

    public record SnapshotMeta(String storageKey, String checksumSha256, int formatVersion) {
    }

    /** 仅校验快照元数据存在、READY 且格式版本不高于服务端（不做任何文件 I/O）。 */
    public SnapshotMeta requireReadyMetadata(UUID bookId, UUID snapshotId) {
        Map<String, Object> meta = jdbc.queryForList("""
                SELECT storage_key, checksum_sha256, format_version FROM cloud_snapshots
                WHERE id = ? AND book_id = ? AND status = 'READY'
                """, snapshotId, bookId).stream().findFirst()
                .orElseThrow(() -> ApiException.of(HttpStatus.NOT_FOUND, "SNAPSHOT_NOT_FOUND", "快照不存在或不可还原"));

        int formatVersion = ((Number) meta.get("format_version")).intValue();
        if (formatVersion > props.getSnapshot().getFormatVersion()) {
            throw ApiException.of(HttpStatus.UNPROCESSABLE_ENTITY, "SNAPSHOT_FORMAT_TOO_NEW",
                    "快照格式版本高于服务端，请升级服务端后再还原");
        }
        return new SnapshotMeta((String) meta.get("storage_key"),
                ((String) meta.get("checksum_sha256")).trim(), formatVersion);
    }

    /**
     * 读取并校验一份已就绪快照的文档。**调用方不得持有数据库行锁**（红线）。
     * 校验：属于该账本、status = READY、文件校验和与元数据一致、可解密、format_version 不高于服务端。
     */
    public Map<String, Object> loadDocument(UUID bookId, UUID snapshotId) {
        SnapshotMeta meta = requireReadyMetadata(bookId, snapshotId);

        byte[] fileBytes = storage.readCiphertext(meta.storageKey());
        String actual = HexFormat.of().formatHex(Hashing.digest("SHA-256", fileBytes));
        if (!actual.equalsIgnoreCase(meta.checksumSha256())) {
            throw ApiException.of(HttpStatus.CONFLICT, "SNAPSHOT_CHECKSUM_MISMATCH", "快照文件校验和不一致，拒绝还原");
        }

        Map<String, Object> document = parseDocument(storage.decrypt(fileBytes));
        requireDocumentForBook(document, bookId);
        return document;
    }

    /** 还原阶段 2：把一致性基线写成防护快照文件（事务外）。 */
    public SnapshotStorage.WrittenFile writeSnapshotFile(UUID bookId, UUID snapshotId, Map<String, Object> document) {
        byte[] plaintext;
        try {
            plaintext = objectMapper.writeValueAsBytes(document);
        } catch (Exception e) {
            throw new IllegalStateException("快照序列化失败", e);
        }
        return storage.write(bookId, snapshotId, plaintext);
    }

    private UUID persist(UUID bookId, Payload payload, String triggerType, UUID createdBy, String deviceId) {
        UUID snapshotId = UuidV7.randomUuid();
        tx.executeWithoutResult(status -> jdbc.update("""
                INSERT INTO cloud_snapshots (id, book_id, sync_epoch, snapshot_seq, format_version,
                                             trigger_type, status, created_at, source_device_id, created_by)
                VALUES (?, ?, ?, ?, ?, ?, 'PENDING', NOW(), ?, ?)
                """, snapshotId, bookId, payload.epoch(), payload.snapshotSeq(),
                props.getSnapshot().getFormatVersion(), triggerType, deviceId, createdBy));

        // —— 以下无事务、无行锁 ——
        SnapshotStorage.WrittenFile written = writeSnapshotFile(bookId, snapshotId, payload.document());

        tx.executeWithoutResult(status -> jdbc.update("""
                UPDATE cloud_snapshots
                SET status = 'READY', storage_key = ?, checksum_sha256 = ?, size_bytes = ?, row_counts = ?::jsonb
                WHERE id = ? AND status = 'PENDING'
                """, written.storageKey(), written.checksumSha256(), written.sizeBytes(),
                toJson(payload.rowCounts()), snapshotId));

        log.info("snapshot_created book_id={} snapshot_id={} trigger={} snapshot_seq={} size_bytes={}",
                bookId, snapshotId, triggerType, payload.snapshotSeq(), written.sizeBytes());
        return snapshotId;
    }

    private Payload readPayload(UUID bookId, boolean skipIfUnchanged) {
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
        if (skipIfUnchanged && head.get().seq() <= head.get().lastReadySeq()) {
            return null;
        }

        List<Map<String, Object>> books = normalized(
                "SELECT " + BOOKS_COLUMNS + " FROM books WHERE id = ?", bookId);
        List<Map<String, Object>> accounts = normalized(
                "SELECT " + ACCOUNTS_COLUMNS + " FROM accounts WHERE book_id = ? ORDER BY id", bookId);
        List<Map<String, Object>> categories = normalized(
                "SELECT " + CATEGORIES_COLUMNS + " FROM categories WHERE book_id = ? ORDER BY id", bookId);
        // 账单只含存活行；账本 / 账户 / 分类连同墓碑一起保存，保证还原时外键完整
        List<Map<String, Object>> transactions = normalized(
                "SELECT " + TRANSACTIONS_COLUMNS + " FROM transactions WHERE book_id = ? AND is_deleted = FALSE ORDER BY id",
                bookId);

        Map<String, Object> document = new LinkedHashMap<>();
        document.put("format_version", props.getSnapshot().getFormatVersion());
        document.put("book_id", bookId.toString());
        document.put("epoch", head.get().epoch());
        document.put("snapshot_seq", head.get().seq());
        document.put("generated_at", Instant.now().toString());
        Map<String, Object> tables = new LinkedHashMap<>();
        tables.put(SnapshotDocument.TABLE_BOOKS, books);
        tables.put(SnapshotDocument.TABLE_ACCOUNTS, accounts);
        tables.put(SnapshotDocument.TABLE_CATEGORIES, categories);
        tables.put(SnapshotDocument.TABLE_TRANSACTIONS, transactions);
        document.put("tables", tables);

        Map<String, Object> rowCounts = new LinkedHashMap<>();
        rowCounts.put(SnapshotDocument.TABLE_BOOKS, books.size());
        rowCounts.put(SnapshotDocument.TABLE_ACCOUNTS, accounts.size());
        rowCounts.put(SnapshotDocument.TABLE_CATEGORIES, categories.size());
        rowCounts.put(SnapshotDocument.TABLE_TRANSACTIONS, transactions.size());

        return new Payload(head.get().epoch(), head.get().seq(), document, rowCounts);
    }

    private List<Map<String, Object>> normalized(String sql, Object... args) {
        List<Map<String, Object>> rows = new ArrayList<>();
        for (Map<String, Object> row : jdbc.queryForList(sql, args)) {
            rows.add(SnapshotDocument.normalizeRow(objectMapper, row));
        }
        return rows;
    }

    @SuppressWarnings("unchecked")
    private Map<String, Object> parseDocument(byte[] plaintext) {
        try {
            return objectMapper.readValue(plaintext, Map.class);
        } catch (Exception e) {
            throw new IllegalStateException("快照文档解析失败", e);
        }
    }

    private void requireDocumentForBook(Map<String, Object> document, UUID bookId) {
        Object docBook = document.get("book_id");
        if (docBook == null || !bookId.toString().equals(docBook.toString())) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "SNAPSHOT_BOOK_MISMATCH", "快照不属于该账本");
        }
        if (!(document.get("tables") instanceof Map)) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "SNAPSHOT_FORMAT_INVALID", "快照缺少 tables 段");
        }
    }

    @SuppressWarnings("unchecked")
    private Map<String, Object> countRows(Map<String, Object> document) {
        Map<String, Object> tables = (Map<String, Object>) document.get("tables");
        Map<String, Object> counts = new LinkedHashMap<>();
        for (String table : SnapshotDocument.TABLES) {
            Object rows = tables.get(table);
            counts.put(table, rows instanceof List<?> list ? list.size() : 0);
        }
        return counts;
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

    private record SnapshotRef(UUID id, String storageKey) {
    }
}
