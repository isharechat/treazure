package com.isharechat.treazure.server.ops;

import com.isharechat.treazure.server.common.ApiException;
import com.isharechat.treazure.server.config.TreazureProperties;
import com.isharechat.treazure.server.util.Hashing;
import java.io.IOException;
import java.io.InputStream;
import java.io.UncheckedIOException;
import java.nio.ByteBuffer;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardCopyOption;
import java.security.SecureRandom;
import java.util.Base64;
import java.util.HexFormat;
import java.util.UUID;
import javax.crypto.Cipher;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.SecretKeySpec;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/**
 * 本地快照文件存储（Docker volume 挂载目录）。
 *
 * 红线：文件 I/O 绝不在数据库行锁内进行——所有写入 / 删除都由调用方安排在事务之外。
 * 写入与读取两侧都做路径穿越校验：规范化后必须仍位于快照根目录内，拒绝 .. / 绝对路径 / 符号链接。
 * 文件内容 AES-256-GCM 加密，校验和取「落盘密文」的 SHA-256（下载方能直接复核）。
 */
@Component
public class SnapshotStorage {

    private static final int GCM_IV_BYTES = 12;
    private static final int GCM_TAG_BITS = 128;

    private final TreazureProperties props;
    private final SecureRandom random = new SecureRandom();
    private volatile SecretKeySpec cachedKey;

    public SnapshotStorage(TreazureProperties props) {
        this.props = props;
    }

    public record WrittenFile(String storageKey, String checksumSha256, long sizeBytes) {
    }

    public String storageKeyFor(UUID bookId, UUID snapshotId) {
        return bookId + "/" + snapshotId + ".snap";
    }

    /** 加密并落盘，返回相对路径、校验和与字节数。调用方必须已处于事务之外。 */
    public WrittenFile write(UUID bookId, UUID snapshotId, byte[] plaintext) {
        byte[] fileBytes;
        try {
            byte[] iv = new byte[GCM_IV_BYTES];
            random.nextBytes(iv);
            Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.ENCRYPT_MODE, key(), new GCMParameterSpec(GCM_TAG_BITS, iv));
            byte[] ciphertext = cipher.doFinal(plaintext);

            ByteBuffer buffer = ByteBuffer.allocate(GCM_IV_BYTES + ciphertext.length);
            buffer.put(iv).put(ciphertext);
            fileBytes = buffer.array();
        } catch (Exception e) {
            throw new IllegalStateException("快照加密失败", e);
        }
        return writeCiphertext(bookId, snapshotId, fileBytes);
    }

    /**
     * 直接落盘已经是服务端密文的文件（CLIENT_UPLOAD：客户端上传的是此前下载的快照文件）。
     * 校验和同样取「落盘字节」的 SHA-256，下载方可直接复核。调用方必须已处于事务之外。
     */
    public WrittenFile writeCiphertext(UUID bookId, UUID snapshotId, byte[] fileBytes) {
        String storageKey = storageKeyFor(bookId, snapshotId);
        Path target = resolveSafe(storageKey);
        try {
            Files.createDirectories(target.getParent());
            Path tmp = target.resolveSibling(target.getFileName() + ".tmp");
            Files.write(tmp, fileBytes);
            Files.move(tmp, target, StandardCopyOption.REPLACE_EXISTING);

            byte[] onDisk = Files.readAllBytes(target);
            return new WrittenFile(storageKey,
                    HexFormat.of().formatHex(Hashing.digest("SHA-256", onDisk)),
                    onDisk.length);
        } catch (IOException e) {
            throw new UncheckedIOException("快照文件写入失败", e);
        }
    }

    /** 读取整份密文（还原 / 上传校验用；下载接口走 openCiphertextStream 流式返回）。 */
    public byte[] readCiphertext(String storageKey) {
        try (InputStream in = openCiphertextStream(storageKey)) {
            return in.readAllBytes();
        } catch (IOException e) {
            throw new UncheckedIOException("快照文件读取失败", e);
        }
    }

    /** 流式读取密文（下载接口用，不要整文件读进内存）。 */
    public InputStream openCiphertextStream(String storageKey) {
        Path target = resolveSafe(storageKey);
        try {
            return Files.newInputStream(target);
        } catch (IOException e) {
            throw ApiException.of(HttpStatus.NOT_FOUND, "SNAPSHOT_FILE_MISSING", "快照文件不存在或已被清理");
        }
    }

    public byte[] decrypt(byte[] fileBytes) {
        try {
            byte[] iv = new byte[GCM_IV_BYTES];
            System.arraycopy(fileBytes, 0, iv, 0, GCM_IV_BYTES);
            Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.DECRYPT_MODE, key(), new GCMParameterSpec(GCM_TAG_BITS, iv));
            return cipher.doFinal(fileBytes, GCM_IV_BYTES, fileBytes.length - GCM_IV_BYTES);
        } catch (Exception e) {
            throw new IllegalStateException("快照解密失败", e);
        }
    }

    /** 删除快照文件；文件不存在视为成功（幂等）。 */
    public void delete(String storageKey) {
        if (storageKey == null || storageKey.isBlank()) {
            return;
        }
        Path target = resolveSafe(storageKey);
        try {
            Files.deleteIfExists(target);
        } catch (IOException e) {
            throw new UncheckedIOException("快照文件删除失败", e);
        }
    }

    public Path resolveSafe(String storageKey) {
        Path root = root();
        if (storageKey == null || storageKey.isBlank()) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "INVALID_STORAGE_KEY", "快照路径为空");
        }
        Path raw = Paths.get(storageKey);
        if (raw.isAbsolute() || storageKey.contains("..")) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "INVALID_STORAGE_KEY", "快照路径非法");
        }
        Path target = root.resolve(raw).normalize();
        if (!target.startsWith(root)) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "INVALID_STORAGE_KEY", "快照路径越界");
        }
        try {
            if (Files.exists(target) && !target.toRealPath().startsWith(root.toRealPath())) {
                throw ApiException.of(HttpStatus.BAD_REQUEST, "INVALID_STORAGE_KEY", "快照路径指向符号链接");
            }
        } catch (IOException e) {
            throw new UncheckedIOException("快照路径校验失败", e);
        }
        return target;
    }

    private Path root() {
        return Paths.get(props.getSnapshot().getDir()).toAbsolutePath().normalize();
    }

    private SecretKeySpec key() {
        SecretKeySpec key = cachedKey;
        if (key == null) {
            String raw = props.getSnapshot().getEncryptionKey();
            if (raw == null || raw.isBlank()) {
                throw new IllegalStateException("SNAPSHOT_ENCRYPTION_KEY 未配置，无法执行快照任务");
            }
            byte[] decoded = Base64.getDecoder().decode(raw.trim());
            if (decoded.length != 32) {
                throw new IllegalStateException("SNAPSHOT_ENCRYPTION_KEY 必须是 Base64 编码的 32 字节密钥");
            }
            key = new SecretKeySpec(decoded, "AES");
            cachedKey = key;
        }
        return key;
    }
}
