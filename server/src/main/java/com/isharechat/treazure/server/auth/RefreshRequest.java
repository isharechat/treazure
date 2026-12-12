package com.isharechat.treazure.server.auth;

import jakarta.validation.constraints.NotBlank;

public record RefreshRequest(@NotBlank String refresh_token) {
}
