package com.isharechat.treazure.server.sync;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.isharechat.treazure.server.common.ApiException;
import com.isharechat.treazure.server.util.Hashing;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;

/**
 * 快照分页的签名不透明游标（02 §5）。
 *
 * 载荷 = { b: bookId, t: 表序号, id: 最后一行 id, w: snapshot_watermark }，
 * 签名 = HMAC-SHA256(密钥, 载荷)。游标被篡改、跨账本复用或格式不对一律 400 INVALID_CURSOR。
 */
public final class SnapshotCursor {

    private SnapshotCursor() {
    }

    public record Decoded(int tableOrder, UUID rowId, long watermark, int epoch) {
    }

    public static String encode(ObjectMapper mapper, String secret, UUID bookId, int tableOrder,
                                UUID rowId, long watermark, int epoch) {
        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("b", bookId.toString());
        payload.put("t", tableOrder);
        payload.put("id", rowId.toString());
        payload.put("w", watermark);
        payload.put("e", epoch);
        String json;
        try {
            json = mapper.writeValueAsString(payload);
        } catch (Exception e) {
            throw new IllegalStateException("游标序列化失败", e);
        }
        String body = Base64.getUrlEncoder().withoutPadding().encodeToString(json.getBytes(StandardCharsets.UTF_8));
        return body + "." + signature(secret, body);
    }

    public static Decoded decode(ObjectMapper mapper, String secret, UUID bookId, String token) {
        int dot = token.indexOf('.');
        if (dot <= 0 || dot == token.length() - 1) {
            throw invalid();
        }
        String body = token.substring(0, dot);
        String signature = token.substring(dot + 1);
        if (!MessageDigest.isEqual(signature(secret, body).getBytes(StandardCharsets.UTF_8),
                signature.getBytes(StandardCharsets.UTF_8))) {
            throw invalid();
        }
        try {
            byte[] decoded = Base64.getUrlDecoder().decode(body);
            JsonNode node = mapper.readTree(decoded);
            if (!bookId.toString().equals(node.path("b").asText())
                    || !node.hasNonNull("e") || !node.hasNonNull("w")) {
                throw invalid();
            }
            return new Decoded(node.path("t").asInt(), UUID.fromString(node.path("id").asText()),
                    node.path("w").asLong(), node.path("e").asInt());
        } catch (ApiException e) {
            throw e;
        } catch (Exception e) {
            throw invalid();
        }
    }

    private static String signature(String secret, String body) {
        return Base64.getUrlEncoder().withoutPadding()
                .encodeToString(Hashing.hmacSha256Hex(secret, body).getBytes(StandardCharsets.UTF_8));
    }

    private static ApiException invalid() {
        return ApiException.of(HttpStatus.BAD_REQUEST, "INVALID_CURSOR", "快照游标无效或已过期");
    }
}
