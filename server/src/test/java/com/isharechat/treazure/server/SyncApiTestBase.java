package com.isharechat.treazure.server;

import java.time.Instant;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.core.ParameterizedTypeReference;
import org.springframework.http.HttpEntity;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;

/** 同步接口集成测试基类：统一带上 X-Device-Id / X-Sync-Protocol / X-Sync-Epoch。 */
abstract class SyncApiTestBase extends AbstractApiTest {

    protected static final String DEVICE = "test-device";

    @Autowired
    protected JdbcTemplate jdbc;

    protected HttpHeaders syncHeaders(String token, Integer epoch) {
        HttpHeaders h = headers(token);
        h.set("X-Device-Id", DEVICE);
        h.set("X-Sync-Protocol", "1");
        if (epoch != null) {
            h.set("X-Sync-Epoch", String.valueOf(epoch));
        }
        return h;
    }

    protected ResponseEntity<Map<String, Object>> sync(HttpMethod method, String path, Object body,
                                                      String token, Integer epoch) {
        return rest.exchange(path, method, new HttpEntity<>(body, syncHeaders(token, epoch)),
                new ParameterizedTypeReference<>() {
                });
    }

    protected ResponseEntity<Map<String, Object>> syncGet(String path, String token, Integer epoch) {
        return sync(HttpMethod.GET, path, null, token, epoch);
    }

    protected ResponseEntity<List<Map<String, Object>>> syncGetList(String path, String token, Integer epoch) {
        return rest.exchange(path, HttpMethod.GET, new HttpEntity<>(syncHeaders(token, epoch)),
                new ParameterizedTypeReference<>() {
                });
    }

    protected Map<String, Object> change(String table, UUID id, long baseVersion, Map<String, Object> fields) {
        Map<String, Object> change = new LinkedHashMap<>();
        change.put("table", table);
        change.put("id", id.toString());
        change.put("base_version", baseVersion);
        change.put("fields", fields);
        return change;
    }

    protected Map<String, Object> pushBody(UUID batchId, int epoch, List<Map<String, Object>> changes) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("batch_id", batchId.toString());
        body.put("epoch", epoch);
        body.put("changes", changes);
        return body;
    }

    protected ResponseEntity<Map<String, Object>> push(Tokens user, UUID bookId, int epoch, UUID batchId,
                                                       List<Map<String, Object>> changes) {
        return sync(HttpMethod.POST, "/api/v1/books/" + bookId + "/sync/push",
                pushBody(batchId, epoch, changes), user.accessToken(), epoch);
    }

    @SuppressWarnings("unchecked")
    protected List<Map<String, Object>> results(ResponseEntity<Map<String, Object>> resp) {
        return (List<Map<String, Object>>) resp.getBody().get("results");
    }

    protected Map<String, Object> accountFields(String name) {
        Map<String, Object> fields = new LinkedHashMap<>();
        fields.put("name", name);
        fields.put("account_type", "CASH");
        fields.put("currency", "CNY");
        fields.put("initial_balance", 0);
        fields.put("include_in_net", true);
        fields.put("sort_order", 0);
        fields.put("created_at", Instant.now().toString());
        fields.put("updated_at", Instant.now().toString());
        return fields;
    }

    protected Map<String, Object> transactionFields(UUID accountId, int amount, String note) {
        Map<String, Object> fields = new LinkedHashMap<>();
        fields.put("account_id", accountId.toString());
        fields.put("tx_type", 1);
        fields.put("amount", amount);
        fields.put("occurred_at", Instant.now().toString());
        fields.put("note", note);
        fields.put("created_at", Instant.now().toString());
        fields.put("updated_at", Instant.now().toString());
        return fields;
    }

    protected List<Map<String, Object>> list(Map<String, Object>... changes) {
        return new ArrayList<>(List.of(changes));
    }

    protected int epochOf(UUID bookId) {
        return jdbc.queryForObject("SELECT sync_epoch FROM book_sync_state WHERE book_id = ?",
                Integer.class, bookId);
    }

    protected long currentSeq(UUID bookId) {
        return jdbc.queryForObject("SELECT current_seq FROM book_sync_state WHERE book_id = ?",
                Long.class, bookId);
    }
}
