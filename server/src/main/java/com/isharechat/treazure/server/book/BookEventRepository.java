package com.isharechat.treazure.server.book;

import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

/** 成员审计链（append-only）与账本事件（v1 轮询代替推送）。 */
@Repository
public class BookEventRepository {

    private final JdbcTemplate jdbc;

    public BookEventRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public void appendMemberEvent(UUID bookId, UUID userId, String event, UUID actor, String detailJson) {
        jdbc.update("""
                INSERT INTO book_member_events (book_id, user_id, event, actor, detail)
                VALUES (?, ?, ?, ?, ?::jsonb)
                """, bookId, userId, event, actor, detailJson);
    }

    public void appendBookEvent(UUID bookId, String type, String payloadJson) {
        jdbc.update("""
                INSERT INTO book_events (book_id, type, payload) VALUES (?, ?, ?::jsonb)
                """, bookId, type, payloadJson);
    }
}
