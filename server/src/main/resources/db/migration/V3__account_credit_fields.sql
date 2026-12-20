-- =====================================================================
-- V3：信用卡同步字段与用户头像标识
--
-- 纯增量迁移。所有新字段可空，旧客户端上传时缺失字段会使用 NULL，
-- 因此旧客户端与新服务端可以共存。仓库迁移惯例为 forward-only。
-- =====================================================================

ALTER TABLE accounts
    ADD COLUMN credit_limit BIGINT,
    ADD COLUMN repayment_day SMALLINT,
    ADD CONSTRAINT chk_accounts_credit_limit
        CHECK (credit_limit IS NULL OR credit_limit > 0),
    ADD CONSTRAINT chk_accounts_repayment_day
        CHECK (repayment_day IS NULL OR (repayment_day >= 1 AND repayment_day <= 31));

-- F27 个人资料端点使用预设头像标识。NULL 保持旧账号行为。
ALTER TABLE users
    ADD COLUMN avatar_key VARCHAR(32);
