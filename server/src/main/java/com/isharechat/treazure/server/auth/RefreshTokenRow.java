package com.isharechat.treazure.server.auth;

import java.time.Instant;
import java.util.UUID;

public record RefreshTokenRow(UUID id, UUID userId, UUID familyId, String tokenHash, String deviceId,
                              Instant expiresAt, Instant revokedAt, UUID replacedBy) {
}
