package com.isharechat.treazure.server;

import static org.assertj.core.api.Assertions.assertThat;

import java.net.URI;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

class SyncConflictApiTest extends SyncApiTestBase {

    private record Fixture(Tokens owner, Tokens editor, UUID bookId, UUID accountId, UUID txId) {
    }

    private Fixture conflictFixture() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        Tokens editor = register(uniqueUsername("edt"), "可编辑");
        UUID bookId = registerBook(owner, "账本");
        acceptInvite(editor, createInvite(owner, bookId));

        UUID accountId = UUID.randomUUID();
        UUID txId = UUID.randomUUID();
        push(owner, bookId, 1, UUID.randomUUID(), List.of(
                change("accounts", accountId, 0, accountFields("现金")),
                change("transactions", txId, 0, transactionFields(accountId, 2350, "午饭"))));
        push(owner, bookId, 1, UUID.randomUUID(),
                List.of(change("transactions", txId, 1, Map.of("amount", 2400))));
        return new Fixture(owner, editor, bookId, accountId, txId);
    }

    private String openConflict(Fixture f, Tokens pusher, int amount) {
        ResponseEntity<Map<String, Object>> resp = push(pusher, f.bookId(), 1, UUID.randomUUID(),
                List.of(change("transactions", f.txId(), 1, Map.of("amount", amount))));
        Map<String, Object> result = results(resp).get(0);
        assertThat(result).containsEntry("status", "CONFLICT");
        return (String) result.get("conflict_id");
    }

    @Test
    void resolveWritesRowAtomicallyAndClosesConflict() {
        Fixture f = conflictFixture();
        String conflictId = openConflict(f, f.editor(), 2500);

        Map<String, Object> body = new LinkedHashMap<>();
        body.put("resolution", "KEEP_INCOMING");
        body.put("fields", Map.of("amount", 2500));
        body.put("expected_server_version", 2);
        body.put("expected_open_conflict_ids", List.of(conflictId));

        ResponseEntity<Map<String, Object>> resp = sync(HttpMethod.POST,
                "/api/v1/books/" + f.bookId() + "/sync/conflicts/" + conflictId + "/resolve",
                body, f.editor().accessToken(), 1);

        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(resp.getBody()).containsEntry("status", "RESOLVED").containsEntry("version", 3);
        assertThat(jdbc.queryForObject("SELECT amount FROM transactions WHERE book_id = ? AND id = ?",
                Long.class, f.bookId(), f.txId())).isEqualTo(2500L);
        assertThat(jdbc.queryForMap("SELECT status, resolution, resolved_by FROM sync_conflicts WHERE id = ?",
                UUID.fromString(conflictId)))
                .containsEntry("status", "RESOLVED")
                .containsEntry("resolution", "KEEP_INCOMING");
        assertThat(jdbc.queryForObject(
                "SELECT count(*) FROM book_events WHERE book_id = ? AND type = 'CONFLICT_RESOLVED'",
                Integer.class, f.bookId())).isEqualTo(1);
    }

    @Test
    void keepServerDoesNotTouchTheRow() {
        Fixture f = conflictFixture();
        String conflictId = openConflict(f, f.editor(), 2500);

        Map<String, Object> body = new LinkedHashMap<>();
        body.put("resolution", "KEEP_SERVER");
        body.put("expected_server_version", 2);
        body.put("expected_open_conflict_ids", List.of(conflictId));

        ResponseEntity<Map<String, Object>> resp = sync(HttpMethod.POST,
                "/api/v1/books/" + f.bookId() + "/sync/conflicts/" + conflictId + "/resolve",
                body, f.owner().accessToken(), 1);

        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(jdbc.queryForObject("SELECT amount FROM transactions WHERE book_id = ? AND id = ?",
                Long.class, f.bookId(), f.txId())).isEqualTo(2400L);
        assertThat(jdbc.queryForObject("SELECT version FROM transactions WHERE book_id = ? AND id = ?",
                Long.class, f.bookId(), f.txId())).isEqualTo(2L);
    }

    @Test
    void resolveFailsWhenServerVersionMoved() {
        Fixture f = conflictFixture();
        String conflictId = openConflict(f, f.editor(), 2500);

        // 另一方又改了一次
        push(f.owner(), f.bookId(), 1, UUID.randomUUID(),
                List.of(change("transactions", f.txId(), 2, Map.of("amount", 2600))));

        Map<String, Object> body = new LinkedHashMap<>();
        body.put("resolution", "KEEP_SERVER");
        body.put("expected_server_version", 2);
        body.put("expected_open_conflict_ids", List.of(conflictId));

        ResponseEntity<Map<String, Object>> resp = sync(HttpMethod.POST,
                "/api/v1/books/" + f.bookId() + "/sync/conflicts/" + conflictId + "/resolve",
                body, f.owner().accessToken(), 1);

        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.CONFLICT);
        assertThat(resp.getBody()).containsEntry("code", "CONFLICT_SET_CHANGED");
        assertThat(jdbc.queryForObject("SELECT status FROM sync_conflicts WHERE id = ?",
                String.class, UUID.fromString(conflictId))).isEqualTo("OPEN");
    }

    @Test
    void resolveRequiresAllOpenConflictsOfTheRow() {
        Fixture f = conflictFixture();
        String first = openConflict(f, f.editor(), 2500);
        String second = openConflict(f, f.owner(), 2700);

        Map<String, Object> body = new LinkedHashMap<>();
        body.put("resolution", "KEEP_SERVER");
        body.put("expected_server_version", 2);
        body.put("expected_open_conflict_ids", List.of(first));   // 漏掉 second

        ResponseEntity<Map<String, Object>> resp = sync(HttpMethod.POST,
                "/api/v1/books/" + f.bookId() + "/sync/conflicts/" + first + "/resolve",
                body, f.owner().accessToken(), 1);

        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.CONFLICT);
        assertThat(resp.getBody()).containsEntry("code", "CONFLICT_SET_CHANGED");
        assertThat((List<?>) resp.getBody().get("open_conflict_ids")).hasSize(2);
        // 两个版本都必须还在
        assertThat(jdbc.queryForObject(
                "SELECT count(*) FROM sync_conflicts WHERE book_id = ? AND status = 'OPEN'",
                Integer.class, f.bookId())).isEqualTo(2);
    }

    @Test
    void changedSinceReturnsResolvedTickets() {
        Fixture f = conflictFixture();
        String conflictId = openConflict(f, f.editor(), 2500);
        Instant anchor = Instant.now().minusSeconds(1);

        Map<String, Object> body = new LinkedHashMap<>();
        body.put("resolution", "KEEP_SERVER");
        body.put("expected_server_version", 2);
        body.put("expected_open_conflict_ids", List.of(conflictId));
        sync(HttpMethod.POST, "/api/v1/books/" + f.bookId() + "/sync/conflicts/" + conflictId + "/resolve",
                body, f.owner().accessToken(), 1);

        ResponseEntity<List<Map<String, Object>>> open = syncGetList(
                "/api/v1/books/" + f.bookId() + "/sync/conflicts?status=OPEN", f.owner().accessToken(), 1);
        assertThat(open.getBody()).isEmpty();

        ResponseEntity<List<Map<String, Object>>> changed = syncGetList(
                "/api/v1/books/" + f.bookId() + "/sync/conflicts?changed_since=" + anchor,
                f.owner().accessToken(), 1);
        List<Map<String, Object>> tickets = changed.getBody();
        assertThat(tickets).hasSize(1);
        assertThat(tickets.get(0)).containsEntry("status", "RESOLVED")
                .containsEntry("pusher_display_name", "可编辑");
    }

    @Test
    void editorCannotResolveSkeletonConflict() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        Tokens editor = register(uniqueUsername("edt"), "可编辑");
        UUID bookId = registerBook(owner, "账本");
        acceptInvite(editor, createInvite(owner, bookId));

        UUID accountId = UUID.randomUUID();
        push(owner, bookId, 1, UUID.randomUUID(),
                List.of(change("accounts", accountId, 0, accountFields("现金"))));
        // 所有者自己制造一个账户冲突（base_version 过期）
        ResponseEntity<Map<String, Object>> conflicted = push(owner, bookId, 1, UUID.randomUUID(),
                List.of(change("accounts", accountId, 0, accountFields("改名"))));
        String conflictId = (String) results(conflicted).get(0).get("conflict_id");

        Map<String, Object> body = new LinkedHashMap<>();
        body.put("resolution", "KEEP_SERVER");
        body.put("expected_server_version", 1);
        body.put("expected_open_conflict_ids", List.of(conflictId));

        ResponseEntity<Map<String, Object>> resp = sync(HttpMethod.POST,
                "/api/v1/books/" + bookId + "/sync/conflicts/" + conflictId + "/resolve",
                body, editor.accessToken(), 1);

        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);
        assertThat(resp.getBody()).containsEntry("code", "FORBIDDEN_ROLE");
    }

    @Test
    void eventsArePolledByIdWithJsonObjectPayloadAndBookDeleted() {
        Fixture f = conflictFixture();
        openConflict(f, f.editor(), 2500);

        ResponseEntity<Map<String, Object>> resp = syncGet(
                "/api/v1/books/" + f.bookId() + "/events?after_id=0", f.owner().accessToken(), null);

        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.OK);
        @SuppressWarnings("unchecked")
        List<Map<String, Object>> events = (List<Map<String, Object>>) resp.getBody().get("events");
        assertThat(events).isNotEmpty();
        assertThat(events).extracting(e -> e.get("type")).contains("CONFLICT_OPENED");
        assertThat(events.get(0).get("payload")).isInstanceOf(Map.class);
        long nextId = ((Number) resp.getBody().get("next_id")).longValue();

        // 软删除账本后，在册成员仍可通过 /events 拉取 BOOK_DELETED
        call(HttpMethod.DELETE, "/api/v1/books/" + f.bookId(), null, f.owner().accessToken());
        ResponseEntity<Map<String, Object>> afterDelete = syncGet(
                "/api/v1/books/" + f.bookId() + "/events?after_id=" + nextId, f.editor().accessToken(), null);
        assertThat(afterDelete.getStatusCode()).isEqualTo(HttpStatus.OK);
        @SuppressWarnings("unchecked")
        List<Map<String, Object>> deletedEvents = (List<Map<String, Object>>) afterDelete.getBody().get("events");
        assertThat(deletedEvents).extracting(e -> e.get("type")).contains("BOOK_DELETED");
    }

    @Test
    void resolveRejectsExtraUnknownOpenConflictIdAndInvalidFields() {
        Fixture f = conflictFixture();
        String conflictId = openConflict(f, f.editor(), 2500);

        Map<String, Object> extraIdBody = new LinkedHashMap<>();
        extraIdBody.put("resolution", "KEEP_SERVER");
        extraIdBody.put("expected_server_version", 2);
        extraIdBody.put("expected_open_conflict_ids", List.of(conflictId, UUID.randomUUID().toString()));
        ResponseEntity<Map<String, Object>> extraResp = sync(HttpMethod.POST,
                "/api/v1/books/" + f.bookId() + "/sync/conflicts/" + conflictId + "/resolve",
                extraIdBody, f.owner().accessToken(), 1);
        assertThat(extraResp.getStatusCode()).isEqualTo(HttpStatus.CONFLICT);
        assertThat(extraResp.getBody()).containsEntry("code", "CONFLICT_SET_CHANGED");

        Map<String, Object> nullAmount = new LinkedHashMap<>();
        nullAmount.put("amount", null);
        Map<String, Object> badFieldsBody = new LinkedHashMap<>();
        badFieldsBody.put("resolution", "MERGED");
        badFieldsBody.put("fields", nullAmount);
        badFieldsBody.put("expected_server_version", 2);
        badFieldsBody.put("expected_open_conflict_ids", List.of(conflictId));
        ResponseEntity<Map<String, Object>> badResp = sync(HttpMethod.POST,
                "/api/v1/books/" + f.bookId() + "/sync/conflicts/" + conflictId + "/resolve",
                badFieldsBody, f.owner().accessToken(), 1);
        assertThat(badResp.getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(badResp.getBody()).containsEntry("code", "VALIDATION_FAILED");
    }

    @Test
    void changedSinceAcceptsRfc3339TimezoneOffset() {
        Fixture f = conflictFixture();
        String conflictId = openConflict(f, f.editor(), 2500);
        Map<String, Object> body = Map.of(
                "resolution", "KEEP_SERVER",
                "expected_server_version", 2,
                "expected_open_conflict_ids", List.of(conflictId));
        sync(HttpMethod.POST, "/api/v1/books/" + f.bookId() + "/sync/conflicts/" + conflictId + "/resolve",
                body, f.owner().accessToken(), 1);

        URI uri = URI.create("/api/v1/books/" + f.bookId() + "/sync/conflicts?changed_since="
                + URLEncoder.encode("2020-01-01T00:00:00+08:00", StandardCharsets.UTF_8));
        ResponseEntity<List<Map<String, Object>>> resp = rest.exchange(
                uri, HttpMethod.GET, new org.springframework.http.HttpEntity<>(syncHeaders(f.owner().accessToken(), 1)),
                new org.springframework.core.ParameterizedTypeReference<>() {
                });
        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(resp.getBody()).hasSize(1);
    }
}
