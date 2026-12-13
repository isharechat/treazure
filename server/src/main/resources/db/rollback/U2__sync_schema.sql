-- =====================================================================
-- U2 回滚：撤销 V2__sync_schema.sql
-- 用法（人工执行，Flyway Community 不托管 undo 脚本）：
--   psql "$DB_URL" -v ON_ERROR_STOP=1 -f db/rollback/U2__sync_schema.sql
--   然后删除 flyway_schema_history 中 version = '2' 的记录，或直接整库重建。
-- 顺序：先子表后父表，避免外键阻塞。
-- =====================================================================
BEGIN;

DROP TABLE IF EXISTS book_events;
DROP TABLE IF EXISTS sync_conflicts;
DROP TABLE IF EXISTS book_transfer_requests;
DROP TABLE IF EXISTS book_invites;
DROP TABLE IF EXISTS book_member_events;
DROP TABLE IF EXISTS book_members;
DROP TABLE IF EXISTS sync_restore_logs;
DROP TABLE IF EXISTS cloud_snapshots;
DROP TABLE IF EXISTS transactions;
DROP TABLE IF EXISTS categories;
DROP TABLE IF EXISTS accounts;
DROP TABLE IF EXISTS sync_push_batches;
DROP TABLE IF EXISTS book_sync_state;
DROP TABLE IF EXISTS books;

DELETE FROM flyway_schema_history WHERE version = '2';

COMMIT;
