package com.isharechat.treazure.server.user;

import com.isharechat.treazure.server.util.UuidV7;
import java.sql.Timestamp;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.stereotype.Repository;

@Repository
public class UserRepository {

    private static final RowMapper<User> ROW_MAPPER = (rs, n) -> new User(
            rs.getObject("id", UUID.class),
            rs.getString("username"),
            rs.getString("display_name"),
            rs.getString("password_hash"),
            rs.getTimestamp("created_at").toInstant());

    private final JdbcTemplate jdbc;

    public UserRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public Optional<User> findByUsername(String username) {
        return jdbc.query(
                "SELECT id, username, display_name, password_hash, created_at FROM users WHERE LOWER(username) = LOWER(?)",
                ROW_MAPPER, username).stream().findFirst();
    }

    public Optional<User> findById(UUID id) {
        return jdbc.query(
                "SELECT id, username, display_name, password_hash, created_at FROM users WHERE id = ?",
                ROW_MAPPER, id).stream().findFirst();
    }

    public User insert(String username, String displayName, String passwordHash) {
        UUID id = UuidV7.randomUuid();
        jdbc.update("""
                INSERT INTO users (id, username, display_name, password_hash)
                VALUES (?, ?, ?, ?)
                """, id, username, displayName, passwordHash);
        return jdbc.query(
                "SELECT id, username, display_name, password_hash, created_at FROM users WHERE id = ?",
                ROW_MAPPER, id).getFirst();
    }

    public Optional<String> findDisplayName(UUID userId) {
        return jdbc.query("SELECT display_name FROM users WHERE id = ?",
                (rs, n) -> rs.getString(1), userId).stream().findFirst();
    }

    /** 账号注销（v1 仅保留接口；名下有其他成员的账本时由业务层阻断）。 */
    public int deleteById(UUID userId) {
        return jdbc.update("DELETE FROM users WHERE id = ?", userId);
    }
}
