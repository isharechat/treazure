package com.isharechat.treazure.server;

import static org.assertj.core.api.Assertions.assertThat;

import com.isharechat.treazure.server.sync.SyncMetrics;
import java.sql.Connection;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import javax.sql.DataSource;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.test.context.TestPropertySource;

@TestPropertySource(properties = "treazure.sync.lock-timeout=300ms")
class SyncConcurrencyApiTest extends SyncApiTestBase {

    @Autowired
    private DataSource dataSource;
    @Autowired
    private SyncMetrics metrics;

    @Test
    void twoMembersPushConcurrentlyWithoutDeadlock() throws Exception {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        Tokens editor = register(uniqueUsername("edt"), "可编辑");
        UUID bookId = registerBook(owner, "账本");
        acceptInvite(editor, createInvite(owner, bookId));

        UUID accountId = UUID.randomUUID();
        push(owner, bookId, 1, UUID.randomUUID(),
                List.of(change("accounts", accountId, 0, accountFields("现金"))));

        int perMember = 20;
        ExecutorService pool = Executors.newFixedThreadPool(2);
        CountDownLatch start = new CountDownLatch(1);
        List<Callable<ResponseEntity<Map<String, Object>>>> tasks = new ArrayList<>();
        for (int i = 0; i < perMember; i++) {
            tasks.add(() -> {
                start.await();
                return push(owner, bookId, 1, UUID.randomUUID(), List.of(
                        change("transactions", UUID.randomUUID(), 0, transactionFields(accountId, 100, "owner"))));
            });
            tasks.add(() -> {
                start.await();
                return push(editor, bookId, 1, UUID.randomUUID(), List.of(
                        change("transactions", UUID.randomUUID(), 0, transactionFields(accountId, 200, "editor"))));
            });
        }

        List<Future<ResponseEntity<Map<String, Object>>>> futures = new ArrayList<>();
        for (Callable<ResponseEntity<Map<String, Object>>> task : tasks) {
            futures.add(pool.submit(task));
        }
        start.countDown();
        pool.shutdown();
        assertThat(pool.awaitTermination(120, TimeUnit.SECONDS)).isTrue();

        for (Future<ResponseEntity<Map<String, Object>>> future : futures) {
            ResponseEntity<Map<String, Object>> resp = future.get();
            assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.OK);
            assertThat(results(resp).get(0)).containsEntry("status", "ACCEPTED");
        }

        // 串行化在账本行锁上：40 行都在，seq 无重复
        assertThat(jdbc.queryForObject("SELECT count(*) FROM transactions WHERE book_id = ?", Integer.class, bookId))
                .isEqualTo(perMember * 2);
        assertThat(jdbc.queryForObject(
                "SELECT count(DISTINCT sync_seq) FROM transactions WHERE book_id = ?", Integer.class, bookId))
                .isEqualTo(perMember * 2);
    }

    @Test
    void lockTimeoutReturns503WithRetryAfter() throws Exception {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");

        try (Connection conn = dataSource.getConnection()) {
            conn.setAutoCommit(false);
            try (Statement st = conn.createStatement()) {
                st.execute("SELECT 1 FROM book_sync_state WHERE book_id = '" + bookId + "' FOR UPDATE");
            }

            ResponseEntity<Map<String, Object>> resp = push(owner, bookId, 1, UUID.randomUUID(),
                    List.of(change("accounts", UUID.randomUUID(), 0, accountFields("现金"))));

            assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.SERVICE_UNAVAILABLE);
            assertThat(resp.getBody()).containsEntry("code", "UNAVAILABLE");
            assertThat(resp.getHeaders().getFirst("Retry-After")).isNotNull();
            assertThat(metrics.count(bookId, SyncMetrics.UNAVAILABLE)).isGreaterThanOrEqualTo(1L);

            conn.rollback();
        }

        // 锁释放后同一请求可以正常成功
        ResponseEntity<Map<String, Object>> after = push(owner, bookId, 1, UUID.randomUUID(),
                List.of(change("accounts", UUID.randomUUID(), 0, accountFields("现金"))));
        assertThat(after.getStatusCode()).isEqualTo(HttpStatus.OK);
    }
}
