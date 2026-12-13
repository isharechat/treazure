package com.isharechat.treazure.server.ops;

import com.isharechat.treazure.server.config.TreazureProperties;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * 运维任务调度入口。默认关闭（treazure.ops.enabled=false），部署时显式打开。
 * 每个任务单独捕获异常：一个账本失败不影响其余账本，也不让调度线程中断。
 */
@Component
@ConditionalOnProperty(prefix = "treazure.ops", name = "enabled", havingValue = "true")
public class MaintenanceJobs {

    private static final Logger log = LoggerFactory.getLogger(MaintenanceJobs.class);

    private final OpsRepository ops;
    private final TombstonePurgeService tombstonePurge;
    private final SnapshotService snapshotService;
    private final TreazureProperties props;

    public MaintenanceJobs(OpsRepository ops, TombstonePurgeService tombstonePurge,
                           SnapshotService snapshotService, TreazureProperties props) {
        this.ops = ops;
        this.tombstonePurge = tombstonePurge;
        this.snapshotService = snapshotService;
        this.props = props;
    }

    @Scheduled(cron = "${treazure.ops.cron.batches}")
    public void cleanupBatches() {
        run("batch_cleanup", () -> {
            Instant cutoff = Instant.now().minus(props.getOps().getBatchRetention());
            int batches = ops.deleteOldPushBatches(cutoff);
            int tokens = ops.deleteExpiredRefreshTokens(Instant.now());
            log.info("batch_cleanup done push_batches_deleted={} refresh_tokens_deleted={}", batches, tokens);
        });
    }

    @Scheduled(cron = "${treazure.ops.cron.tombstones}")
    public void purgeTombstones() {
        run("tombstone_purge", () -> {
            List<UUID> candidates = tombstonePurge.findCandidates();
            for (UUID bookId : candidates) {
                try {
                    tombstonePurge.purgeBook(bookId);
                } catch (Exception e) {
                    log.error("tombstone_purge_failed book_id={} error={}", bookId, e.getMessage(), e);
                }
            }
            log.info("tombstone_purge done books={}", candidates.size());
        });
    }

    @Scheduled(cron = "${treazure.ops.cron.snapshots}")
    public void createAutoSnapshots() {
        run("auto_snapshot", () -> {
            List<UUID> books = ops.listActiveBooks();
            int created = 0;
            for (UUID bookId : books) {
                try {
                    if (snapshotService.createAutoDailySnapshot(bookId).isPresent()) {
                        created++;
                    }
                } catch (Exception e) {
                    log.error("auto_snapshot_failed book_id={} error={}", bookId, e.getMessage(), e);
                }
            }
            log.info("auto_snapshot done books={} created={}", books.size(), created);
        });
    }

    @Scheduled(cron = "${treazure.ops.cron.retention}")
    public void applySnapshotRetention() {
        run("snapshot_retention", snapshotService::applyRetentionPolicy);
    }

    @Scheduled(cron = "${treazure.ops.cron.metadata}")
    public void cleanupMetadata() {
        run("metadata_cleanup", () -> {
            Instant cutoff = Instant.now().minus(props.getOps().getMetadataRetention());
            int conflicts = ops.deleteOldConflicts(cutoff);
            int events = ops.deleteOldBookEvents(cutoff);
            int memberEvents = ops.deleteOldMemberEvents(cutoff);
            int invites = ops.deleteOldRevokedInvites(cutoff);
            log.info("metadata_cleanup done conflicts={} events={} member_events={} invites={}",
                    conflicts, events, memberEvents, invites);
        });
    }

    @Scheduled(cron = "${treazure.ops.cron.monitor}")
    public void logOpenConflicts() {
        run("open_conflict_monitor", () -> {
            List<OpsRepository.BookOpenConflicts> counts = ops.openConflictCounts();
            for (OpsRepository.BookOpenConflicts c : counts) {
                log.warn("open_conflicts book_id={} open_count={}", c.bookId(), c.openCount());
            }
            if (counts.isEmpty()) {
                log.info("open_conflicts none");
            }
        });
    }

    private void run(String job, Runnable action) {
        try {
            action.run();
        } catch (Exception e) {
            log.error("ops_job_failed job={} error={}", job, e.getMessage(), e);
        }
    }
}
