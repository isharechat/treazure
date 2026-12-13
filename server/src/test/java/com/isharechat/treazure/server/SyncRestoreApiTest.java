package com.isharechat.treazure.server;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

class SyncRestoreApiTest extends SyncApiTestBase {

    private record Fixture(Tokens owner, Tokens editor, UUID bookId, UUID accountId, UUID keptTx,
                           UUID laterTx, UUID snapshotId) {
    }

    private Fixture prepare() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        Tokens editor = register(uniqueUsername("edt"), "可编辑");
        UUID bookId = registerBook(owner, "账本");
        acceptInvite(editor, createInvite(owner, bookId));

        UUID accountId = UUID.randomUUID();
        UUID keptTx = UUID.randomUUID();
        push(owner, bookId, 1, UUID.randomUUID(), List.of(
                change("accounts", accountId, 0, accountFields("现金")),
                change("transactions", keptTx, 0, transactionFields(accountId, 2350, "快照前"))));

        ResponseEntity<Map<String, Object>> snapshot = sync(HttpMethod.POST,
                "/api/v1/books/" + bookId + "/sync/snapshots", null, owner.accessToken(), 1);
        assertThat(snapshot.getStatusCode()).isEqualTo(HttpStatus.CREATED);
        UUID snapshotId = UUID.fromString((String) snapshot.getBody().get("snapshot_id"));

        // 快照之后：新增一笔 + 制造一个 OPEN 冲突 + 留下一条幂等缓存
        UUID laterTx = UUID.randomUUID();
        push(editor, bookId, 1, UUID.randomUUID(),
                List.of(change("transactions", laterTx, 0, transactionFields(accountId, 999, "快照后"))));
        push(owner, bookId, 1, UUID.randomUUID(),
                List.of(change("transactions", keptTx, 1, Map.of("amount", 2400))));
        push(editor, bookId, 1, UUID.randomUUID(),
                List.of(change("transactions", keptTx, 1, Map.of("amount", 2500))));

