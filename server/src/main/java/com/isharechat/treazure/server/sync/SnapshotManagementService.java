package com.isharechat.treazure.server.sync;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.isharechat.treazure.server.common.ApiException;
import com.isharechat.treazure.server.config.TreazureProperties;
import com.isharechat.treazure.server.ops.SnapshotService;
import com.isharechat.treazure.server.ops.SnapshotStorage;
import com.isharechat.treazure.server.util.Hashing;
import java.io.ByteArrayInputStream;
import java.io.InputStream;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

/**
 * 快照管理接口（02 §7）。
 *
 * - 列表：ACTIVE 成员可见，PRE_RESTORE_GUARD 对全体成员可见（撤销还原的唯一手段）；
 * - 手动创建 / 上传：仅 OWNER（备份是整本账本快照，等于持有他人全部数据且难以追溯）；
 * - 下载：ACTIVE 成员，直接返回文件流 + checksum_sha256 + format_version（个人使用不做签名 URL）。
 */
@Service
public class SnapshotManagementService {

    private final JdbcTemplate jdbc;
    private final SyncGuard guard;
    private final SyncTx tx;
    private final SyncRowCodec codec;
    private final SnapshotService snapshots;
    private final SnapshotStorage storage;
    private final TreazureProperties props;
    private final ObjectMapper mapper;

    public SnapshotManagementService(JdbcTemplate jdbc, SyncGuard guard, SyncTx tx, SyncRowCodec codec,
                                     SnapshotService snapshots, SnapshotStorage storage, TreazureProperties props,
                                     ObjectMapper mapper) {
        this.jdbc = jdbc;
        this.guard = guard;
        this.tx = tx;
        this.codec = codec;
        this.snapshots = snapshots;
        this.storage = storage;
        this.props = props;
        this.mapper = mapper;
    }

    public List<Map<String, Object>> list(UUID bookId, UUID userId, int epoch) {
        return tx.inReadOnly(() -> {
            SyncGuard.BookState state = guard.readState(bookId);
            guard.requireEpoch(bookId, state, epoch);
            guard.requireActiveMember(bookId, userId);

            List<Map<String, Object>> result = new ArrayList<>();
            for (Map<String, Object> row : jdbc.queryForList("""
                    SELECT id, sync_epoch, snapshot_seq, format_version, trigger_type, status,
                           checksum_sha256, size_bytes, row_counts::text AS row_counts,
                           source_device_id, created_by, created_at
                    FROM cloud_snapshots
                    WHERE book_id = ? AND status = 'READY'
                    ORDER BY created_at DESC
                    """, bookId)) {
                Map<String, Object> view = new LinkedHashMap<>();
                view.put("snapshot_id", row.get("id"));
                view.put("sync_epoch", row.get("sync_epoch"));
                view.put("snapshot_seq", row.get("snapshot_seq"));
                view.put("format_version", row.get("format_version"));
                view.put("trigger_type", row.get("trigger_type"));
                view.put("status", row.get("status"));
                view.put("checksum_sha256", row.get("checksum_sha256"));
                view.put("size_bytes", row.get("size_bytes"));
                view.put("row_counts", readJson(row.get("row_counts")));
                view.put("source_device_id", row.get("source_device_id"));
                view.put("created_by", row.get("created_by"));
                view.put("created_at", codec.normalize(row.get("created_at")));
                result.add(view);
            }
            return result;
        });
    }

    public Map<String, Object> create(UUID bookId, UUID userId, String deviceId, int epoch) {
        SnapshotService.Payload payload = tx.inReadOnly(() -> {
            guard.requireEpoch(bookId, guard.readState(bookId), epoch);
            guard.requireOwner(bookId, userId);
            return snapshots.readManualPayload(bookId);
        });
        UUID snapshotId = snapshots.persistManual(bookId, payload, userId, deviceId);
        return view(bookId, snapshotId);
    }

