package com.isharechat.treazure.server.auth;

import java.util.UUID;

public record TokenResponse(UUID user_id, String username, String display_name,
                            String access_token, String refresh_token, String token_type, long expires_in) {
}