        return new Fixture(owner, editor, bookId, accountId, keptTx, laterTx, snapshotId);
    }

    @Test
    void restoreReplacesDataBumpsEpochAndInvalidatesConflicts() {
        Fixture f = prepare();

        Map<String, Object> body = Map.of(
                "restore_request_id", UUID.randomUUID().toString(),
                "snapshot_id", f.snapshotId().toString(),
                "expected_epoch", 1);

        ResponseEntity<Map<String, Object>> resp = sync(HttpMethod.POST,
                "/api/v1/books/" + f.bookId() + "/sync/restore", body, f.owner().accessToken(), null);

        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(resp.getBody()).containsEntry("new_epoch", 2);
        assertThat(resp.getBody().get("guard_snapshot_id")).isNotNull();

        // 快照之后写入的行消失，快照内的行回到快照时的版本
        assertThat(jdbc.queryForObject("SELECT count(*) FROM transactions WHERE book_id = ? AND id = ?",
                Integer.class, f.bookId(), f.laterTx())).isZero();
        assertThat(jdbc.queryForObject("SELECT amount FROM transactions WHERE book_id = ? AND id = ?",
                Long.class, f.bookId(), f.keptTx())).isEqualTo(2350L);

        // 幂等缓存清空、OPEN 冲突失效、成员不动
        assertThat(jdbc.queryForObject("SELECT count(*) FROM sync_push_batches WHERE book_id = ?",
                Integer.class, f.bookId())).isZero();
        assertThat(jdbc.queryForObject(
                "SELECT count(*) FROM sync_conflicts WHERE book_id = ? AND status = 'INVALIDATED'",
                Integer.class, f.bookId())).isEqualTo(1);
        assertThat(jdbc.queryForObject("SELECT status FROM book_members WHERE book_id = ? AND user_id = ?",
                String.class, f.bookId(), f.editor().userId())).isEqualTo("ACTIVE");
        assertThat(jdbc.queryForObject("SELECT min_valid_seq FROM book_sync_state WHERE book_id = ?",
                Long.class, f.bookId())).isEqualTo(currentSeq(f.bookId()));
        assertThat(jdbc.queryForObject(
                "SELECT count(*) FROM book_events WHERE book_id = ? AND type = 'EPOCH_CHANGED'",
                Integer.class, f.bookId())).isEqualTo(1);

        // 旧纪元设备立刻 409
        ResponseEntity<Map<String, Object>> stale = push(f.editor(), f.bookId(), 1, UUID.randomUUID(),
                List.of(change("transactions", UUID.randomUUID(), 0,
                        transactionFields(f.accountId(), 1, "旧纪元"))));
        assertThat(stale.getStatusCode()).isEqualTo(HttpStatus.CONFLICT);
        assertThat(stale.getBody()).containsEntry("code", "EPOCH_MISMATCH");
    }

    @Test
    void restoreIsIdempotentByRequestId() {
        Fixture f = prepare();
        UUID requestId = UUID.randomUUID();
        Map<String, Object> body = Map.of(
                "restore_request_id", requestId.toString(),
                "snapshot_id", f.snapshotId().toString(),
                "expected_epoch", 1);

        ResponseEntity<Map<String, Object>> first = sync(HttpMethod.POST,
                "/api/v1/books/" + f.bookId() + "/sync/restore", body, f.owner().accessToken(), null);
        ResponseEntity<Map<String, Object>> replay = sync(HttpMethod.POST,
                "/api/v1/books/" + f.bookId() + "/sync/restore", body, f.owner().accessToken(), null);

        assertThat(first.getBody()).containsEntry("new_epoch", 2);
        assertThat(replay.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(replay.getBody()).containsEntry("new_epoch", 2)
                .containsEntry("idempotent_replay", true);
        assertThat(replay.getBody().get("restored_seq")).isEqualTo(first.getBody().get("restored_seq"));
        // 纪元只推进一次
        assertThat(epochOf(f.bookId())).isEqualTo(2);
    }

    @Test
    void editorCannotRestore() {
        Fixture f = prepare();
        Map<String, Object> body = Map.of(
                "restore_request_id", UUID.randomUUID().toString(),
                "snapshot_id", f.snapshotId().toString(),
                "expected_epoch", 1);

        ResponseEntity<Map<String, Object>> resp = sync(HttpMethod.POST,
                "/api/v1/books/" + f.bookId() + "/sync/restore", body, f.editor().accessToken(), null);

        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);
        assertThat(resp.getBody()).containsEntry("code", "FORBIDDEN_ROLE");
        assertThat(epochOf(f.bookId())).isEqualTo(1);
    }

    @Test
    void restoreWithWrongExpectedEpochIsRejected() {
        Fixture f = prepare();
        Map<String, Object> body = Map.of(
                "restore_request_id", UUID.randomUUID().toString(),
                "snapshot_id", f.snapshotId().toString(),
                "expected_epoch", 7);

        ResponseEntity<Map<String, Object>> resp = sync(HttpMethod.POST,
                "/api/v1/books/" + f.bookId() + "/sync/restore", body, f.owner().accessToken(), null);

        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.CONFLICT);
        assertThat(resp.getBody()).containsEntry("code", "EPOCH_MISMATCH");
    }

    @Test
    void impactPreviewCountsWhatWillDisappear() {
        Fixture f = prepare();

        ResponseEntity<Map<String, Object>> resp = syncGet(
                "/api/v1/books/" + f.bookId() + "/sync/restore/impact?snapshot_id=" + f.snapshotId(),
                f.editor().accessToken(), 1);

        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.OK);
        @SuppressWarnings("unchecked")
        Map<String, Object> disappear = (Map<String, Object>) resp.getBody().get("will_disappear");
        assertThat(((Number) disappear.get("count")).intValue()).isGreaterThanOrEqualTo(1);
        @SuppressWarnings("unchecked")
        List<Map<String, Object>> byMember = (List<Map<String, Object>>) disappear.get("by_member");
        assertThat(byMember).isNotEmpty();
        assertThat(resp.getBody()).containsKey("will_revert").containsKey("will_resurrect");
    }

    @Test
    void restorePreservesTransactionMetadataAndAllowsRestoringGuardSnapshot() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");
        UUID accountId = UUID.randomUUID();
        UUID txId = UUID.randomUUID();
        Map<String, Object> fields = transactionFields(accountId, 1800, "带元数据");
        fields.put("metadata", Map.of("receipt_id", "rcpt-001", "tags", Map.of("meal", "lunch")));
        push(owner, bookId, 1, UUID.randomUUID(), List.of(
                change("accounts", accountId, 0, accountFields("现金")),
                change("transactions", txId, 0, fields)));

        ResponseEntity<Map<String, Object>> snap = sync(HttpMethod.POST,
                "/api/v1/books/" + bookId + "/sync/snapshots", null, owner.accessToken(), 1);
        UUID snapId = UUID.fromString((String) snap.getBody().get("snapshot_id"));

        UUID laterTx = UUID.randomUUID();
        push(owner, bookId, 1, UUID.randomUUID(),
                List.of(change("transactions", laterTx, 0, transactionFields(accountId, 900, "之后"))));

        ResponseEntity<Map<String, Object>> restored = sync(HttpMethod.POST,
                "/api/v1/books/" + bookId + "/sync/restore",
                Map.of("restore_request_id", UUID.randomUUID().toString(),
                        "snapshot_id", snapId.toString(), "expected_epoch", 1),
                owner.accessToken(), null);
        assertThat(restored.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(restored.getBody()).containsEntry("new_epoch", 2);
        String guardId = (String) restored.getBody().get("guard_snapshot_id");
        assertThat(jdbc.queryForObject("SELECT metadata::text FROM transactions WHERE book_id = ? AND id = ?",
                String.class, bookId, txId)).contains("rcpt-001");

        // 用自动生成的 PRE_RESTORE_GUARD 快照撤销还原，epoch 推进到 3 且 laterTx 恢复
        ResponseEntity<Map<String, Object>> undone = sync(HttpMethod.POST,
                "/api/v1/books/" + bookId + "/sync/restore",
                Map.of("restore_request_id", UUID.randomUUID().toString(),
                        "snapshot_id", guardId, "expected_epoch", 2),
                owner.accessToken(), null);
        assertThat(undone.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(undone.getBody()).containsEntry("new_epoch", 3);
        assertThat(jdbc.queryForObject("SELECT count(*) FROM transactions WHERE book_id = ? AND id = ?",
                Integer.class, bookId, laterTx)).isEqualTo(1);
    }

    @Test
    void restoreByStrangerOrEditorRejectsBeforeSnapshotLookup() {
        Fixture f = prepare();
        Tokens stranger = register(uniqueUsername("str"), "陌生人");

        Map<String, Object> randomSnapBody = Map.of(
                "restore_request_id", UUID.randomUUID().toString(),
                "snapshot_id", UUID.randomUUID().toString(),
                "expected_epoch", 1);

        ResponseEntity<Map<String, Object>> strangerResp = sync(HttpMethod.POST,
                "/api/v1/books/" + f.bookId() + "/sync/restore", randomSnapBody, stranger.accessToken(), null);
        assertThat(strangerResp.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);
        assertThat(strangerResp.getBody()).containsEntry("code", "NOT_A_MEMBER");

        ResponseEntity<Map<String, Object>> editorResp = sync(HttpMethod.POST,
                "/api/v1/books/" + f.bookId() + "/sync/restore", randomSnapBody, f.editor().accessToken(), null);
        assertThat(editorResp.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);
        assertThat(editorResp.getBody()).containsEntry("code", "FORBIDDEN_ROLE");
    }

    @Test
    void impactExcludesTransactionsCreatedAndDeletedAfterSnapshot() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");
        UUID accountId = UUID.randomUUID();
        push(owner, bookId, 1, UUID.randomUUID(), List.of(change("accounts", accountId, 0, accountFields("现金"))));

        ResponseEntity<Map<String, Object>> snap = sync(HttpMethod.POST,
                "/api/v1/books/" + bookId + "/sync/snapshots", null, owner.accessToken(), 1);
        String snapId = (String) snap.getBody().get("snapshot_id");

        UUID deletedLaterTx = UUID.randomUUID();
        push(owner, bookId, 1, UUID.randomUUID(),
                List.of(change("transactions", deletedLaterTx, 0, transactionFields(accountId, 500, "后删"))));
        Map<String, Object> tombstone = new LinkedHashMap<>();
        tombstone.put("is_deleted", true);
        tombstone.put("deleted_at", Instant.now().toString());
        push(owner, bookId, 1, UUID.randomUUID(), List.of(change("transactions", deletedLaterTx, 1, tombstone)));

        ResponseEntity<Map<String, Object>> impact = syncGet(
                "/api/v1/books/" + bookId + "/sync/restore/impact?snapshot_id=" + snapId,
                owner.accessToken(), 1);
        @SuppressWarnings("unchecked")
        Map<String, Object> disappear = (Map<String, Object>) impact.getBody().get("will_disappear");
        assertThat(((Number) disappear.get("count")).intValue()).isZero();
    }
}
