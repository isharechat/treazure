package com.isharechat.treazure.server.security;

import java.util.UUID;

/** 已验证的服务端身份。业务代码只能从这里取 user_id，绝不读请求体。 */
public record AuthPrincipal(UUID userId, String username, String displayName) {
}
