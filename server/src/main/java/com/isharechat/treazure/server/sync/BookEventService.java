package com.isharechat.treazure.server.sync;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.isharechat.treazure.server.common.ApiException;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

/**
 * GET /books/{book_id}/events（02 §10）：v1 用事件表轮询代替推送通道。
 * 被移除的成员看不到后续事件（已无权限），符合预期；
 * 账本软删除后，仍在册成员仍可拉取 BOOK_DELETED 事件，硬删除 / 不存在则返回 404。
 */
@Service
public class BookEventService {

    private final JdbcTemplate jdbc;
    private final SyncGuard guard;
    private final SyncTx tx;
    private final SyncRowCodec codec;
    private final ObjectMapper mapper;

    public BookEventService(JdbcTemplate jdbc, SyncGuard guard, SyncTx tx, SyncRowCodec codec, ObjectMapper mapper) {
        this.jdbc = jdbc;
        this.guard = guard;
        this.tx = tx;
        this.codec = codec;
        this.mapper = mapper;
    }

    public Map<String, Object> events(UUID bookId, UUID userId, Long afterId, Integer limit) {
        long after = afterId == null ? 0L : Math.max(afterId, 0L);
        int max = limit == null ? 100 : Math.min(Math.max(limit, 1), 500);

        return tx.inReadOnly(() -> {
            if (jdbc.query("SELECT 1 FROM book_sync_state WHERE book_id = ?", (rs, n) -> 1, bookId).isEmpty()) {
                throw ApiException.of(HttpStatus.NOT_FOUND, "BOOK_NOT_FOUND", "账本不存在或已硬删除");
            }
            guard.requireActiveMember(bookId, userId);

            List<Map<String, Object>> events = new ArrayList<>();
            long lastId = after;
            for (Map<String, Object> row : jdbc.queryForList("""
                    SELECT id, type, payload::text AS payload, created_at FROM book_events
                    WHERE book_id = ? AND id > ? ORDER BY id LIMIT ?
                    """, bookId, after, max)) {
                Map<String, Object> event = new LinkedHashMap<>();
                event.put("id", row.get("id"));
                event.put("type", row.get("type"));
                event.put("payload", readJson(row.get("payload")));
                event.put("created_at", codec.normalize(row.get("created_at")));
                events.add(event);
                lastId = ((Number) row.get("id")).longValue();
            }

            Map<String, Object> body = new LinkedHashMap<>();
            body.put("events", events);
            body.put("next_id", lastId);
            body.put("has_more", events.size() == max);
            return body;
        });
    }

    private Object readJson(Object value) {
        if (value == null) {
            return Map.of();
        }
        try {
            return mapper.readTree(value.toString());
        } catch (Exception e) {
            throw new IllegalStateException("事件 payload JSON 解析失败", e);
        }
    }
}
