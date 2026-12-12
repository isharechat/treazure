package com.isharechat.treazure.server.book;

import jakarta.validation.constraints.NotBlank;

public record AcceptInviteRequest(@NotBlank String code) {
}
