-- =====================================================================
-- U1 回滚：撤销 V1__auth_users.sql
-- 注意：users 被 refresh_tokens 引用，先删子表。
-- =====================================================================
BEGIN;

DROP TABLE IF EXISTS refresh_tokens;
DROP TABLE IF EXISTS users;

DELETE FROM flyway_schema_history WHERE version = '1';

COMMIT;
