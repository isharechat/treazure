package com.isharechat.treazure.server.auth;

import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

@Repository
public class UserProfileRepository {

    private final JdbcTemplate jdbc;

    public UserProfileRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public Optional<UserProfile> findById(UUID userId) {
        return jdbc.query("""
                SELECT id, username, display_name, avatar_key
                FROM users WHERE id = ?
                """, (rs, n) -> new UserProfile(
                rs.getObject("id", UUID.class),
                rs.getString("username"),
                rs.getString("display_name"),
                rs.getString("avatar_key")), userId).stream().findFirst();
    }

    public int update(UUID userId, String displayName, String avatarKey) {
        if (displayName != null && avatarKey != null) {
            return jdbc.update("""
                    UPDATE users SET display_name = ?, avatar_key = ?, updated_at = NOW() WHERE id = ?
                    """, displayName, avatarKey, userId);
        }
        if (displayName != null) {
            return jdbc.update("UPDATE users SET display_name = ?, updated_at = NOW() WHERE id = ?",
                    displayName, userId);
        }
        return jdbc.update("UPDATE users SET avatar_key = ?, updated_at = NOW() WHERE id = ?",
                avatarKey, userId);
    }
}
