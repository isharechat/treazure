package com.isharechat.treazure.server.sync;

import com.isharechat.treazure.server.common.ApiException;
import com.isharechat.treazure.server.config.TreazureProperties;
import java.sql.SQLException;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DataAccessException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * 同步接口的事务边界。
 *
 * 写事务：READ COMMITTED + 事务开头 {@code SET LOCAL lock_timeout}（02 §3）；
 * 读事务：REPEATABLE READ READ ONLY（02 §4，P0 #6）。
 *
 * lock_timeout / 死锁一律翻译成 503 UNAVAILABLE + Retry-After：客户端退避重试，
 * 绝不把「暂时拿不到锁」渲染成冲突或权限失败。
 */
@Component
public class SyncTx {

    private static final Logger log = LoggerFactory.getLogger(SyncTx.class);

    /** PostgreSQL lock_not_available（lock_timeout 到期）。 */
    private static final String SQLSTATE_LOCK_TIMEOUT = "55P03";
    /** deadlock_detected。 */
    private static final String SQLSTATE_DEADLOCK = "40P01";

    private final JdbcTemplate jdbc;
    private final TreazureProperties props;
    private final SyncMetrics metrics;
    private final TransactionTemplate write;
    private final TransactionTemplate readOnly;

    public SyncTx(JdbcTemplate jdbc, TreazureProperties props, SyncMetrics metrics,
                  PlatformTransactionManager txManager) {
        this.jdbc = jdbc;
        this.props = props;
        this.metrics = metrics;
        this.write = new TransactionTemplate(txManager);
        this.readOnly = new TransactionTemplate(txManager);
        this.readOnly.setIsolationLevel(TransactionDefinition.ISOLATION_REPEATABLE_READ);
        this.readOnly.setReadOnly(true);
    }

    public interface Work<T> {
        T run();
    }

    /** 锁内写事务：开头设置 lock_timeout，结束时翻译锁超时。 */
    public <T> T inWrite(Work<T> work) {
        return inWrite(null, work);
    }

    public <T> T inWrite(UUID bookId, Work<T> work) {
        try {
            return write.execute(status -> {
                jdbc.execute("SET LOCAL lock_timeout = '" + props.getSync().getLockTimeout().toMillis() + "ms'");
                return work.run();
            });
        } catch (DataAccessException e) {
            throw translate(bookId, e);
        }
    }

    public void inWriteVoid(Runnable work) {
        inWrite(() -> {
            work.run();
            return null;
        });
    }

    /** 一致性只读事务（Pull / Snapshot / 还原阶段 2）。 */
    public <T> T inReadOnly(Work<T> work) {
        try {
            return readOnly.execute(status -> work.run());
        } catch (DataAccessException e) {
            throw translate(null, e);
        }
    }

    private RuntimeException translate(UUID bookId, DataAccessException e) {
        String sqlState = sqlState(e);
        if (SQLSTATE_LOCK_TIMEOUT.equals(sqlState) || SQLSTATE_DEADLOCK.equals(sqlState)) {
            String reason = SQLSTATE_DEADLOCK.equals(sqlState) ? "DEADLOCK" : "LOCK_TIMEOUT";
            metrics.unavailable(bookId, reason);
            log.warn("sync_lock_unavailable book_id={} sql_state={} message={}",
                    bookId, sqlState, e.getMostSpecificCause().getMessage());
            return ApiException.of(HttpStatus.SERVICE_UNAVAILABLE, "UNAVAILABLE", "账本正忙，请稍后重试")
                    .with("retry_after", props.getSync().getRetryAfterSeconds())
                    .with("reason", reason);
        }
        return e;
    }

    private static String sqlState(Throwable e) {
        Throwable cursor = e;
        while (cursor != null) {
            if (cursor instanceof SQLException sql) {
                return sql.getSQLState();
            }
            cursor = cursor.getCause();
        }
        return null;
    }
}
