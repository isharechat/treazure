package com.isharechat.treazure.server;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

class AuthApiTest extends AbstractApiTest {

    @Test
    void registerLoginAndMe() {
        String username = uniqueUsername("owner");
        Tokens tokens = register(username, "小王");

        ResponseEntity<Map<String, Object>> me = call(HttpMethod.GET, "/api/v1/auth/me", null, tokens.accessToken());
        assertThat(me.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(me.getBody()).containsEntry("username", username)
                .containsEntry("display_name", "小王");
        assertThat(me.getBody().get("user_id")).isEqualTo(tokens.userId().toString());

        ResponseEntity<Map<String, Object>> login = call(HttpMethod.POST, "/api/v1/auth/login",
                Map.of("username", username.toUpperCase(), "password", "password-123"), null);
        assertThat(login.getStatusCode()).isEqualTo(HttpStatus.OK);
    }

    @Test
    void duplicateUsernameRejected() {
        String username = uniqueUsername("dup");
        register(username, "甲");
        ResponseEntity<Map<String, Object>> resp = call(HttpMethod.POST, "/api/v1/auth/register",
                Map.of("username", username, "password", "password-123", "display_name", "乙"), null);
        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.CONFLICT);
        assertThat(resp.getBody()).containsEntry("code", "USERNAME_TAKEN");
    }

