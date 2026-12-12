package com.isharechat.treazure.server;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.core.ParameterizedTypeReference;
import org.springframework.http.HttpEntity;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.boot.test.web.client.TestRestTemplate;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
abstract class AbstractApiTest extends AbstractIntegrationTest {

    @Autowired
    protected TestRestTemplate rest;

    protected record Tokens(UUID userId, String username, String accessToken, String refreshToken) {
    }

    protected Tokens register(String username, String displayName) {
        ResponseEntity<Map<String, Object>> resp = rest.exchange(
                "/api/v1/auth/register", HttpMethod.POST,
                new HttpEntity<>(Map.of("username", username, "password", "password-123",
                        "display_name", displayName), headers(null)),
                new ParameterizedTypeReference<>() {
                });
        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.CREATED);
        return tokens(resp.getBody());
    }

    protected Tokens tokens(Map<String, Object> body) {
        return new Tokens(UUID.fromString((String) body.get("user_id")),
                (String) body.get("username"),
                (String) body.get("access_token"),
                (String) body.get("refresh_token"));
    }

    protected HttpHeaders headers(String accessToken) {
        HttpHeaders h = new HttpHeaders();
        h.setContentType(MediaType.APPLICATION_JSON);
        if (accessToken != null) {
            h.setBearerAuth(accessToken);
        }
        return h;
    }

    protected ResponseEntity<Map<String, Object>> call(HttpMethod method, String path, Object body, String token) {
        return rest.exchange(path, method, new HttpEntity<>(body, headers(token)),
                new ParameterizedTypeReference<>() {
                });
    }

    protected ResponseEntity<List<Map<String, Object>>> callList(String path, String token) {
        return rest.exchange(path, HttpMethod.GET, new HttpEntity<>(headers(token)),
                new ParameterizedTypeReference<>() {
                });
    }

    protected UUID registerBook(Tokens owner, String name) {
        UUID bookId = UUID.randomUUID();
        ResponseEntity<Map<String, Object>> resp = call(HttpMethod.POST, "/api/v1/books",
                Map.of("id", bookId.toString(), "name", name, "currency", "CNY"), owner.accessToken());
        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.CREATED);
        return bookId;
    }

    protected String createInvite(Tokens owner, UUID bookId) {
        ResponseEntity<Map<String, Object>> resp = call(HttpMethod.POST,
                "/api/v1/books/" + bookId + "/invites", null, owner.accessToken());
        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.CREATED);
        return (String) resp.getBody().get("code");
    }

    protected void acceptInvite(Tokens user, String code) {
        ResponseEntity<Map<String, Object>> resp = call(HttpMethod.POST, "/api/v1/books/invites/accept",
                Map.of("code", code), user.accessToken());
        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.OK);
    }

    protected String uniqueUsername(String prefix) {
        return prefix + UUID.randomUUID().toString().substring(0, 8);
    }
}
