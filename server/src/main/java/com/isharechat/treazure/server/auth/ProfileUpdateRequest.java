package com.isharechat.treazure.server.auth;

import com.fasterxml.jackson.annotation.JsonAlias;
import jakarta.validation.constraints.Size;

/** 可部分更新的个人资料。至少一个字段必须出现。 */
public record ProfileUpdateRequest(
        @JsonAlias("display_name")
        @Size(min = 1, max = 64, message = "displayName 长度 1–64")
        String displayName,

        @JsonAlias("avatar_key")
        String avatarKey) {
}
