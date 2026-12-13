package com.isharechat.treazure.server;

import static org.assertj.core.api.Assertions.assertThat;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.isharechat.treazure.server.book.BookService;
import com.isharechat.treazure.server.book.RegisterBookRequest;
import com.isharechat.treazure.server.ops.SnapshotService;
import com.isharechat.treazure.server.ops.SnapshotStorage;
import com.isharechat.treazure.server.ops.TombstonePurgeService;
import com.isharechat.treazure.server.user.User;
import com.isharechat.treazure.server.user.UserRepository;
import com.isharechat.treazure.server.util.Hashing;
import com.isharechat.treazure.server.util.UuidV7;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.Timestamp;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.HexFormat;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;

/** 运维任务骨架：墓碑硬清理、账本硬删除、每日自动快照、快照保留策略。 */
@SpringBootTest
class OpsTaskTest extends AbstractIntegrationTest {

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private UserRepository users;
    @Autowired
    private BookService bookService;
    @Autowired
    private TombstonePurgeService tombstonePurge;
    @Autowired
    private SnapshotService snapshotService;
    @Autowired
    private SnapshotStorage storage;
    @Autowired
    private ObjectMapper objectMapper;

    private UUID newBook() {
        User user = users.insert(uniqueUsername(), "运维测试", "hash-not-used");
        UUID bookId = UuidV7.randomUuid();
        bookService.register(new RegisterBookRequest(bookId, "运维账本", "CNY", null, 0, null, null),
                user.id(), "test-device");
        return bookId;
    }

    private String uniqueUsername() {
        return "ops" + UUID.randomUUID().toString().substring(0, 8);
    }

    private void insertAccount(UUID bookId, UUID userId, UUID accountId, long seq, boolean tombstone) {
        jdbc.update("""
                INSERT INTO accounts (book_id, id, name, account_type, currency, initial_balance,
                                      version, sync_seq, is_deleted, deleted_at, created_at, updated_at,
                                      created_by, updated_by)
                VALUES (?, ?, '现金', 'CASH', 'CNY', 0, 1, ?, ?, ?, NOW(), NOW(), ?, ?)
                """, bookId, accountId, seq, tombstone,
                tombstone ? Timestamp.from(Instant.now().minus(100, ChronoUnit.DAYS)) : null,
                userId, userId);
    }

    private void insertTransaction(UUID bookId, UUID userId, UUID txId, UUID accountId, long seq, boolean tombstone) {
        jdbc.update("""
                INSERT INTO transactions (book_id, id, account_id, tx_type, amount, occurred_at,
                                          version, sync_seq, is_deleted, deleted_at, created_at, updated_at,
                                          created_by, updated_by)
                VALUES (?, ?, ?, 1, 1000, NOW(), 1, ?, ?, ?, NOW(), NOW(), ?, ?)
                """, bookId, txId, accountId, seq, tombstone,
                tombstone ? Timestamp.from(Instant.now().minus(100, ChronoUnit.DAYS)) : null,
                userId, userId);
    }

    private UUID ownerOf(UUID bookId) {
        return jdbc.queryForObject("SELECT user_id FROM book_members WHERE book_id = ?", UUID.class, bookId);
    }

    @Test
    void tombstonePurgeSkipsReferencedParentAndAdvancesMinValidSeq() {
        UUID bookId = newBook();
        UUID userId = ownerOf(bookId);
        UUID accountId = UUID.randomUUID();
        UUID deadTx = UUID.randomUUID();
        UUID liveTx = UUID.randomUUID();

        insertAccount(bookId, userId, accountId, 2, true);
        insertTransaction(bookId, userId, deadTx, accountId, 3, true);
        insertTransaction(bookId, userId, liveTx, accountId, 4, false);
        jdbc.update("UPDATE book_sync_state SET current_seq = 4 WHERE book_id = ?", bookId);

        tombstonePurge.purgeBook(bookId);

        assertThat(jdbc.queryForObject("SELECT count(*) FROM transactions WHERE book_id = ? AND id = ?",
                Integer.class, bookId, deadTx)).isZero();
        // 账户墓碑仍被存活账单引用，必须跳过
        assertThat(jdbc.queryForObject("SELECT count(*) FROM accounts WHERE book_id = ? AND id = ?",
                Integer.class, bookId, accountId)).isEqualTo(1);
        assertThat(jdbc.queryForObject("SELECT min_valid_seq FROM book_sync_state WHERE book_id = ?",
                Long.class, bookId)).isEqualTo(3L);
    }

