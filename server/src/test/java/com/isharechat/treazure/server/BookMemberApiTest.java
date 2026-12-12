package com.isharechat.treazure.server;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;

class BookMemberApiTest extends AbstractApiTest {

    @Autowired
    private JdbcTemplate jdbc;

    @Test
    void registerBookCreatesOwnerStateAndAudit() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "家庭账本");

        ResponseEntity<Map<String, Object>> resp = call(HttpMethod.POST, "/api/v1/books",
                Map.of("id", bookId.toString(), "name", "家庭账本", "currency", "CNY"), owner.accessToken());
        // 幂等：调用者已是 ACTIVE 成员 → 200
        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(resp.getBody()).containsEntry("role", "OWNER").containsEntry("epoch", 1);

        assertThat(jdbc.queryForObject("SELECT current_seq FROM book_sync_state WHERE book_id = ?",
                Long.class, bookId)).isEqualTo(1L);
        assertThat(jdbc.queryForObject(
                "SELECT count(*) FROM book_member_events WHERE book_id = ? AND event = 'JOINED'",
                Integer.class, bookId)).isEqualTo(1);
    }

    @Test
    void bookIdTakenForNonMember() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        Tokens stranger = register(uniqueUsername("str"), "陌生人");
        UUID bookId = registerBook(owner, "账本");

        ResponseEntity<Map<String, Object>> resp = call(HttpMethod.POST, "/api/v1/books",
                Map.of("id", bookId.toString(), "name", "抢占", "currency", "CNY"), stranger.accessToken());
        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.CONFLICT);
        assertThat(resp.getBody()).containsEntry("code", "BOOK_ID_TAKEN");
    }

    @Test
    void nonMemberCannotTouchBook() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        Tokens stranger = register(uniqueUsername("str"), "陌生人");
        UUID bookId = registerBook(owner, "账本");

        ResponseEntity<Map<String, Object>> invite = call(HttpMethod.POST,
                "/api/v1/books/" + bookId + "/invites", null, stranger.accessToken());
        assertThat(invite.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);
        assertThat(invite.getBody()).containsEntry("code", "NOT_A_MEMBER");

        ResponseEntity<Map<String, Object>> delete = call(HttpMethod.DELETE,
                "/api/v1/books/" + bookId, null, stranger.accessToken());
        assertThat(delete.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);
        assertThat(delete.getBody()).containsEntry("code", "NOT_A_MEMBER");
    }

    @Test
    void editorCannotManageSkeletonOrMembers() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        Tokens editor = register(uniqueUsername("edt"), "可编辑");
        UUID bookId = registerBook(owner, "账本");
        acceptInvite(editor, createInvite(owner, bookId));

        ResponseEntity<Map<String, Object>> invite = call(HttpMethod.POST,
                "/api/v1/books/" + bookId + "/invites", null, editor.accessToken());
        assertThat(invite.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);
        assertThat(invite.getBody()).containsEntry("code", "FORBIDDEN_ROLE");

        ResponseEntity<Map<String, Object>> delete = call(HttpMethod.DELETE,
                "/api/v1/books/" + bookId, null, editor.accessToken());
        assertThat(delete.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);
        assertThat(delete.getBody()).containsEntry("code", "FORBIDDEN_ROLE");

        ResponseEntity<Map<String, Object>> removeOwner = call(HttpMethod.DELETE,
                "/api/v1/books/" + bookId + "/members/" + owner.userId(), null, editor.accessToken());
        assertThat(removeOwner.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);
    }

    @Test
    void ownerCannotLeave() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");

        ResponseEntity<Map<String, Object>> resp = call(HttpMethod.POST,
                "/api/v1/books/" + bookId + "/leave", null, owner.accessToken());
        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);
        assertThat(resp.getBody()).containsEntry("code", "FORBIDDEN_ROLE");
    }

    @Test
    void inviteFlowJoinsEditorAndListsMembers() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        Tokens editor = register(uniqueUsername("edt"), "可编辑");
        UUID bookId = registerBook(owner, "账本");
        acceptInvite(editor, createInvite(owner, bookId));

        ResponseEntity<List<Map<String, Object>>> books = callList("/api/v1/books", editor.accessToken());
        assertThat(books.getStatusCode()).isEqualTo(HttpStatus.OK);
        Map<String, Object> book = books.getBody().get(0);
        assertThat(book).containsEntry("role", "EDITOR")
                .containsEntry("membership_status", "ACTIVE")
                .containsEntry("member_count", 2);

        @SuppressWarnings("unchecked")
        List<Map<String, Object>> members = (List<Map<String, Object>>) book.get("members");
        assertThat(members).hasSize(2);
        assertThat(members).extracting(m -> m.get("display_name")).containsExactlyInAnyOrder("所有者", "可编辑");
    }

    @Test
    void inviteCodeIsSingleUseAndRegeneratedCodeRevokesOld() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        Tokens first = register(uniqueUsername("fst"), "一号");
        Tokens second = register(uniqueUsername("snd"), "二号");
        UUID bookId = registerBook(owner, "账本");

        String oldCode = createInvite(owner, bookId);
        String newCode = createInvite(owner, bookId);
        assertThat(newCode).isNotEqualTo(oldCode);

        ResponseEntity<Map<String, Object>> oldResp = call(HttpMethod.POST, "/api/v1/books/invites/accept",
                Map.of("code", oldCode), first.accessToken());
        assertThat(oldResp.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);
        assertThat(oldResp.getBody()).containsEntry("code", "INVITE_REVOKED");

        acceptInvite(second, newCode);

        // 同一张有效码只能用一次
        ResponseEntity<Map<String, Object>> reuse = call(HttpMethod.POST, "/api/v1/books/invites/accept",
                Map.of("code", newCode), first.accessToken());
        assertThat(reuse.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);
        assertThat(reuse.getBody()).containsEntry("code", "INVITE_REVOKED");
    }

    @Test
    void removedMemberGetsTerminal403() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        Tokens editor = register(uniqueUsername("edt"), "可编辑");
        UUID bookId = registerBook(owner, "账本");
        acceptInvite(editor, createInvite(owner, bookId));

        ResponseEntity<Map<String, Object>> removed = call(HttpMethod.DELETE,
                "/api/v1/books/" + bookId + "/members/" + editor.userId(), null, owner.accessToken());
        assertThat(removed.getStatusCode()).isEqualTo(HttpStatus.NO_CONTENT);

        ResponseEntity<Map<String, Object>> after = call(HttpMethod.POST,
                "/api/v1/books/" + bookId + "/invites", null, editor.accessToken());
        assertThat(after.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);
        assertThat(after.getBody()).containsEntry("code", "MEMBER_REMOVED");
        assertThat(after.getBody()).containsKey("removed_at");

        // 成员行保留为 REMOVED，作审计与重新邀请入口
        assertThat(jdbc.queryForObject(
                "SELECT status FROM book_members WHERE book_id = ? AND user_id = ?",
                String.class, bookId, editor.userId())).isEqualTo("REMOVED");
    }

    @Test
    void editorCanLeave() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        Tokens editor = register(uniqueUsername("edt"), "可编辑");
        UUID bookId = registerBook(owner, "账本");
        acceptInvite(editor, createInvite(owner, bookId));

        ResponseEntity<Map<String, Object>> left = call(HttpMethod.POST,
                "/api/v1/books/" + bookId + "/leave", null, editor.accessToken());
        assertThat(left.getStatusCode()).isEqualTo(HttpStatus.NO_CONTENT);

        ResponseEntity<Map<String, Object>> after = call(HttpMethod.POST,
                "/api/v1/books/" + bookId + "/leave", null, editor.accessToken());
        assertThat(after.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);
        assertThat(after.getBody()).containsEntry("code", "MEMBER_REMOVED");
    }

    @Test
    void secondActiveOwnerIsImpossible() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        Tokens other = register(uniqueUsername("oth"), "另一个");
        UUID bookId = registerBook(owner, "账本");

        org.junit.jupiter.api.Assertions.assertThrows(DuplicateKeyException.class, () -> jdbc.update("""
                INSERT INTO book_members (book_id, user_id, role, status, joined_at)
                VALUES (?, ?, 'OWNER', 'ACTIVE', NOW())
                """, bookId, other.userId()));
    }

    @Test
    void transferNeedsAcceptanceAndKeepsSingleOwner() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        Tokens editor = register(uniqueUsername("edt"), "可编辑");
        UUID bookId = registerBook(owner, "账本");
        acceptInvite(editor, createInvite(owner, bookId));

        ResponseEntity<Map<String, Object>> created = call(HttpMethod.POST,
                "/api/v1/books/" + bookId + "/transfer", Map.of("to_user_id", editor.userId().toString()),
                owner.accessToken());
        assertThat(created.getStatusCode()).isEqualTo(HttpStatus.CREATED);
        String requestId = (String) created.getBody().get("id");

        // 发起方不能自己接受
        ResponseEntity<Map<String, Object>> selfAccept = call(HttpMethod.POST,
                "/api/v1/books/" + bookId + "/transfer/" + requestId + "/accept", null, owner.accessToken());
        assertThat(selfAccept.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);

        ResponseEntity<Map<String, Object>> accepted = call(HttpMethod.POST,
                "/api/v1/books/" + bookId + "/transfer/" + requestId + "/accept", null, editor.accessToken());
        assertThat(accepted.getStatusCode()).isEqualTo(HttpStatus.NO_CONTENT);

        assertThat(jdbc.queryForObject("SELECT role FROM book_members WHERE book_id = ? AND user_id = ?",
                String.class, bookId, owner.userId())).isEqualTo("EDITOR");
        assertThat(jdbc.queryForObject("SELECT role FROM book_members WHERE book_id = ? AND user_id = ?",
                String.class, bookId, editor.userId())).isEqualTo("OWNER");
        assertThat(jdbc.queryForObject(
                "SELECT count(*) FROM book_members WHERE book_id = ? AND role = 'OWNER' AND status = 'ACTIVE'",
                Integer.class, bookId)).isEqualTo(1);

        // 原所有者降为可编辑后不能再管理成员
        ResponseEntity<Map<String, Object>> invite = call(HttpMethod.POST,
                "/api/v1/books/" + bookId + "/invites", null, owner.accessToken());
        assertThat(invite.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);
        assertThat(invite.getBody()).containsEntry("code", "FORBIDDEN_ROLE");
    }

    @Test
    void deleteBookSoftDeletesChildrenAndBlocksFurtherMemberChanges() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");

        UUID accountId = UUID.randomUUID();
        UUID txId = UUID.randomUUID();
        jdbc.update("""
                INSERT INTO accounts (book_id, id, name, account_type, currency, initial_balance,
                                      version, sync_seq, created_at, updated_at, created_by, updated_by)
                VALUES (?, ?, '现金', 'CASH', 'CNY', 0, 1, 2, NOW(), NOW(), ?, ?)
                """, bookId, accountId, owner.userId(), owner.userId());
        jdbc.update("""
                INSERT INTO transactions (book_id, id, account_id, tx_type, amount, occurred_at,
                                          version, sync_seq, created_at, updated_at, created_by, updated_by)
                VALUES (?, ?, ?, 1, 1000, NOW(), 1, 3, NOW(), NOW(), ?, ?)
                """, bookId, txId, accountId, owner.userId(), owner.userId());

        ResponseEntity<Map<String, Object>> deleted = call(HttpMethod.DELETE,
                "/api/v1/books/" + bookId, null, owner.accessToken());
        assertThat(deleted.getStatusCode()).isEqualTo(HttpStatus.NO_CONTENT);

        assertThat(jdbc.queryForObject("SELECT is_deleted FROM books WHERE id = ?", Boolean.class, bookId)).isTrue();
        assertThat(jdbc.queryForObject("SELECT is_deleted FROM accounts WHERE book_id = ? AND id = ?",
                Boolean.class, bookId, accountId)).isTrue();
        assertThat(jdbc.queryForObject("SELECT is_deleted FROM transactions WHERE book_id = ? AND id = ?",
                Boolean.class, bookId, txId)).isTrue();
        // 每一行变更都消耗一个独立 seq：账本 1 + 账户 1 + 账单 1 = 4
        assertThat(jdbc.queryForObject("SELECT current_seq FROM book_sync_state WHERE book_id = ?",
                Long.class, bookId)).isEqualTo(4L);
        assertThat(jdbc.queryForObject(
                "SELECT count(*) FROM book_events WHERE book_id = ? AND type = 'BOOK_DELETED'",
                Integer.class, bookId)).isEqualTo(1);

        ResponseEntity<Map<String, Object>> invite = call(HttpMethod.POST,
                "/api/v1/books/" + bookId + "/invites", null, owner.accessToken());
        assertThat(invite.getStatusCode()).isEqualTo(HttpStatus.NOT_FOUND);
        assertThat(invite.getBody()).containsEntry("code", "BOOK_NOT_FOUND");
    }
}
