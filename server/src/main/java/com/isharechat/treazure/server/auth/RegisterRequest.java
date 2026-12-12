package com.isharechat.treazure.server.auth;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

public record RegisterRequest(
        @NotBlank
        @Pattern(regexp = "^[A-Za-z0-9._-]{3,32}$", message = "username 只能包含字母、数字、点、下划线与连字符，长度 3–32")
        String username,

        @NotBlank
        @Size(min = 8, max = 128, message = "password 长度 8–128")
        String password,

        @NotBlank
        @Size(min = 1, max = 64, message = "display_name 长度 1–64")
        String display_name) {
}
