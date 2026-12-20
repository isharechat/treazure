package com.isharechat.treazure.server.auth;

import java.util.UUID;

public record UserProfile(UUID userId, String username, String displayName, String avatarKey) {
}
