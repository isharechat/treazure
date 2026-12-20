package com.isharechat.treazure.server;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

class SyncPushApiTest extends SyncApiTestBase {

    @Test
    void pushCreatesRowsAndAssignsMonotonicSeq() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");
        UUID accountId = UUID.randomUUID();
        UUID txId = UUID.randomUUID();

        ResponseEntity<Map<String, Object>> resp = push(owner, bookId, 1, UUID.randomUUID(), List.of(
                change("accounts", accountId, 0, accountFields("现金")),
                change("transactions", txId, 0, transactionFields(accountId, 2350, "午饭"))));

        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.OK);
        List<Map<String, Object>> results = results(resp);
        assertThat(results).hasSize(2);
        assertThat(results.get(0)).containsEntry("status", "ACCEPTED").containsEntry("version", 1);
        assertThat(results.get(1)).containsEntry("status", "ACCEPTED").containsEntry("version", 1);
        long accountSeq = ((Number) results.get(0).get("sync_seq")).longValue();
        long txSeq = ((Number) results.get(1).get("sync_seq")).longValue();
        assertThat(txSeq).isGreaterThan(accountSeq);
        assertThat(currentSeq(bookId)).isEqualTo(txSeq);
        // 归属只能由服务端从 token 写入
        assertThat(jdbc.queryForObject("SELECT created_by FROM transactions WHERE book_id = ? AND id = ?",
                UUID.class, bookId, txId)).isEqualTo(owner.userId());
    }

    @Test
    void fieldPresenceSemanticsKeepsUntouchedColumns() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");
        UUID accountId = UUID.randomUUID();
        UUID txId = UUID.randomUUID();
        push(owner, bookId, 1, UUID.randomUUID(), List.of(
                change("accounts", accountId, 0, accountFields("现金")),
                change("transactions", txId, 0, transactionFields(accountId, 2350, "午饭"))));

        // 只带 amount：note 必须保持原值
        ResponseEntity<Map<String, Object>> partial = push(owner, bookId, 1, UUID.randomUUID(), List.of(
                change("transactions", txId, 1, Map.of("amount", 3000))));
        assertThat(results(partial).get(0)).containsEntry("status", "ACCEPTED").containsEntry("version", 2);
        assertThat(jdbc.queryForObject("SELECT note FROM transactions WHERE book_id = ? AND id = ?",
                String.class, bookId, txId)).isEqualTo("午饭");
        assertThat(jdbc.queryForObject("SELECT amount FROM transactions WHERE book_id = ? AND id = ?",
                Long.class, bookId, txId)).isEqualTo(3000L);

        // 显式 null 才置空
        Map<String, Object> explicitNull = new LinkedHashMap<>();
        explicitNull.put("note", null);
        ResponseEntity<Map<String, Object>> cleared = push(owner, bookId, 1, UUID.randomUUID(), List.of(
                change("transactions", txId, 2, explicitNull)));
        assertThat(results(cleared).get(0)).containsEntry("status", "ACCEPTED");
        assertThat(jdbc.queryForObject("SELECT note FROM transactions WHERE book_id = ? AND id = ?",
                String.class, bookId, txId)).isNull();
    }

    @Test
    void epochIsCheckedBeforeIdempotencyCache() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");
        UUID accountId = UUID.randomUUID();
        UUID batchId = UUID.randomUUID();
        List<Map<String, Object>> changes = List.of(change("accounts", accountId, 0, accountFields("现金")));

        assertThat(push(owner, bookId, 1, batchId, changes).getStatusCode()).isEqualTo(HttpStatus.OK);

        // 纪元被推进后，同一 batch_id 必须先撞 409，而不是命中幂等缓存返回伪成功
        jdbc.update("UPDATE book_sync_state SET sync_epoch = 2 WHERE book_id = ?", bookId);
        ResponseEntity<Map<String, Object>> stale = push(owner, bookId, 1, batchId, changes);
        assertThat(stale.getStatusCode()).isEqualTo(HttpStatus.CONFLICT);
        assertThat(stale.getBody()).containsEntry("code", "EPOCH_MISMATCH").containsEntry("server_epoch", 2);
    }

    @Test
    void idempotentReplayReturnsCachedResponseWithoutDoubleWrite() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");
        UUID accountId = UUID.randomUUID();
        UUID batchId = UUID.randomUUID();
        List<Map<String, Object>> changes = List.of(change("accounts", accountId, 0, accountFields("现金")));

        ResponseEntity<Map<String, Object>> first = push(owner, bookId, 1, batchId, changes);
        ResponseEntity<Map<String, Object>> replay = push(owner, bookId, 1, batchId, changes);

        assertThat(replay.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(replay.getBody().get("current_seq")).isEqualTo(first.getBody().get("current_seq"));
        assertThat(jdbc.queryForObject("SELECT count(*) FROM accounts WHERE book_id = ?", Integer.class, bookId))
                .isEqualTo(1);
    }

    @Test
    void sameBatchIdWithDifferentContentIsPoison() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");
        UUID accountId = UUID.randomUUID();
        UUID batchId = UUID.randomUUID();

        push(owner, bookId, 1, batchId, List.of(change("accounts", accountId, 0, accountFields("现金"))));
        ResponseEntity<Map<String, Object>> reused = push(owner, bookId, 1, batchId,
                List.of(change("accounts", accountId, 0, accountFields("银行卡"))));

        assertThat(reused.getStatusCode()).isEqualTo(HttpStatus.UNPROCESSABLE_ENTITY);
        assertThat(reused.getBody()).containsEntry("code", "BATCH_ID_REUSED");
    }

    @Test
    void editorCannotWriteSkeletonButOtherRowsStillApply() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        Tokens editor = register(uniqueUsername("edt"), "可编辑");
        UUID bookId = registerBook(owner, "账本");
        acceptInvite(editor, createInvite(owner, bookId));
        UUID accountId = UUID.randomUUID();
        push(owner, bookId, 1, UUID.randomUUID(),
                List.of(change("accounts", accountId, 0, accountFields("现金"))));

        UUID txId = UUID.randomUUID();
        ResponseEntity<Map<String, Object>> resp = push(editor, bookId, 1, UUID.randomUUID(), List.of(
                change("accounts", UUID.randomUUID(), 0, accountFields("越权账户")),
                change("transactions", txId, 0, transactionFields(accountId, 100, "咖啡"))));

        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.OK);
        List<Map<String, Object>> results = results(resp);
        assertThat(results.get(0)).containsEntry("status", "REJECTED")
                .containsEntry("reason", "FORBIDDEN_ENTITY");
        assertThat(results.get(1)).containsEntry("status", "ACCEPTED");
        assertThat(jdbc.queryForObject("SELECT count(*) FROM accounts WHERE book_id = ?", Integer.class, bookId))
                .isEqualTo(1);
    }

    @Test
    void crossBookReferenceIsRejected() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");
        UUID otherBook = registerBook(owner, "另一本");

        Map<String, Object> fields = accountFields("现金");
        fields.put("book_id", otherBook.toString());
        ResponseEntity<Map<String, Object>> resp = push(owner, bookId, 1, UUID.randomUUID(),
                List.of(change("accounts", UUID.randomUUID(), 0, fields)));

        assertThat(results(resp).get(0)).containsEntry("status", "REJECTED")
                .containsEntry("reason", "CROSS_BOOK_REFERENCE");
    }

    @Test
    void missingParentKeepsOtherRowsAndIsRejectedPerRow() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");
        UUID accountId = UUID.randomUUID();

        ResponseEntity<Map<String, Object>> resp = push(owner, bookId, 1, UUID.randomUUID(), List.of(
                change("transactions", UUID.randomUUID(), 0, transactionFields(UUID.randomUUID(), 100, "孤儿")),
                change("accounts", accountId, 0, accountFields("现金"))));

        List<Map<String, Object>> results = results(resp);
        assertThat(results.get(0)).containsEntry("status", "REJECTED").containsEntry("reason", "MISSING_PARENT");
        assertThat(results.get(1)).containsEntry("status", "ACCEPTED");
    }

    @Test
    void poisonPillRowDoesNotBlockTheBatch() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");
        UUID accountId = UUID.randomUUID();

        Map<String, Object> bad = accountFields("现金");
        bad.put("name", "x".repeat(65));   // 超过 VARCHAR(64)
        ResponseEntity<Map<String, Object>> resp = push(owner, bookId, 1, UUID.randomUUID(), List.of(
                change("accounts", UUID.randomUUID(), 0, bad),
                change("accounts", accountId, 0, accountFields("现金"))));

        List<Map<String, Object>> results = results(resp);
        assertThat(results.get(0)).containsEntry("status", "REJECTED")
                .containsEntry("reason", "VALIDATION_FAILED");
        assertThat(results.get(1)).containsEntry("status", "ACCEPTED");
    }

    @Test
    void floatAmountIsRejected() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");
        UUID accountId = UUID.randomUUID();
        push(owner, bookId, 1, UUID.randomUUID(),
                List.of(change("accounts", accountId, 0, accountFields("现金"))));

        Map<String, Object> fields = transactionFields(accountId, 100, "浮点");
        fields.put("amount", 12.5);
        ResponseEntity<Map<String, Object>> resp = push(owner, bookId, 1, UUID.randomUUID(),
                List.of(change("transactions", UUID.randomUUID(), 0, fields)));

        assertThat(results(resp).get(0)).containsEntry("status", "REJECTED")
                .containsEntry("reason", "VALIDATION_FAILED");
    }

    @Test
    void versionMismatchOpensConflictWithBothVersionsAndActor() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        Tokens editor = register(uniqueUsername("edt"), "可编辑");
        UUID bookId = registerBook(owner, "账本");
        acceptInvite(editor, createInvite(owner, bookId));

        UUID accountId = UUID.randomUUID();
        UUID txId = UUID.randomUUID();
        push(owner, bookId, 1, UUID.randomUUID(), List.of(
                change("accounts", accountId, 0, accountFields("现金")),
                change("transactions", txId, 0, transactionFields(accountId, 2350, "午饭"))));

        // 所有者先改，版本变成 2
        push(owner, bookId, 1, UUID.randomUUID(),
                List.of(change("transactions", txId, 1, Map.of("amount", 2400))));

        // 可编辑成员仍拿 base_version = 1 推送 → 冲突
        ResponseEntity<Map<String, Object>> resp = push(editor, bookId, 1, UUID.randomUUID(),
                List.of(change("transactions", txId, 1, Map.of("amount", 2500))));

        Map<String, Object> result = results(resp).get(0);
        assertThat(result).containsEntry("status", "CONFLICT")
                .containsEntry("reason", "VERSION_MISMATCH")
                .containsEntry("base_version", 1)
                .containsEntry("server_version", 2);
        assertThat(result.get("conflict_id")).isNotNull();

        @SuppressWarnings("unchecked")
        Map<String, Object> serverRow = (Map<String, Object>) result.get("server_row");
        assertThat(serverRow).containsEntry("updated_by_display_name", "所有者")
                .containsEntry("version", 2);

        // 服务端保留双方版本；不覆盖任何一方的数据
        assertThat(jdbc.queryForObject("SELECT amount FROM transactions WHERE book_id = ? AND id = ?",
                Long.class, bookId, txId)).isEqualTo(2400L);
        assertThat(jdbc.queryForObject("SELECT count(*) FROM sync_conflicts WHERE book_id = ? AND status = 'OPEN'",
                Integer.class, bookId)).isEqualTo(1);
        assertThat(jdbc.queryForObject(
                "SELECT count(*) FROM book_events WHERE book_id = ? AND type = 'CONFLICT_OPENED'",
                Integer.class, bookId)).isEqualTo(1);
    }

    @Test
    void goneRowReturnsConflictWithoutServerRecord() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");

        ResponseEntity<Map<String, Object>> resp = push(owner, bookId, 1, UUID.randomUUID(),
                List.of(change("transactions", UUID.randomUUID(), 3, Map.of("amount", 100))));

        Map<String, Object> result = results(resp).get(0);
        assertThat(result).containsEntry("status", "CONFLICT").containsEntry("reason", "GONE");
        assertThat(result.get("server_row")).isNull();
        assertThat(jdbc.queryForObject("SELECT count(*) FROM sync_conflicts WHERE book_id = ?",
                Integer.class, bookId)).isZero();
    }

    @Test
    void removedMemberGetsTerminal403AndNothingIsWritten() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        Tokens editor = register(uniqueUsername("edt"), "可编辑");
        UUID bookId = registerBook(owner, "账本");
        acceptInvite(editor, createInvite(owner, bookId));

        call(HttpMethod.DELETE, "/api/v1/books/" + bookId + "/members/" + editor.userId(), null, owner.accessToken());

        ResponseEntity<Map<String, Object>> resp = push(editor, bookId, 1, UUID.randomUUID(),
                List.of(change("accounts", UUID.randomUUID(), 0, accountFields("现金"))));

        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);
        assertThat(resp.getBody()).containsEntry("code", "MEMBER_REMOVED").containsKey("removed_at");
        assertThat(jdbc.queryForObject("SELECT count(*) FROM accounts WHERE book_id = ?", Integer.class, bookId))
                .isZero();
    }

    @Test
    void nonMemberCannotPush() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        Tokens stranger = register(uniqueUsername("str"), "陌生人");
        UUID bookId = registerBook(owner, "账本");

        ResponseEntity<Map<String, Object>> resp = push(stranger, bookId, 1, UUID.randomUUID(),
                List.of(change("accounts", UUID.randomUUID(), 0, accountFields("现金"))));

        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);
        assertThat(resp.getBody()).containsEntry("code", "NOT_A_MEMBER");
    }

    @Test
    void oversizedBatchIsRejectedWith413() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");

        List<Map<String, Object>> changes = new ArrayList<>();
        for (int i = 0; i < 501; i++) {
            changes.add(change("accounts", UUID.randomUUID(), 0, accountFields("账户" + i)));
        }
        ResponseEntity<Map<String, Object>> resp = push(owner, bookId, 1, UUID.randomUUID(), changes);

        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.PAYLOAD_TOO_LARGE);
        assertThat(resp.getBody()).containsEntry("code", "PAYLOAD_TOO_LARGE");
    }

    @Test
    void serverManagedFieldsAreRejected() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");

        Map<String, Object> fields = accountFields("现金");
        fields.put("created_by", UUID.randomUUID().toString());
        ResponseEntity<Map<String, Object>> resp = push(owner, bookId, 1, UUID.randomUUID(),
                List.of(change("accounts", UUID.randomUUID(), 0, fields)));

        assertThat(results(resp).get(0)).containsEntry("status", "REJECTED")
                .containsEntry("reason", "VALIDATION_FAILED");
    }

    @Test
    void differentUserReusingSameBatchIdGets422() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        Tokens editor = register(uniqueUsername("edt"), "可编辑");
        UUID bookId = registerBook(owner, "账本");
        acceptInvite(editor, createInvite(owner, bookId));

        UUID accountId = UUID.randomUUID();
        push(owner, bookId, 1, UUID.randomUUID(), List.of(change("accounts", accountId, 0, accountFields("现金"))));

        UUID batchId = UUID.randomUUID();
        List<Map<String, Object>> changes = List.of(
                change("transactions", UUID.randomUUID(), 0, transactionFields(accountId, 500, "午饭")));
        assertThat(push(owner, bookId, 1, batchId, changes).getStatusCode()).isEqualTo(HttpStatus.OK);

        ResponseEntity<Map<String, Object>> reused = push(editor, bookId, 1, batchId, changes);
        assertThat(reused.getStatusCode()).isEqualTo(HttpStatus.UNPROCESSABLE_ENTITY);
        assertThat(reused.getBody()).containsEntry("code", "BATCH_ID_REUSED");
    }

    @Test
    void unicodeCodePointLengthAccepts64EmojiAndRejects65() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");

        // 64 个 emoji = 128 UTF-16 码元，但按 Unicode 码点正好 64（P1 #14）
        String okName = "😀".repeat(64);
        String tooLong = "😀".repeat(65);
        ResponseEntity<Map<String, Object>> resp = push(owner, bookId, 1, UUID.randomUUID(), List.of(
                change("accounts", UUID.randomUUID(), 0, accountFields(okName)),
                change("accounts", UUID.randomUUID(), 0, accountFields(tooLong))));

        List<Map<String, Object>> results = results(resp);
        assertThat(results.get(0)).containsEntry("status", "ACCEPTED");
        assertThat(results.get(1)).containsEntry("status", "REJECTED")
                .containsEntry("reason", "VALIDATION_FAILED");
    }

    @Test
    void categoryTxTypeMismatchAndDepthExceedingTwoAreRejected() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");
        UUID accountId = UUID.randomUUID();
        UUID parentCat = UUID.randomUUID();
        UUID childCat = UUID.randomUUID();
        UUID incomeCat = UUID.randomUUID();

        Map<String, Object> parentFields = Map.of(
                "name", "餐饮", "tx_type", 1, "icon", "food",
                "created_at", "2026-12-12T00:00:00Z", "updated_at", "2026-12-12T00:00:00Z");
        Map<String, Object> childFields = Map.of(
                "parent_id", parentCat.toString(), "name", "午饭", "tx_type", 1, "icon", "lunch",
                "created_at", "2026-12-12T00:00:00Z", "updated_at", "2026-12-12T00:00:00Z");
        Map<String, Object> incomeFields = Map.of(
                "name", "工资", "tx_type", 2, "icon", "salary",
                "created_at", "2026-12-12T00:00:00Z", "updated_at", "2026-12-12T00:00:00Z");
        Map<String, Object> validTx = transactionFields(accountId, 2000, "面条");
        validTx.put("category_id", childCat.toString());

        // 同批次建账 + 父分类 + 子分类 + 匹配流水应全部 ACCEPTED
        ResponseEntity<Map<String, Object>> ok = push(owner, bookId, 1, UUID.randomUUID(), List.of(
                change("accounts", accountId, 0, accountFields("现金")),
                change("categories", parentCat, 0, parentFields),
                change("categories", childCat, 0, childFields),
                change("categories", incomeCat, 0, incomeFields),
                change("transactions", UUID.randomUUID(), 0, validTx)));
        assertThat(results(ok)).allSatisfy(r -> assertThat(r).containsEntry("status", "ACCEPTED"));

        // 三级分类 / 子分类 tx_type 不一致 / 流水 tx_type 与分类不匹配 全部 REJECTED
        Map<String, Object> grandChild = Map.of(
                "parent_id", childCat.toString(), "name", "三级", "tx_type", 1, "icon", "x",
                "created_at", "2026-12-12T00:00:00Z", "updated_at", "2026-12-12T00:00:00Z");
        Map<String, Object> wrongChildType = Map.of(
                "parent_id", parentCat.toString(), "name", "错类", "tx_type", 2, "icon", "x",
                "created_at", "2026-12-12T00:00:00Z", "updated_at", "2026-12-12T00:00:00Z");
        Map<String, Object> mismatchTx = transactionFields(accountId, 100, "错分类");
        mismatchTx.put("category_id", incomeCat.toString());

        ResponseEntity<Map<String, Object>> bad = push(owner, bookId, 1, UUID.randomUUID(), List.of(
                change("categories", UUID.randomUUID(), 0, grandChild),
                change("categories", UUID.randomUUID(), 0, wrongChildType),
                change("transactions", UUID.randomUUID(), 0, mismatchTx)));
        assertThat(results(bad)).allSatisfy(r -> assertThat(r)
                .containsEntry("status", "REJECTED")
                .containsEntry("reason", "VALIDATION_FAILED"));
    }

    @Test
    void missingBaseVersionAndNullForNotNullColumnAreRejected() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");
        UUID accountId = UUID.randomUUID();
        UUID txId = UUID.randomUUID();
        push(owner, bookId, 1, UUID.randomUUID(), List.of(
                change("accounts", accountId, 0, accountFields("现金")),
                change("transactions", txId, 0, transactionFields(accountId, 500, "饭"))));

        Map<String, Object> missingBaseVersion = new LinkedHashMap<>();
        missingBaseVersion.put("table", "accounts");
        missingBaseVersion.put("id", UUID.randomUUID().toString());
        missingBaseVersion.put("fields", accountFields("无版本号"));

        Map<String, Object> nullAmount = new LinkedHashMap<>();
        nullAmount.put("amount", null);

        ResponseEntity<Map<String, Object>> resp = push(owner, bookId, 1, UUID.randomUUID(), List.of(
                missingBaseVersion,
                change("transactions", txId, 1, nullAmount)));

        assertThat(results(resp).get(0)).containsEntry("status", "REJECTED").containsEntry("reason", "VALIDATION_FAILED");
        assertThat(results(resp).get(1)).containsEntry("status", "REJECTED").containsEntry("reason", "VALIDATION_FAILED");
    }

    @Test
    void epochCheckedBeforeRemovedMembership() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        Tokens editor = register(uniqueUsername("edt"), "可编辑");
        UUID bookId = registerBook(owner, "账本");
        acceptInvite(editor, createInvite(owner, bookId));
        call(HttpMethod.DELETE, "/api/v1/books/" + bookId + "/members/" + editor.userId(), null, owner.accessToken());
        jdbc.update("UPDATE book_sync_state SET sync_epoch = 2 WHERE book_id = ?", bookId);

        ResponseEntity<Map<String, Object>> resp = push(editor, bookId, 1, UUID.randomUUID(),
                List.of(change("transactions", UUID.randomUUID(), 0, transactionFields(UUID.randomUUID(), 100, "x"))));
        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.CONFLICT);
        assertThat(resp.getBody()).containsEntry("code", "EPOCH_MISMATCH");
    }

    // ---------------------------------------------------------------- F26：CREDIT 账户信用字段

    @Test
    void creditAccountAcceptsCreditLimitAndRepaymentDay() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");
        UUID accountId = UUID.randomUUID();

        Map<String, Object> creditFields = accountFields("信用卡");
        creditFields.put("account_type", "CREDIT");
        creditFields.put("credit_limit", 500_000);
        creditFields.put("repayment_day", 15);
        ResponseEntity<Map<String, Object>> resp = push(owner, bookId, 1, UUID.randomUUID(), List.of(
                change("accounts", accountId, 0, creditFields)));
        assertThat(results(resp).get(0)).containsEntry("status", "ACCEPTED").containsEntry("version", 1);

        Map<String, Object> row = jdbc.queryForMap(
                "SELECT account_type, credit_limit, repayment_day FROM accounts WHERE book_id = ? AND id = ?",
                bookId, accountId);
        assertThat(row.get("account_type")).isEqualTo("CREDIT");
        assertThat(((Number) row.get("credit_limit")).longValue()).isEqualTo(500_000L);
        assertThat(((Number) row.get("repayment_day")).intValue()).isEqualTo(15);

        // 部分更新只改 repayment_day：credit_limit 必须保持原值（字段存在性语义）
        ResponseEntity<Map<String, Object>> partial = push(owner, bookId, 1, UUID.randomUUID(), List.of(
                change("accounts", accountId, 1, Map.of("repayment_day", 20))));
        assertThat(results(partial).get(0)).containsEntry("status", "ACCEPTED").containsEntry("version", 2);

        Map<String, Object> after = jdbc.queryForMap(
                "SELECT credit_limit, repayment_day FROM accounts WHERE book_id = ? AND id = ?",
                bookId, accountId);
        assertThat(((Number) after.get("credit_limit")).longValue()).isEqualTo(500_000L);
        assertThat(((Number) after.get("repayment_day")).intValue()).isEqualTo(20);
    }

    @Test
    void creditFieldIllegalValuesAreRejectedPerRow() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");

        // credit_limit <= 0 / repayment_day 0 或 32 / 非 CREDIT 账户设值：全部行级拒收
        Map<String, Object> zeroLimit = accountFields("额度零");
        zeroLimit.put("account_type", "CREDIT");
        zeroLimit.put("credit_limit", 0);
        Map<String, Object> negativeLimit = accountFields("额度负");
        negativeLimit.put("account_type", "CREDIT");
        negativeLimit.put("credit_limit", -100);
        Map<String, Object> dayZero = accountFields("还款零");
        dayZero.put("account_type", "CREDIT");
        dayZero.put("repayment_day", 0);
        Map<String, Object> day32 = accountFields("还款32");
        day32.put("account_type", "CREDIT");
        day32.put("repayment_day", 32);
        Map<String, Object> cashWithLimit = accountFields("现金带额度");
        cashWithLimit.put("credit_limit", 500_000);
        Map<String, Object> cashWithDay = accountFields("现金带还款日");
        cashWithDay.put("repayment_day", 15);

        ResponseEntity<Map<String, Object>> resp = push(owner, bookId, 1, UUID.randomUUID(), List.of(
                change("accounts", UUID.randomUUID(), 0, zeroLimit),
                change("accounts", UUID.randomUUID(), 0, negativeLimit),
                change("accounts", UUID.randomUUID(), 0, dayZero),
                change("accounts", UUID.randomUUID(), 0, day32),
                change("accounts", UUID.randomUUID(), 0, cashWithLimit),
                change("accounts", UUID.randomUUID(), 0, cashWithDay),
                change("accounts", UUID.randomUUID(), 0, accountFields("正常现金"))));

        List<Map<String, Object>> results = results(resp);
        assertThat(results).hasSize(7);
        for (int i = 0; i < 6; i++) {
            assertThat(results.get(i)).containsEntry("status", "REJECTED")
                    .containsEntry("reason", "VALIDATION_FAILED");
        }
        assertThat(results.get(6)).containsEntry("status", "ACCEPTED");
        // 毒丸行不落库：只有合法行写入
        assertThat(jdbc.queryForObject("SELECT count(*) FROM accounts WHERE book_id = ?", Integer.class, bookId))
                .isEqualTo(1);
    }
}
