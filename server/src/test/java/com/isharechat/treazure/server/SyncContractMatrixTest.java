package com.isharechat.treazure.server;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpEntity;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

/**
 * 同步契约专项矩阵（SHARE-17）：
 * 1. 纪元优先于幂等
 * 2. 字段存在性语义（省略键不被抹成 NULL）
 * 3. Push 校验先于冲突判断
 * 4. 游标超前（CURSOR_AHEAD）/ 过期（CURSOR_EXPIRED）
 * 5. 还原幂等（同 restore_request_id 重放不重复 bump epoch）
 * 6. 409 / 403 通道隔离（被移除成员不触发冲突工单）
 */
class SyncContractMatrixTest extends SyncApiTestBase {

    @Test
    void epochCheckedBeforeIdempotencyCache() {
        Tokens owner = register(uniqueUsername("contract_epoch"), "Owner");
        UUID bookId = registerBook(owner, "契约测试账本");

        UUID accId = UUID.randomUUID();
        UUID batchId = UUID.randomUUID();
        ResponseEntity<Map<String, Object>> p1 = push(
                owner, bookId, 1, batchId, List.of(change("accounts", accId, 0, accountFields("现金"))));
        assertThat(p1.getStatusCode()).isEqualTo(HttpStatus.OK);

        // 创建快照并还原，epoch 1 -> 2
        ResponseEntity<Map<String, Object>> snap = sync(
                HttpMethod.POST, "/api/v1/books/" + bookId + "/sync/snapshots", null, owner.accessToken(), 1);
        assertThat(snap.getStatusCode()).isEqualTo(HttpStatus.CREATED);
        String snapshotId = String.valueOf(snap.getBody().get("snapshot_id"));

        Map<String, Object> restoreBody = Map.of(
                "restore_request_id", UUID.randomUUID().toString(),
                "snapshot_id", snapshotId,
                "expected_epoch", 1);
        ResponseEntity<Map<String, Object>> restored = sync(
                HttpMethod.POST, "/api/v1/books/" + bookId + "/sync/restore", restoreBody, owner.accessToken(), null);
        assertThat(restored.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(((Number) restored.getBody().get("new_epoch")).intValue()).isEqualTo(2);

        // 旧纪元设备重放同 batch_id：必须先返回 409 EPOCH_MISMATCH，绝不返回缓存的 200 ACCEPTED
        ResponseEntity<Map<String, Object>> replay = push(
                owner, bookId, 1, batchId, List.of(change("accounts", accId, 0, accountFields("现金"))));
        assertThat(replay.getStatusCode()).isEqualTo(HttpStatus.CONFLICT);
        assertThat(replay.getBody().get("code")).isEqualTo("EPOCH_MISMATCH");
    }

    @Test
    void fieldPresenceSemanticsPreservesOmittedColumns() {
        Tokens owner = register(uniqueUsername("contract_presence"), "Owner");
        UUID bookId = registerBook(owner, "契约测试账本");

        UUID accId = UUID.randomUUID();
        UUID txId = UUID.randomUUID();
        Map<String, Object> txFields = new LinkedHashMap<>();
        txFields.put("account_id", accId.toString());
        txFields.put("tx_type", 1);
        txFields.put("amount", 1200);
        txFields.put("occurred_at", Instant.now().toString());
        txFields.put("tz_offset_min", 480);
        txFields.put("note", "原始备注不可被抹掉");
        txFields.put("metadata", Map.of("tag", "lunch"));
        txFields.put("created_at", Instant.now().toString());
        txFields.put("updated_at", Instant.now().toString());

        ResponseEntity<Map<String, Object>> p1 = push(owner, bookId, 1, UUID.randomUUID(), List.of(
                change("accounts", accId, 0, accountFields("现金")),
                change("transactions", txId, 0, txFields)));
        assertThat(p1.getStatusCode()).isEqualTo(HttpStatus.OK);

        // 第二次 Push 仅携带 amount 与 updated_at（省略 note / tz_offset_min / metadata）
        Map<String, Object> partial = Map.of(
                "amount", 2500,
                "updated_at", Instant.now().toString());
        ResponseEntity<Map<String, Object>> p2 = push(
                owner, bookId, 1, UUID.randomUUID(), List.of(change("transactions", txId, 1, partial)));
        assertThat(p2.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(results(p2).get(0).get("status")).isEqualTo("ACCEPTED");

        Map<String, Object> row = jdbc.queryForMap(
                "SELECT amount, note, tz_offset_min, metadata::text AS meta FROM transactions WHERE book_id = ? AND id = ?",
                bookId, txId);
        assertThat(((Number) row.get("amount")).longValue()).isEqualTo(2500L);
        assertThat(row.get("note")).isEqualTo("原始备注不可被抹掉");
        assertThat(((Number) row.get("tz_offset_min")).intValue()).isEqualTo(480);
        assertThat(String.valueOf(row.get("meta"))).contains("lunch");
    }

    @Test
    void pushValidationRunsBeforeConflictCheck() {
        Tokens owner = register(uniqueUsername("contract_val_owner"), "Owner");
        UUID bookId = registerBook(owner, "契约测试账本");

        UUID accId = UUID.randomUUID();
        UUID txId = UUID.randomUUID();
        Map<String, Object> txFields = new LinkedHashMap<>();
        txFields.put("account_id", accId.toString());
        txFields.put("tx_type", 1);
        txFields.put("amount", 1000);
        txFields.put("occurred_at", Instant.now().toString());
        txFields.put("created_at", Instant.now().toString());
        txFields.put("updated_at", Instant.now().toString());

        push(owner, bookId, 1, UUID.randomUUID(), List.of(
                change("accounts", accId, 0, accountFields("现金")),
                change("transactions", txId, 0, txFields)));
        // 服务端推进到 version=2
        push(owner, bookId, 1, UUID.randomUUID(), List.of(
                change("transactions", txId, 1, Map.of("amount", 1500, "updated_at", Instant.now().toString()))));

        // 携带过期 base_version=1 且非法金额（double 12.5）：必须先返回 REJECTED / VALIDATION_FAILED，绝不误开冲突工单
        ResponseEntity<Map<String, Object>> bad = push(owner, bookId, 1, UUID.randomUUID(), List.of(
                change("transactions", txId, 1, Map.of("amount", 12.5, "updated_at", Instant.now().toString()))));
        assertThat(bad.getStatusCode()).isEqualTo(HttpStatus.OK);
        Map<String, Object> res = results(bad).get(0);
        assertThat(res.get("status")).isEqualTo("REJECTED");
        assertThat(res.get("reason")).isEqualTo("VALIDATION_FAILED");

        Integer conflictCount = jdbc.queryForObject(
                "SELECT count(*) FROM sync_conflicts WHERE book_id = ? AND row_id = ?",
                Integer.class, bookId, txId);
        assertThat(conflictCount).isZero();
    }

    @Test
    void pullDetectsCursorAheadAndCursorExpired() {
        Tokens owner = register(uniqueUsername("contract_cursor"), "Owner");
        UUID bookId = registerBook(owner, "契约测试账本");

        UUID accId = UUID.randomUUID();
        push(owner, bookId, 1, UUID.randomUUID(), List.of(change("accounts", accId, 0, accountFields("现金"))));

        // cursor > current_seq → CURSOR_AHEAD
        ResponseEntity<Map<String, Object>> ahead = syncGet(
                "/api/v1/books/" + bookId + "/sync/pull?cursor=9999&limit=100",
                owner.accessToken(), 1);
        assertThat(ahead.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(ahead.getBody().get("force_full_resync")).isEqualTo(true);
        assertThat(ahead.getBody().get("resync_reason")).isEqualTo("CURSOR_AHEAD");

        // 模拟墓碑清理推进 min_valid_seq = 50；旧设备带 cursor = 1 → CURSOR_EXPIRED
        jdbc.update("UPDATE book_sync_state SET current_seq = 100, min_valid_seq = 50 WHERE book_id = ?", bookId);
        ResponseEntity<Map<String, Object>> expired = syncGet(
                "/api/v1/books/" + bookId + "/sync/pull?cursor=1&limit=100",
                owner.accessToken(), 1);
        assertThat(expired.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(expired.getBody().get("force_full_resync")).isEqualTo(true);
        assertThat(expired.getBody().get("resync_reason")).isEqualTo("CURSOR_EXPIRED");
    }

    @Test
    void restoreIsIdempotentAndRemovedMemberGets403WithoutConflictTicket() {
        Tokens owner = register(uniqueUsername("contract_iso_owner"), "Owner");
        Tokens editor = register(uniqueUsername("contract_iso_editor"), "Editor");
        UUID bookId = registerBook(owner, "契约测试账本");

        // 邀请并加入 Editor
        ResponseEntity<Map<String, Object>> inv = sync(
                HttpMethod.POST, "/api/v1/books/" + bookId + "/invites", null, owner.accessToken(), null);
        String code = String.valueOf(inv.getBody().get("code"));
        sync(HttpMethod.POST, "/api/v1/books/invites/accept", Map.of("code", code), editor.accessToken(), null);

        UUID accId = UUID.randomUUID();
        push(owner, bookId, 1, UUID.randomUUID(), List.of(change("accounts", accId, 0, accountFields("现金"))));

        // 还原幂等校验
        ResponseEntity<Map<String, Object>> snap = sync(
                HttpMethod.POST, "/api/v1/books/" + bookId + "/sync/snapshots", null, owner.accessToken(), 1);
        String snapshotId = String.valueOf(snap.getBody().get("snapshot_id"));
        UUID restoreReqId = UUID.randomUUID();
        Map<String, Object> restoreBody = Map.of(
                "restore_request_id", restoreReqId.toString(),
                "snapshot_id", snapshotId,
                "expected_epoch", 1);
        ResponseEntity<Map<String, Object>> r1 = sync(
                HttpMethod.POST, "/api/v1/books/" + bookId + "/sync/restore", restoreBody, owner.accessToken(), null);
        ResponseEntity<Map<String, Object>> r2 = sync(
                HttpMethod.POST, "/api/v1/books/" + bookId + "/sync/restore", restoreBody, owner.accessToken(), null);
        assertThat(r1.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(r2.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(r2.getBody().get("new_epoch")).isEqualTo(r1.getBody().get("new_epoch"));
        assertThat(r2.getBody().get("guard_snapshot_id")).isEqualTo(r1.getBody().get("guard_snapshot_id"));

        // 移除 Editor 后其带过期 base_version 推送：必须返回 403 MEMBER_REMOVED，且不开任何冲突工单
        rest.exchange("/api/v1/books/" + bookId + "/members/" + editor.userId(),
                HttpMethod.DELETE, new HttpEntity<>(headers(owner.accessToken())), Void.class);

        UUID txId = UUID.randomUUID();
        ResponseEntity<Map<String, Object>> removedPush = push(editor, bookId, 2, UUID.randomUUID(), List.of(
                change("transactions", txId, 0, Map.of(
                        "account_id", accId.toString(),
                        "tx_type", 1,
                        "amount", 500,
                        "occurred_at", Instant.now().toString(),
                        "created_at", Instant.now().toString(),
                        "updated_at", Instant.now().toString()))));
        assertThat(removedPush.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);
        assertThat(removedPush.getBody().get("code")).isEqualTo("MEMBER_REMOVED");

        Integer conflictCount = jdbc.queryForObject(
                "SELECT count(*) FROM sync_conflicts WHERE book_id = ?", Integer.class, bookId);
        assertThat(conflictCount).isZero();
    }
}
