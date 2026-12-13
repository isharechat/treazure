package com.isharechat.treazure.server.user;

import java.time.Instant;
import java.util.UUID;

public record User(UUID id, String username, String displayName, String passwordHash, Instant createdAt) {
}