    public Map<String, Object> upload(UUID bookId, UUID userId, String deviceId, int epoch,
                                      byte[] body, String checksum) {
        if (body == null || body.length == 0) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "上传内容为空");
        }
        if (body.length > props.getSync().getMaxUploadBytes()) {
            throw ApiException.of(HttpStatus.PAYLOAD_TOO_LARGE, "PAYLOAD_TOO_LARGE",
                    "快照文件超过上限 " + props.getSync().getMaxUploadBytes() + " 字节");
        }
        requireOwnerWithEpoch(bookId, userId, epoch);
        UUID snapshotId = snapshots.createClientUploadSnapshot(bookId, userId, deviceId, body, checksum);
        return view(bookId, snapshotId);
    }

    private void requireOwnerWithEpoch(UUID bookId, UUID userId, int epoch) {
        tx.inReadOnly(() -> {
            guard.requireEpoch(bookId, guard.readState(bookId), epoch);
            guard.requireOwner(bookId, userId);
            return null;
        });
    }

    public record Download(InputStream stream, String checksumSha256, int formatVersion, long sizeBytes,
                           UUID snapshotId) {
    }

    public Download download(UUID bookId, UUID userId, int epoch, UUID snapshotId) {
        Map<String, Object> meta = tx.inReadOnly(() -> {
            SyncGuard.BookState state = guard.readState(bookId);
            guard.requireEpoch(bookId, state, epoch);
            guard.requireActiveMember(bookId, userId);

            return jdbc.queryForList("""
                    SELECT storage_key, checksum_sha256, format_version, size_bytes FROM cloud_snapshots
                    WHERE id = ? AND book_id = ? AND status = 'READY'
                    """, snapshotId, bookId).stream().findFirst()
                    .orElseThrow(() -> ApiException.of(HttpStatus.NOT_FOUND, "SNAPSHOT_NOT_FOUND", "快照不存在或不可下载"));
        });

        // 事务外读取密文、校验磁盘完整性并解密为明文 JSON，避免客户端持有服务端 SNAPSHOT_ENCRYPTION_KEY
        byte[] ciphertext = storage.readCiphertext((String) meta.get("storage_key"));
        String expectedDiskSha = ((String) meta.get("checksum_sha256")).trim();
        String actualDiskSha = HexFormat.of().formatHex(Hashing.digest("SHA-256", ciphertext));
        if (!actualDiskSha.equalsIgnoreCase(expectedDiskSha)) {
            throw ApiException.of(HttpStatus.CONFLICT, "SNAPSHOT_CHECKSUM_MISMATCH", "快照文件校验和不一致");
        }
        byte[] plaintext = storage.decrypt(ciphertext);
        String plaintextSha = HexFormat.of().formatHex(Hashing.digest("SHA-256", plaintext));
        return new Download(new ByteArrayInputStream(plaintext), plaintextSha,
                ((Number) meta.get("format_version")).intValue(), plaintext.length, snapshotId);
    }

    private Map<String, Object> view(UUID bookId, UUID snapshotId) {
        Map<String, Object> row = jdbc.queryForList("""
                SELECT id, sync_epoch, snapshot_seq, format_version, trigger_type, status,
                       checksum_sha256, size_bytes, row_counts::text AS row_counts, created_at
                FROM cloud_snapshots WHERE id = ? AND book_id = ?
                """, snapshotId, bookId).stream().findFirst()
                .orElseThrow(() -> ApiException.of(HttpStatus.NOT_FOUND, "SNAPSHOT_NOT_FOUND", "快照不存在"));
        Map<String, Object> view = new LinkedHashMap<>();
        view.put("snapshot_id", row.get("id"));
        view.put("sync_epoch", row.get("sync_epoch"));
        view.put("snapshot_seq", row.get("snapshot_seq"));
        view.put("format_version", row.get("format_version"));
        view.put("trigger_type", row.get("trigger_type"));
        view.put("status", row.get("status"));
        view.put("checksum_sha256", row.get("checksum_sha256"));
        view.put("size_bytes", row.get("size_bytes"));
        view.put("row_counts", readJson(row.get("row_counts")));
        view.put("created_at", codec.normalize(row.get("created_at")));
        return view;
    }

    private Object readJson(Object value) {
        if (value == null) {
            return null;
        }
        try {
            return mapper.readTree(value.toString());
        } catch (Exception e) {
            throw new IllegalStateException("row_counts JSON 解析失败", e);
        }
    }
}
