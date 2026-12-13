-- =====================================================================
-- V1 鉴权与账号体系（本 issue 定义；01-server-schema.md 只声明依赖）
-- =====================================================================
-- 设计口径：
--   * 账号 = username + password，不做邮箱 / 手机号验证、找回密码、第三方登录。
--   * 账号唯一性大小写不敏感（LOWER(username) 唯一索引），登录按小写归一化匹配。
--   * user_id 只由服务端签发的 Access Token 解析得到，绝不从请求体 / 查询参数读取。
--   * Refresh Token 只存 SHA-256 哈希；轮换时旧 token 立即作废，
--     重复使用已轮换的 token 视为泄露，整条 family 全部作废。

CREATE TABLE users (
    id            UUID        PRIMARY KEY,            -- 服务端生成 UUIDv7
    username      VARCHAR(32) NOT NULL,
    display_name  VARCHAR(64) NOT NULL,               -- 「谁记的 / 谁改的」文案来源
    password_hash VARCHAR(255) NOT NULL,              -- BCrypt（cost 10）
    created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_users_username CHECK (username ~ '^[A-Za-z0-9._-]{3,32}$')
);
CREATE UNIQUE INDEX uq_users_username_lower ON users (LOWER(username));

-- Refresh Token 轮换链：family_id 相同的 token 属于同一次登录会话
CREATE TABLE refresh_tokens (
    id          UUID        PRIMARY KEY,
    user_id     UUID        NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    family_id   UUID        NOT NULL,
    token_hash  CHAR(64)    NOT NULL UNIQUE,          -- 明文只在响应里返回一次
    device_id   VARCHAR(64),
    issued_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    expires_at  TIMESTAMPTZ NOT NULL,
    revoked_at  TIMESTAMPTZ,
    replaced_by UUID,                                 -- 轮换后指向新 token
    CONSTRAINT chk_rt_expiry CHECK (expires_at > issued_at)
);
CREATE INDEX idx_refresh_tokens_user    ON refresh_tokens (user_id, revoked_at);
CREATE INDEX idx_refresh_tokens_family  ON refresh_tokens (family_id);
CREATE INDEX idx_refresh_tokens_cleanup ON refresh_tokens (expires_at);
