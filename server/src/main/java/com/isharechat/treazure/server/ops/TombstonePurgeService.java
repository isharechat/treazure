package com.isharechat.treazure.server.ops;

import com.isharechat.treazure.server.book.BookGuard;
import com.isharechat.treazure.server.config.TreazureProperties;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * 墓碑硬清理（按账本逐本执行）。
 *
 * 规则：只清理删除超过 90 天的墓碑；子表优先；仍被存活或未清理子记录引用的父墓碑跳过；
 * min_valid_seq 推进到本次被清理墓碑的最大 seq（低于该值的设备必须全量重拉）。
 *
 * 与 01 文档脚本的两处修正（实现必须可执行，文档脚本按原顺序会撞外键）：
 *   1. 账本硬删除时先删子表（含 sync_push_batches，文档脚本遗漏）再删 books 行；
 *      文档脚本先删 books 行，而 book_members 等外键是 IMMEDIATE，语句会直接失败。
 *   2. 本地快照文件在事务之外删除：先把元数据置 EXPIRED 并提交，再删文件，最后进锁内事务删行。
 *      红线「绝不在数据库行锁内做快照文件 I/O」优先于「先删文件再删行」的字面顺序。
 */
@Service
public class TombstonePurgeService {

    private static final Logger log = LoggerFactory.getLogger(TombstonePurgeService.class);
    private static final int CATEGORY_LOOP_LIMIT = 10;

    private final JdbcTemplate jdbc;
    private final BookGuard guard;
    private final SnapshotStorage storage;
    private final TreazureProperties props;
    private final TransactionTemplate tx;

    public TombstonePurgeService(JdbcTemplate jdbc, BookGuard guard, SnapshotStorage storage,
                                 TreazureProperties props, PlatformTransactionManager txManager) {
        this.jdbc = jdbc;
        this.guard = guard;
        this.storage = storage;
        this.props = props;
        this.tx = new TransactionTemplate(txManager);
    }

    /** 找出有到期墓碑、或已满足账本硬删除条件的账本。 */
    public List<UUID> findCandidates() {
        Timestamp cutoff = Timestamp.from(Instant.now().minus(props.getOps().getTombstoneRetention()));
        return jdbc.query("""
                SELECT id FROM books WHERE is_deleted AND deleted_at < ?
                UNION
                SELECT book_id FROM transactions WHERE is_deleted AND deleted_at < ?
                UNION
                SELECT book_id FROM categories   WHERE is_deleted AND deleted_at < ?
                UNION
                SELECT book_id FROM accounts     WHERE is_deleted AND deleted_at < ?
                """,
                (rs, n) -> rs.getObject(1, UUID.class), cutoff, cutoff, cutoff, cutoff);
    }

    public void purgeBook(UUID bookId) {
        Timestamp cutoff = Timestamp.from(Instant.now().minus(props.getOps().getTombstoneRetention()));

        // 阶段 A：无锁判断是否走账本硬删除
        boolean hardDelete = eligibleForHardDelete(bookId, cutoff);
        if (hardDelete) {
            List<String> keys = jdbc.query(
                    "SELECT storage_key FROM cloud_snapshots WHERE book_id = ? AND storage_key IS NOT NULL",
                    (rs, n) -> rs.getString(1), bookId);
            // 阶段 B：先让这些快照不可还原（短事务提交），再在事务外删文件
            tx.executeWithoutResult(status -> jdbc.update(
                    "UPDATE cloud_snapshots SET status = 'EXPIRED' WHERE book_id = ? AND status = 'READY'", bookId));
            for (String key : keys) {
                storage.delete(key);
            }
        }

        // 阶段 C：锁内短事务
        tx.executeWithoutResult(status -> {
            guard.lockBook(bookId);
            long maxSeq = 0L;
            maxSeq = Math.max(maxSeq, purgeTransactions(bookId, cutoff));
            for (int i = 0; i < CATEGORY_LOOP_LIMIT; i++) {
                long seq = purgeCategories(bookId, cutoff);
                if (seq == 0L) {
                    break;
                }
                maxSeq = Math.max(maxSeq, seq);
            }
            maxSeq = Math.max(maxSeq, purgeAccounts(bookId, cutoff));

            boolean bookGone = false;
            if (hardDelete && noChildRows(bookId) && bookRowDeletable(bookId, cutoff)) {
                deleteBookMetadata(bookId);
                // book_sync_state 对 books 是 IMMEDIATE 外键，必须先删控制行再删账本行
                jdbc.update("DELETE FROM book_sync_state WHERE book_id = ?", bookId);
                jdbc.update("DELETE FROM books WHERE id = ?", bookId);
                bookGone = true;
            }

            if (!bookGone) {
                jdbc.update("""
                        UPDATE book_sync_state
                        SET min_valid_seq = GREATEST(min_valid_seq, ?), updated_at = NOW()
                        WHERE book_id = ?
                        """, maxSeq, bookId);
            }
            log.info("tombstone_purge book_id={} hard_delete={} max_purged_seq={}", bookId, bookGone, maxSeq);
        });
    }

