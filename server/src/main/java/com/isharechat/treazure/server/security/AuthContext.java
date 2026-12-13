package com.isharechat.treazure.server.security;

import com.isharechat.treazure.server.common.ApiException;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;

/** 身份读取入口：唯一允许的 user_id 来源。 */
public final class AuthContext {

    private AuthContext() {
    }

    public static AuthPrincipal require() {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        if (auth == null || !(auth.getPrincipal() instanceof AuthPrincipal principal)) {
            throw ApiException.of(HttpStatus.UNAUTHORIZED, "UNAUTHORIZED", "Access Token 缺失或已失效");
        }
        return principal;
    }

    public static UUID userId() {
        return require().userId();
    }
}
