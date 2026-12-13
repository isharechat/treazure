package com.isharechat.treazure.server.auth;

import java.sql.Timestamp;
import java.time.Instant;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.stereotype.Repository;

@Repository
public class RefreshTokenRepository {

    private static final String COLUMNS =
            "id, user_id, family_id, token_hash, device_id, expires_at, revoked_at, replaced_by";

    private static final RowMapper<RefreshTokenRow> ROW_MAPPER = (rs, n) -> new RefreshTokenRow(
            rs.getObject("id", UUID.class),
            rs.getObject("user_id", UUID.class),
            rs.getObject("family_id", UUID.class),
            rs.getString("token_hash"),
            rs.getString("device_id"),
            rs.getTimestamp("expires_at").toInstant(),
            toInstant(rs.getTimestamp("revoked_at")),
            rs.getObject("replaced_by", UUID.class));

    private final JdbcTemplate jdbc;

    public RefreshTokenRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public void insert(UUID id, UUID userId, UUID familyId, String tokenHash, String deviceId, Instant expiresAt) {
        jdbc.update("""
                INSERT INTO refresh_tokens (id, user_id, family_id, token_hash, device_id, expires_at)
                VALUES (?, ?, ?, ?, ?, ?)
                """, id, userId, familyId, tokenHash, deviceId, Timestamp.from(expiresAt));
    }

    public Optional<RefreshTokenRow> findByHash(String tokenHash) {
        return jdbc.query("SELECT " + COLUMNS + " FROM refresh_tokens WHERE token_hash = ?",
                ROW_MAPPER, tokenHash).stream().findFirst();
    }

    /** 轮换：旧 token 立即作废并指向新 token。 */
    public int markRotated(UUID id, UUID replacedBy) {
        return jdbc.update("""
                UPDATE refresh_tokens SET revoked_at = NOW(), replaced_by = ? WHERE id = ? AND revoked_at IS NULL
                """, replacedBy, id);
    }

    public int revokeFamily(UUID familyId) {
        return jdbc.update("UPDATE refresh_tokens SET revoked_at = NOW() WHERE family_id = ? AND revoked_at IS NULL",
                familyId);
    }

    public int deleteExpiredBefore(Instant cutoff) {
        return jdbc.update("DELETE FROM refresh_tokens WHERE expires_at < ?", Timestamp.from(cutoff));
    }

    private static Instant toInstant(Timestamp ts) {
        return ts == null ? null : ts.toInstant();
    }
}
