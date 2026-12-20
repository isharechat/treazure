package com.isharechat.treazure.server;

import static org.assertj.core.api.Assertions.assertThat;

import com.isharechat.treazure.server.sync.SyncMetrics;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

class SyncPullSnapshotApiTest extends SyncApiTestBase {

    @Autowired
    private SyncMetrics metrics;

    @Test
    void pullMergesFourTablesWithActorsAndHighWatermark() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        Tokens editor = register(uniqueUsername("edt"), "可编辑");
        UUID bookId = registerBook(owner, "账本");
        acceptInvite(editor, createInvite(owner, bookId));

        UUID accountId = UUID.randomUUID();
        UUID txId = UUID.randomUUID();
        push(owner, bookId, 1, UUID.randomUUID(), List.of(
                change("accounts", accountId, 0, accountFields("现金"))));
        push(editor, bookId, 1, UUID.randomUUID(), List.of(
                change("transactions", txId, 0, transactionFields(accountId, 2350, "午饭"))));

        ResponseEntity<Map<String, Object>> resp = syncGet(
                "/api/v1/books/" + bookId + "/sync/pull?cursor=0", owner.accessToken(), 1);

        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(resp.getBody()).containsEntry("force_full_resync", false)
                .containsEntry("has_more", false);
        assertThat(resp.getBody().get("high_watermark")).isEqualTo((int) currentSeq(bookId));

