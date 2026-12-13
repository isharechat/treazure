package com.isharechat.treazure.server.book;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

public record MemberView(UUID userId, String displayName, String role, String status) {
}