    @Test
    void wrongPasswordRejected() {
        String username = uniqueUsername("pwd");
        register(username, "丙");
        ResponseEntity<Map<String, Object>> resp = call(HttpMethod.POST, "/api/v1/auth/login",
                Map.of("username", username, "password", "wrong-password"), null);
        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.UNAUTHORIZED);
        assertThat(resp.getBody()).containsEntry("code", "INVALID_CREDENTIALS");
    }

    @Test
    void missingTokenIsUnauthorized() {
        ResponseEntity<Map<String, Object>> resp = call(HttpMethod.GET, "/api/v1/books", null, null);
        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.UNAUTHORIZED);
        assertThat(resp.getBody()).containsEntry("code", "UNAUTHORIZED");
    }

    @Test
    void forgedTokenIsUnauthorized() {
        ResponseEntity<Map<String, Object>> resp = call(HttpMethod.GET, "/api/v1/books", null, "not-a-jwt");
        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.UNAUTHORIZED);
    }

    @Test
    void refreshRotatesAndReuseRevokesFamily() {
        Tokens tokens = register(uniqueUsername("rot"), "丁");

        ResponseEntity<Map<String, Object>> refreshed = call(HttpMethod.POST, "/api/v1/auth/refresh",
                Map.of("refresh_token", tokens.refreshToken()), null);
        assertThat(refreshed.getStatusCode()).isEqualTo(HttpStatus.OK);
        String newRefresh = (String) refreshed.getBody().get("refresh_token");
        assertThat(newRefresh).isNotEqualTo(tokens.refreshToken());

        // 重放已轮换的旧 token：按泄露处理，整条 family 作废
        ResponseEntity<Map<String, Object>> reused = call(HttpMethod.POST, "/api/v1/auth/refresh",
                Map.of("refresh_token", tokens.refreshToken()), null);
        assertThat(reused.getStatusCode()).isEqualTo(HttpStatus.UNAUTHORIZED);
        assertThat(reused.getBody()).containsEntry("code", "REFRESH_TOKEN_REUSED");

        ResponseEntity<Map<String, Object>> afterRevoke = call(HttpMethod.POST, "/api/v1/auth/refresh",
                Map.of("refresh_token", newRefresh), null);
        assertThat(afterRevoke.getStatusCode()).isEqualTo(HttpStatus.UNAUTHORIZED);
    }

    @Test
    void userIdInRequestBodyIsIgnored() {
        Tokens attacker = register(uniqueUsername("atk"), "攻击者");
        Tokens victim = register(uniqueUsername("vic"), "受害者");

        // 请求体里带别人的 user_id：服务端必须忽略，账本归属仍是调用者本人
        UUID bookId = UUID.randomUUID();
        ResponseEntity<Map<String, Object>> resp = call(HttpMethod.POST, "/api/v1/books",
                Map.of("id", bookId.toString(), "name", "账本", "user_id", victim.userId().toString(),
                        "created_by", victim.userId().toString()),
                attacker.accessToken());
        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.CREATED);

        ResponseEntity<java.util.List<Map<String, Object>>> victimBooks = callList("/api/v1/books", victim.accessToken());
        assertThat(victimBooks.getBody()).isEmpty();

        ResponseEntity<java.util.List<Map<String, Object>>> attackerBooks = callList("/api/v1/books", attacker.accessToken());
        assertThat(attackerBooks.getBody()).hasSize(1);
        assertThat(attackerBooks.getBody().get(0).get("book_id")).isEqualTo(bookId.toString());
    }

    // ---------------------------------------------------------------- F27：PATCH /api/v1/auth/me

    @Test
    void patchMeWithoutTokenIsUnauthorized() {
        ResponseEntity<Map<String, Object>> resp = call(HttpMethod.PATCH, "/api/v1/auth/me",
                Map.of("display_name", "新名字"), null);
        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.UNAUTHORIZED);
        assertThat(resp.getBody()).containsEntry("code", "UNAUTHORIZED");
    }

    @Test
    void patchMeWithEmptyBodyIsRejected() {
        Tokens tokens = register(uniqueUsername("emp"), "空体");
        ResponseEntity<Map<String, Object>> resp = call(HttpMethod.PATCH, "/api/v1/auth/me",
                Map.of(), tokens.accessToken());
        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(resp.getBody()).containsEntry("code", "VALIDATION_FAILED");
    }

    @Test
    void patchMeRejectsEmptyOrOversizedDisplayName() {
        Tokens tokens = register(uniqueUsername("dn"), "昵称");

        // 空昵称
        ResponseEntity<Map<String, Object>> empty = call(HttpMethod.PATCH, "/api/v1/auth/me",
                Map.of("display_name", ""), tokens.accessToken());
        assertThat(empty.getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(empty.getBody()).containsEntry("code", "VALIDATION_FAILED");

        // 超 64 码点昵称
        ResponseEntity<Map<String, Object>> tooLong = call(HttpMethod.PATCH, "/api/v1/auth/me",
                Map.of("display_name", "名".repeat(65)), tokens.accessToken());
        assertThat(tooLong.getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(tooLong.getBody()).containsEntry("code", "VALIDATION_FAILED");
    }

    @Test
    void patchMeRejectsAvatarKeyOutsideWhitelist() {
        Tokens tokens = register(uniqueUsername("av"), "头像");
        ResponseEntity<Map<String, Object>> resp = call(HttpMethod.PATCH, "/api/v1/auth/me",
                Map.of("avatar_key", "not-a-preset"), tokens.accessToken());
        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(resp.getBody()).containsEntry("code", "VALIDATION_FAILED");
    }

    @Test
    void patchMeUpdatesProfileAndMemberListEchoesNewName() {
        Tokens owner = register(uniqueUsername("own"), "旧名字");
        Tokens editor = register(uniqueUsername("edt"), "可编辑");
        UUID bookId = registerBook(owner, "账本");
        acceptInvite(editor, createInvite(owner, bookId));

        ResponseEntity<Map<String, Object>> patched = call(HttpMethod.PATCH, "/api/v1/auth/me",
                Map.of("display_name", "新名字", "avatar_key", "fox"), owner.accessToken());
        assertThat(patched.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(patched.getBody()).containsEntry("display_name", "新名字")
                .containsEntry("avatar_key", "fox");

        // GET /me 返回新值
        ResponseEntity<Map<String, Object>> me = call(HttpMethod.GET, "/api/v1/auth/me", null, owner.accessToken());
        assertThat(me.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(me.getBody()).containsEntry("user_id", owner.userId().toString())
                .containsEntry("username", owner.username())
                .containsEntry("display_name", "新名字")
                .containsEntry("avatar_key", "fox");

        // 成员列表回显新昵称（跟随 BookMemberApiTest 的成员断言模式）
        ResponseEntity<List<Map<String, Object>>> books = callList("/api/v1/books", owner.accessToken());
        assertThat(books.getStatusCode()).isEqualTo(HttpStatus.OK);
        Map<String, Object> book = books.getBody().get(0);
        @SuppressWarnings("unchecked")
        List<Map<String, Object>> members = (List<Map<String, Object>>) book.get("members");
        assertThat(members).extracting(m -> m.get("display_name"))
                .containsExactlyInAnyOrder("新名字", "可编辑");
    }
}