    @Test
    void hardDeleteRemovesBookMetadataAndSnapshotFiles() {
        UUID bookId = newBook();
        Optional<UUID> snapshotId = snapshotService.createAutoDailySnapshot(bookId);
        assertThat(snapshotId).isPresent();

        String storageKey = jdbc.queryForObject("SELECT storage_key FROM cloud_snapshots WHERE id = ?",
                String.class, snapshotId.get());
        Path file = storage.resolveSafe(storageKey);
        assertThat(Files.exists(file)).isTrue();

        jdbc.update("UPDATE books SET is_deleted = TRUE, deleted_at = ? WHERE id = ?",
                Timestamp.from(Instant.now().minus(100, ChronoUnit.DAYS)), bookId);

        tombstonePurge.purgeBook(bookId);

        assertThat(jdbc.queryForObject("SELECT count(*) FROM books WHERE id = ?", Integer.class, bookId)).isZero();
        assertThat(jdbc.queryForObject("SELECT count(*) FROM book_sync_state WHERE book_id = ?",
                Integer.class, bookId)).isZero();
        assertThat(jdbc.queryForObject("SELECT count(*) FROM book_members WHERE book_id = ?",
                Integer.class, bookId)).isZero();
        assertThat(jdbc.queryForObject("SELECT count(*) FROM cloud_snapshots WHERE book_id = ?",
                Integer.class, bookId)).isZero();
        assertThat(Files.exists(file)).isFalse();
    }

    @Test
    void autoSnapshotExcludesMembersAndIsIdempotent() throws Exception {
        UUID bookId = newBook();
        UUID userId = ownerOf(bookId);
        UUID accountId = UUID.randomUUID();
        insertAccount(bookId, userId, accountId, 2, false);
        insertTransaction(bookId, userId, UUID.randomUUID(), accountId, 3, false);
        jdbc.update("UPDATE book_sync_state SET current_seq = 3 WHERE book_id = ?", bookId);

        Optional<UUID> created = snapshotService.createAutoDailySnapshot(bookId);
        assertThat(created).isPresent();

        String storageKey = jdbc.queryForObject("SELECT storage_key FROM cloud_snapshots WHERE id = ?",
                String.class, created.get());
        String checksum = jdbc.queryForObject("SELECT checksum_sha256 FROM cloud_snapshots WHERE id = ?",
                String.class, created.get());
        byte[] onDisk = Files.readAllBytes(storage.resolveSafe(storageKey));
        assertThat(HexFormat.of().formatHex(Hashing.digest("SHA-256", onDisk))).isEqualTo(checksum.trim());

        JsonNode document = objectMapper.readTree(storage.decrypt(onDisk));
        assertThat(document.get("book_id").asText()).isEqualTo(bookId.toString());
        assertThat(document.get("snapshot_seq").asLong()).isEqualTo(3L);
        assertThat(document.get("tables").has("accounts")).isTrue();
        assertThat(document.get("tables").get("transactions")).hasSize(1);
        // 成员 / 邀请码 / 转让 / 冲突 / 事件一律不进快照
        assertThat(document.get("tables").has("book_members")).isFalse();
        assertThat(document.get("tables").has("book_invites")).isFalse();
        assertThat(document.get("tables").has("sync_conflicts")).isFalse();

        // 没有新变更时不重复生成
        assertThat(snapshotService.createAutoDailySnapshot(bookId)).isEmpty();
    }

    @Test
    void retentionExpiresOldSnapshotAndDeletesFile() {
        UUID bookId = newBook();
        UUID snapshotId = snapshotService.createAutoDailySnapshot(bookId).orElseThrow();
        String storageKey = jdbc.queryForObject("SELECT storage_key FROM cloud_snapshots WHERE id = ?",
                String.class, snapshotId);
        Path file = storage.resolveSafe(storageKey);
        assertThat(Files.exists(file)).isTrue();

        jdbc.update("UPDATE cloud_snapshots SET created_at = ? WHERE id = ?",
                Timestamp.from(Instant.now().minus(40, ChronoUnit.DAYS)), snapshotId);

        int expired = snapshotService.applyRetentionPolicy();
        assertThat(expired).isGreaterThanOrEqualTo(1);
        assertThat(jdbc.queryForObject("SELECT status FROM cloud_snapshots WHERE id = ?", String.class, snapshotId))
                .isEqualTo("EXPIRED");
        assertThat(Files.exists(file)).isFalse();
    }

    @Test
    void storageRejectsPathTraversal() {
        org.junit.jupiter.api.Assertions.assertThrows(RuntimeException.class,
                () -> storage.resolveSafe("../../etc/passwd"));
        org.junit.jupiter.api.Assertions.assertThrows(RuntimeException.class,
                () -> storage.resolveSafe("/etc/passwd"));
    }
}
