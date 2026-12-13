package com.isharechat.treazure.server.sync;

import java.util.LinkedHashMap;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentMap;
import java.util.concurrent.atomic.LongAdder;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;

/**
 * 同步可观测性（05 §4）：按账本记录 409 / 426 / 403 / REJECTED / force_full_resync 计数。
 * 个人使用不引入 Sentry，全部落本地结构化日志；CURSOR_AHEAD 意味着存在未递增纪元的回档，必须告警。
 */
@Component
public class SyncMetrics {

    private static final Logger log = LoggerFactory.getLogger(SyncMetrics.class);

    public static final String EPOCH_MISMATCH = "epoch_mismatch";
    public static final String CONFLICT_SET_CHANGED = "conflict_set_changed";
    public static final String CLIENT_TOO_OLD = "client_too_old";
    public static final String FORBIDDEN = "forbidden";
    public static final String REJECTED = "rejected";
    public static final String CONFLICT = "conflict";
    public static final String FORCE_FULL_RESYNC = "force_full_resync";
    public static final String UNAVAILABLE = "unavailable";

    private final ConcurrentMap<UUID, ConcurrentMap<String, LongAdder>> counters = new ConcurrentHashMap<>();

    public void increment(UUID bookId, String metric) {
        if (bookId == null) {
            return;
        }
        counters.computeIfAbsent(bookId, k -> new ConcurrentHashMap<>())
                .computeIfAbsent(metric, k -> new LongAdder()).increment();
    }

    public long count(UUID bookId, String metric) {
        ConcurrentMap<String, LongAdder> book = counters.get(bookId);
        if (book == null) {
            return 0L;
        }
        LongAdder adder = book.get(metric);
        return adder == null ? 0L : adder.sum();
    }

    public Map<String, Long> snapshot(UUID bookId) {
        Map<String, Long> result = new LinkedHashMap<>();
        ConcurrentMap<String, LongAdder> book = counters.get(bookId);
        if (book != null) {
            book.forEach((k, v) -> result.put(k, v.sum()));
        }
        return result;
    }

    public void epochMismatch(UUID bookId, int clientEpoch, int serverEpoch) {
        increment(bookId, EPOCH_MISMATCH);
        log.warn("sync_epoch_mismatch book_id={} client_epoch={} server_epoch={}", bookId, clientEpoch, serverEpoch);
    }

    public void clientTooOld(UUID bookId, int protocol, int minProtocol) {
        increment(bookId, CLIENT_TOO_OLD);
        log.warn("sync_client_too_old book_id={} protocol={} min_protocol={}", bookId, protocol, minProtocol);
    }

    public void forbidden(UUID bookId, String code) {
        increment(bookId, FORBIDDEN);
        log.info("sync_forbidden book_id={} code={}", bookId, code);
    }

    public void rejected(UUID bookId, String table, UUID rowId, String reason, String detail) {
        increment(bookId, REJECTED);
        log.info("sync_row_rejected book_id={} table={} row_id={} reason={} detail={}",
                bookId, table, rowId, reason, detail);
    }

    public void conflictOpened(UUID bookId, String table, UUID rowId, UUID conflictId) {
        increment(bookId, CONFLICT);
        log.info("sync_conflict_opened book_id={} table={} row_id={} conflict_id={}", bookId, table, rowId, conflictId);
    }

    public void conflictSetChanged(UUID bookId, String message) {
        increment(bookId, CONFLICT_SET_CHANGED);
        log.info("sync_conflict_set_changed book_id={} reason={}", bookId, message);
    }

    public void unavailable(UUID bookId, String reason) {
        increment(bookId, UNAVAILABLE);
        log.warn("sync_unavailable book_id={} reason={}", bookId, reason);
    }

    public void forceFullResync(UUID bookId, String reason, long cursor, long currentSeq, long minValidSeq) {
        increment(bookId, FORCE_FULL_RESYNC);
        if ("CURSOR_AHEAD".equals(reason)) {
            // 游标超前意味着服务端回档却没递增纪元，属运维事故，必须告警
            log.error("sync_cursor_ahead_alert book_id={} cursor={} current_seq={} min_valid_seq={}",
                    bookId, cursor, currentSeq, minValidSeq);
        } else {
            log.info("sync_cursor_expired book_id={} cursor={} min_valid_seq={}", bookId, cursor, minValidSeq);
        }
    }
}