    private long purgeTransactions(UUID bookId, Timestamp cutoff) {
        return maxSeq(jdbc.query("""
                DELETE FROM transactions
                WHERE book_id = ? AND is_deleted AND deleted_at < ?
                RETURNING sync_seq
                """, (rs, n) -> rs.getLong(1), bookId, cutoff));
    }

    private long purgeCategories(UUID bookId, Timestamp cutoff) {
        return maxSeq(jdbc.query("""
                DELETE FROM categories c
                WHERE c.book_id = ? AND c.is_deleted AND c.deleted_at < ?
                  AND NOT EXISTS (SELECT 1 FROM categories ch WHERE ch.book_id = c.book_id AND ch.parent_id = c.id)
                  AND NOT EXISTS (SELECT 1 FROM transactions t WHERE t.book_id = c.book_id AND t.category_id = c.id)
                RETURNING c.sync_seq
                """, (rs, n) -> rs.getLong(1), bookId, cutoff));
    }

    private long purgeAccounts(UUID bookId, Timestamp cutoff) {
        return maxSeq(jdbc.query("""
                DELETE FROM accounts a
                WHERE a.book_id = ? AND a.is_deleted AND a.deleted_at < ?
                  AND NOT EXISTS (SELECT 1 FROM transactions t
                                  WHERE t.book_id = a.book_id AND (t.account_id = a.id OR t.to_account_id = a.id))
                RETURNING a.sync_seq
                """, (rs, n) -> rs.getLong(1), bookId, cutoff));
    }

    private boolean eligibleForHardDelete(UUID bookId, Timestamp cutoff) {
        return jdbc.query("""
                SELECT 1 FROM books b
                WHERE b.id = ? AND b.is_deleted AND b.deleted_at < ?
                  AND NOT EXISTS (SELECT 1 FROM accounts a     WHERE a.book_id = b.id)
                  AND NOT EXISTS (SELECT 1 FROM categories c   WHERE c.book_id = b.id)
                  AND NOT EXISTS (SELECT 1 FROM transactions t WHERE t.book_id = b.id)
                """, (rs, n) -> 1, bookId, cutoff).stream().findFirst().isPresent();
    }

    private boolean bookRowDeletable(UUID bookId, Timestamp cutoff) {
        return jdbc.query("SELECT 1 FROM books WHERE id = ? AND is_deleted AND deleted_at < ?",
                (rs, n) -> 1, bookId, cutoff).stream().findFirst().isPresent();
    }

    private boolean noChildRows(UUID bookId) {        Long n = jdbc.queryForObject("""
                SELECT (SELECT count(*) FROM accounts WHERE book_id = ?)
                     + (SELECT count(*) FROM categories WHERE book_id = ?)
                     + (SELECT count(*) FROM transactions WHERE book_id = ?)
                """, Long.class, bookId, bookId, bookId);
        return n == null || n == 0L;
    }

    /** 按外键依赖顺序清理该账本的服务端元数据（子表优先，最后由调用方删 books 行）。 */
    private void deleteBookMetadata(UUID bookId) {
        jdbc.update("DELETE FROM sync_restore_logs      WHERE book_id = ?", bookId);
        jdbc.update("DELETE FROM cloud_snapshots        WHERE book_id = ?", bookId);
        jdbc.update("DELETE FROM sync_push_batches      WHERE book_id = ?", bookId);
        jdbc.update("DELETE FROM book_member_events     WHERE book_id = ?", bookId);
        jdbc.update("DELETE FROM book_transfer_requests WHERE book_id = ?", bookId);
        jdbc.update("DELETE FROM book_invites           WHERE book_id = ?", bookId);
        jdbc.update("DELETE FROM book_members           WHERE book_id = ?", bookId);
        jdbc.update("DELETE FROM sync_conflicts         WHERE book_id = ?", bookId);
        jdbc.update("DELETE FROM book_events            WHERE book_id = ?", bookId);
    }

    private static long maxSeq(List<Long> seqs) {
        return seqs.stream().mapToLong(Long::longValue).max().orElse(0L);
    }
}