        @SuppressWarnings("unchecked")
        List<Map<String, Object>> changes = (List<Map<String, Object>>) resp.getBody().get("changes");
        // 账本行（seq=1）+ 账户 + 账单
        assertThat(changes).hasSize(3);
        assertThat(changes).extracting(c -> c.get("table"))
                .containsExactly("books", "accounts", "transactions");
        Map<String, Object> tx = changes.get(2);
        assertThat(tx).containsEntry("created_by_display_name", "可编辑")
                .containsEntry("updated_by_display_name", "可编辑");
        @SuppressWarnings("unchecked")
        Map<String, Object> fields = (Map<String, Object>) tx.get("fields");
        assertThat(fields).containsEntry("amount", 2350).containsEntry("note", "午饭");
    }

    @Test
    void pullPaginatesWithoutLosingRows() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");
        UUID accountId = UUID.randomUUID();
        push(owner, bookId, 1, UUID.randomUUID(),
                List.of(change("accounts", accountId, 0, accountFields("现金"))));
        for (int i = 0; i < 3; i++) {
            push(owner, bookId, 1, UUID.randomUUID(), List.of(
                    change("transactions", UUID.randomUUID(), 0, transactionFields(accountId, 100 + i, "n" + i))));
        }

        long cursor = 0;
        int total = 0;
        boolean hasMore = true;
        while (hasMore) {
            ResponseEntity<Map<String, Object>> resp = syncGet(
                    "/api/v1/books/" + bookId + "/sync/pull?cursor=" + cursor + "&limit=2", owner.accessToken(), 1);
            @SuppressWarnings("unchecked")
            List<Map<String, Object>> changes = (List<Map<String, Object>>) resp.getBody().get("changes");
            total += changes.size();
            cursor = ((Number) resp.getBody().get("next_cursor")).longValue();
            hasMore = Boolean.TRUE.equals(resp.getBody().get("has_more"));
        }
        // 账本行 + 账户 + 3 笔账单
        assertThat(total).isEqualTo(5);
        assertThat(cursor).isEqualTo(currentSeq(bookId));
    }

    @Test
    void cursorAheadForcesFullResync() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");

        ResponseEntity<Map<String, Object>> resp = syncGet(
                "/api/v1/books/" + bookId + "/sync/pull?cursor=9999", owner.accessToken(), 1);

        assertThat(resp.getBody()).containsEntry("force_full_resync", true)
                .containsEntry("resync_reason", "CURSOR_AHEAD");
        assertThat(resp.getBody().get("changes")).isEqualTo(List.of());
    }

    @Test
    void cursorExpiredForcesFullResync() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");
        jdbc.update("UPDATE book_sync_state SET min_valid_seq = 5, current_seq = 5 WHERE book_id = ?", bookId);

        ResponseEntity<Map<String, Object>> resp = syncGet(
                "/api/v1/books/" + bookId + "/sync/pull?cursor=1", owner.accessToken(), 1);

        assertThat(resp.getBody()).containsEntry("force_full_resync", true)
                .containsEntry("resync_reason", "CURSOR_EXPIRED");
    }

    @Test
    void pullWithStaleEpochReturns409() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");
        jdbc.update("UPDATE book_sync_state SET sync_epoch = 3 WHERE book_id = ?", bookId);

        ResponseEntity<Map<String, Object>> resp = syncGet(
                "/api/v1/books/" + bookId + "/sync/pull?cursor=0", owner.accessToken(), 1);

        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.CONFLICT);
        assertThat(resp.getBody()).containsEntry("code", "EPOCH_MISMATCH").containsEntry("server_epoch", 3);
    }

    @Test
    void snapshotPagesWithOpaqueCursorAndKeepsParentTombstones() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");
        UUID accountId = UUID.randomUUID();
        UUID aliveTx = UUID.randomUUID();
        UUID deadTx = UUID.randomUUID();
        push(owner, bookId, 1, UUID.randomUUID(), List.of(
                change("accounts", accountId, 0, accountFields("现金")),
                change("transactions", aliveTx, 0, transactionFields(accountId, 100, "存活")),
                change("transactions", deadTx, 0, transactionFields(accountId, 200, "将被删除"))));

        Map<String, Object> tombstone = new LinkedHashMap<>();
        tombstone.put("is_deleted", true);
        tombstone.put("deleted_at", Instant.now().toString());
        push(owner, bookId, 1, UUID.randomUUID(), List.of(change("transactions", deadTx, 1, tombstone)));

        Map<String, Object> accountTombstone = new LinkedHashMap<>();
        accountTombstone.put("is_deleted", true);
        accountTombstone.put("deleted_at", Instant.now().toString());
        push(owner, bookId, 1, UUID.randomUUID(), List.of(change("accounts", accountId, 1, accountTombstone)));

        List<Map<String, Object>> all = new java.util.ArrayList<>();
        String cursor = null;
        long watermark = -1;
        boolean hasMore = true;
        while (hasMore) {
            String path = "/api/v1/books/" + bookId + "/sync/snapshot?limit=2"
                    + (cursor == null ? "" : "&cursor=" + cursor);
            ResponseEntity<Map<String, Object>> resp = syncGet(path, owner.accessToken(), 1);
            assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.OK);
            watermark = ((Number) resp.getBody().get("snapshot_watermark")).longValue();
            @SuppressWarnings("unchecked")
            List<Map<String, Object>> rows = (List<Map<String, Object>>) resp.getBody().get("rows");
            all.addAll(rows);
            cursor = (String) resp.getBody().get("next_cursor");
            hasMore = Boolean.TRUE.equals(resp.getBody().get("has_more"));
        }

        assertThat(watermark).isEqualTo(currentSeq(bookId));
        // 账单只含存活行；父表墓碑必须一起下发
        assertThat(all).extracting(r -> r.get("table"))
                .contains("books", "accounts", "transactions");
        assertThat(all.stream().filter(r -> "transactions".equals(r.get("table"))).count()).isEqualTo(1);
        Map<String, Object> account = all.stream().filter(r -> "accounts".equals(r.get("table"))).findFirst().orElseThrow();
        @SuppressWarnings("unchecked")
        Map<String, Object> accountFields = (Map<String, Object>) account.get("fields");
        assertThat(accountFields).containsEntry("is_deleted", true);
        assertThat(all).allSatisfy(row -> assertThat(row).containsKey("created_by_display_name"));
    }

    @Test
    void tamperedSnapshotCursorIsRejected() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");

        ResponseEntity<Map<String, Object>> resp = syncGet(
                "/api/v1/books/" + bookId + "/sync/snapshot?cursor=eyJiIjoiLi4uIn0.badsignature",
                owner.accessToken(), 1);

        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(resp.getBody()).containsEntry("code", "INVALID_CURSOR");
    }

    @Test
    void stateDoesNotRequireEpochButRequiresMembership() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        Tokens stranger = register(uniqueUsername("str"), "陌生人");
        UUID bookId = registerBook(owner, "账本");

        ResponseEntity<Map<String, Object>> ok = syncGet(
                "/api/v1/books/" + bookId + "/sync/state", owner.accessToken(), null);
        assertThat(ok.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(ok.getBody()).containsEntry("epoch", 1).containsEntry("role", "OWNER");

        ResponseEntity<Map<String, Object>> denied = syncGet(
                "/api/v1/books/" + bookId + "/sync/state", stranger.accessToken(), null);
        assertThat(denied.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);
        assertThat(denied.getBody()).containsEntry("code", "NOT_A_MEMBER");
    }

    @Test
    void protocolTooOldReturns426() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");

        var headers = syncHeaders(owner.accessToken(), 1);
        headers.set("X-Sync-Protocol", "0");
        ResponseEntity<Map<String, Object>> resp = rest.exchange(
                "/api/v1/books/" + bookId + "/sync/pull?cursor=0", org.springframework.http.HttpMethod.GET,
                new org.springframework.http.HttpEntity<>(headers),
                new org.springframework.core.ParameterizedTypeReference<Map<String, Object>>() {
                });

        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.UPGRADE_REQUIRED);
        assertThat(resp.getBody()).containsEntry("code", "CLIENT_TOO_OLD");
    }

    @Test
    void snapshotCursorFromPreviousEpochIsRejected() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");
        for (int i = 0; i < 3; i++) {
            push(owner, bookId, 1, UUID.randomUUID(),
                    List.of(change("accounts", UUID.randomUUID(), 0, accountFields("账户" + i))));
        }

        ResponseEntity<Map<String, Object>> page1 = syncGet(
                "/api/v1/books/" + bookId + "/sync/snapshot?limit=2", owner.accessToken(), 1);
        String oldCursor = (String) page1.getBody().get("next_cursor");
        assertThat(oldCursor).isNotBlank();

        jdbc.update("UPDATE book_sync_state SET sync_epoch = 2 WHERE book_id = ?", bookId);
        ResponseEntity<Map<String, Object>> stale = syncGet(
                "/api/v1/books/" + bookId + "/sync/snapshot?limit=2&cursor=" + oldCursor,
                owner.accessToken(), 2);
        assertThat(stale.getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(stale.getBody()).containsEntry("code", "INVALID_CURSOR");
    }

    @Test
    void metricsCount409_426_403_RejectedAndForceFullResync() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        Tokens stranger = register(uniqueUsername("str"), "陌生人");
        UUID bookId = registerBook(owner, "账本");

        // 426
        var oldProto = syncHeaders(owner.accessToken(), 1);
        oldProto.set("X-Sync-Protocol", "0");
        rest.exchange("/api/v1/books/" + bookId + "/sync/pull?cursor=0",
                org.springframework.http.HttpMethod.GET, new org.springframework.http.HttpEntity<>(oldProto), Map.class);
        // 409
        syncGet("/api/v1/books/" + bookId + "/sync/pull?cursor=0", owner.accessToken(), 99);
        // 403
        syncGet("/api/v1/books/" + bookId + "/sync/state", stranger.accessToken(), null);
        // CURSOR_AHEAD -> force_full_resync
        syncGet("/api/v1/books/" + bookId + "/sync/pull?cursor=9999", owner.accessToken(), 1);
        // REJECTED
        push(owner, bookId, 1, UUID.randomUUID(),
                List.of(change("transactions", UUID.randomUUID(), 0, transactionFields(UUID.randomUUID(), 100, "x"))));

        Map<String, Long> counts = metrics.snapshot(bookId);
        assertThat(counts.get(SyncMetrics.CLIENT_TOO_OLD)).isGreaterThanOrEqualTo(1L);
        assertThat(counts.get(SyncMetrics.EPOCH_MISMATCH)).isGreaterThanOrEqualTo(1L);
        assertThat(counts.get(SyncMetrics.FORBIDDEN)).isGreaterThanOrEqualTo(1L);
        assertThat(counts.get(SyncMetrics.FORCE_FULL_RESYNC)).isGreaterThanOrEqualTo(1L);
        assertThat(counts.get(SyncMetrics.REJECTED)).isGreaterThanOrEqualTo(1L);
    }

    // ---------------------------------------------------------------- F26：CREDIT 信用字段的下发与快照往返

    @Test
    void pullDeliversCreditLimitAndRepaymentDay() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");
        UUID accountId = UUID.randomUUID();

        Map<String, Object> fields = accountFields("信用卡");
        fields.put("account_type", "CREDIT");
        fields.put("credit_limit", 500_000);
        fields.put("repayment_day", 15);
        push(owner, bookId, 1, UUID.randomUUID(), List.of(change("accounts", accountId, 0, fields)));

        ResponseEntity<Map<String, Object>> resp = syncGet(
                "/api/v1/books/" + bookId + "/sync/pull?cursor=0", owner.accessToken(), 1);
        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.OK);

        @SuppressWarnings("unchecked")
        List<Map<String, Object>> changes = (List<Map<String, Object>>) resp.getBody().get("changes");
        Map<String, Object> account = changes.stream()
                .filter(c -> "accounts".equals(c.get("table"))).findFirst().orElseThrow();
        @SuppressWarnings("unchecked")
        Map<String, Object> accountFields = (Map<String, Object>) account.get("fields");
        assertThat(accountFields).containsEntry("account_type", "CREDIT")
                .containsEntry("credit_limit", 500_000)
                .containsEntry("repayment_day", 15);
    }

    @Test
    void snapshotExportRestoreRoundTripPreservesCreditFields() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");
        UUID accountId = UUID.randomUUID();

        Map<String, Object> fields = accountFields("信用卡");
        fields.put("account_type", "CREDIT");
        fields.put("credit_limit", 500_000);
        fields.put("repayment_day", 15);
        push(owner, bookId, 1, UUID.randomUUID(), List.of(change("accounts", accountId, 0, fields)));

        // 导出：快照导出行必须携带信用字段
        assertThat(exportedAccountFields(owner, bookId, 1))
                .containsEntry("credit_limit", 500_000)
                .containsEntry("repayment_day", 15);

        // 云端快照固化当前值
        ResponseEntity<Map<String, Object>> snap = sync(HttpMethod.POST,
                "/api/v1/books/" + bookId + "/sync/snapshots", null, owner.accessToken(), 1);
        assertThat(snap.getStatusCode()).isEqualTo(HttpStatus.CREATED);
        String snapshotId = (String) snap.getBody().get("snapshot_id");

        // 快照之后改动两个信用字段
        push(owner, bookId, 1, UUID.randomUUID(), List.of(
                change("accounts", accountId, 1, Map.of("credit_limit", 800_000, "repayment_day", 20))));

        // 还原到快照
        ResponseEntity<Map<String, Object>> restored = sync(HttpMethod.POST,
                "/api/v1/books/" + bookId + "/sync/restore",
                Map.of("restore_request_id", UUID.randomUUID().toString(),
                        "snapshot_id", snapshotId, "expected_epoch", 1),
                owner.accessToken(), null);
        assertThat(restored.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(restored.getBody()).containsEntry("new_epoch", 2);

        // 数据库与二次导出都无损回到快照时的值
        Map<String, Object> row = jdbc.queryForMap(
                "SELECT credit_limit, repayment_day FROM accounts WHERE book_id = ? AND id = ?",
                bookId, accountId);
        assertThat(((Number) row.get("credit_limit")).longValue()).isEqualTo(500_000L);
        assertThat(((Number) row.get("repayment_day")).intValue()).isEqualTo(15);
        assertThat(exportedAccountFields(owner, bookId, 2))
                .containsEntry("credit_limit", 500_000)
                .containsEntry("repayment_day", 15);
    }

    /** 分页拉取 GET /sync/snapshot 导出，返回第一条 accounts 行的 fields。 */
    private Map<String, Object> exportedAccountFields(Tokens owner, UUID bookId, int epoch) {
        List<Map<String, Object>> all = new java.util.ArrayList<>();
        String cursor = null;
        boolean hasMore = true;
        while (hasMore) {
            String path = "/api/v1/books/" + bookId + "/sync/snapshot?limit=10"
                    + (cursor == null ? "" : "&cursor=" + cursor);
            ResponseEntity<Map<String, Object>> resp = syncGet(path, owner.accessToken(), epoch);
            assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.OK);
            @SuppressWarnings("unchecked")
            List<Map<String, Object>> rows = (List<Map<String, Object>>) resp.getBody().get("rows");
            all.addAll(rows);
            cursor = (String) resp.getBody().get("next_cursor");
            hasMore = Boolean.TRUE.equals(resp.getBody().get("has_more"));
        }
        Map<String, Object> account = all.stream()
                .filter(r -> "accounts".equals(r.get("table"))).findFirst().orElseThrow();
        @SuppressWarnings("unchecked")
        Map<String, Object> accountFields = (Map<String, Object>) account.get("fields");
        return accountFields;
    }
}
