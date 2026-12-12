package com.isharechat.treazure.server.book;

import java.time.Instant;
import java.util.UUID;

public record InviteCreated(UUID inviteId, String code, String role, Instant expiresAt) {
}
