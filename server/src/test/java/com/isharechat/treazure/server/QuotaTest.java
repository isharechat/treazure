package com.isharechat.treazure.server;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.test.context.TestPropertySource;

/** 上限校验：每人 50 本账、每本账 10 名成员（测试里把上限调小以便跑通）。 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "treazure.limits.max-books-per-user=1",
        "treazure.limits.max-members-per-book=2"
})
class QuotaTest extends AbstractApiTest {

    @Test
    void bookQuotaExceeded() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        registerBook(owner, "第一本");

        ResponseEntity<Map<String, Object>> resp = call(HttpMethod.POST, "/api/v1/books",
                Map.of("id", UUID.randomUUID().toString(), "name", "第二本", "currency", "CNY"),
                owner.accessToken());
        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);
        assertThat(resp.getBody()).containsEntry("code", "QUOTA_EXCEEDED");
    }

    @Test
    void memberQuotaExceeded() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        Tokens editor = register(uniqueUsername("edt"), "可编辑");
        Tokens third = register(uniqueUsername("thr"), "第三人");
        UUID bookId = registerBook(owner, "账本");
        acceptInvite(editor, createInvite(owner, bookId));

        String code = createInvite(owner, bookId);
        ResponseEntity<Map<String, Object>> resp = call(HttpMethod.POST, "/api/v1/books/invites/accept",
                Map.of("code", code), third.accessToken());
        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);
        assertThat(resp.getBody()).containsEntry("code", "QUOTA_EXCEEDED");
    }
}
