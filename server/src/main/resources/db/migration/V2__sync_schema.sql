-- =====================================================================
-- V2 同步与共享账本 Schema
-- 来源：docs/sync/01-server-schema.md「完整 DDL」1–13 节（租户列 = book_id）
-- 绿地建表：v1 未发布，不写兼容路径，不做 Expand-and-Contract。
-- 回滚脚本：db/rollback/U2__sync_schema.sql
-- =====================================================================

-- =========================================================
-- 1. 同步控制表：按账本维护纪元号、单调游标与有效游标下限
-- =========================================================
CREATE TABLE book_sync_state (
    book_id                  UUID PRIMARY KEY,               -- 外键在第 3 节之后以 ALTER TABLE 追加
    sync_epoch               INT    NOT NULL DEFAULT 1,      -- 纪元号：云端快照还原 / 运维回档时递增，用于拦截旧设备回滚
    current_seq              BIGINT NOT NULL DEFAULT 0,      -- 当前最新游标，仅在 FOR UPDATE 事务锁内递增，跨纪元也永不回退
    min_valid_seq            BIGINT NOT NULL DEFAULT 0,      -- 墓碑清理 / 还原后的最低有效游标，低于此值触发强制全量重拉
    last_epoch_change_reason VARCHAR(32),                    -- RESTORE / PITR：让 409 的对方能说人话
    last_epoch_changed_by    UUID,
    last_epoch_changed_at    TIMESTAMPTZ,
    last_epoch_snapshot_id   UUID,                           -- RESTORE 时为被还原的快照
    updated_at               TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_bss_epoch CHECK (sync_epoch >= 1),
    CONSTRAINT chk_bss_seq   CHECK (min_valid_seq >= 0 AND min_valid_seq <= current_seq)
);

-- =========================================================
-- 2. Push 批次幂等表：弱网重试防重记（定时任务清理 7 天前记录）
-- =========================================================
CREATE TABLE sync_push_batches (
    book_id          UUID        NOT NULL,         -- 外键在第 3 节之后以 ALTER TABLE 追加
    batch_id         UUID        NOT NULL,
    pusher_user_id   UUID        NOT NULL,         -- 命中缓存但 pusher 与当前调用者不符 → 422
    device_id        VARCHAR(64) NOT NULL,
    sync_epoch       INT         NOT NULL,
    request_hash     CHAR(64)    NOT NULL,         -- 规范化请求体的 SHA-256，同 batch_id 不同内容 → 422
    response_payload JSONB       NOT NULL,         -- 缓存该批次的逐行处理结果（ACCEPTED / CONFLICT / REJECTED）
    created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (book_id, batch_id)
);
CREATE INDEX idx_sync_push_batches_cleanup ON sync_push_batches (created_at);

-- =========================================================
-- 3. 账本表：租户根。PK 退化为 id
-- =========================================================
CREATE TABLE books (
    id                 UUID        PRIMARY KEY,     -- 客户端生成的 UUIDv7；默认账本为确定性 UUIDv5('<ownerUserId>:book:default')
    name               VARCHAR(64) NOT NULL,
    currency           VARCHAR(8)  NOT NULL DEFAULT 'CNY',
    icon               VARCHAR(32),
    sort_order         INT         NOT NULL DEFAULT 0,
    -- is_default 已移除：默认账本是「每人 / 每设备」的本地偏好，不是账本的共享属性；服务端不存这一列
    -- 同步标准元数据
    version            BIGINT      NOT NULL DEFAULT 1,
    sync_seq           BIGINT      NOT NULL,        -- 取自本账本自己的 book_sync_state.current_seq
    is_deleted         BOOLEAN     NOT NULL DEFAULT FALSE,
    deleted_at         TIMESTAMPTZ,
    created_at         TIMESTAMPTZ NOT NULL,        -- 客户端上报
    updated_at         TIMESTAMPTZ NOT NULL,        -- 客户端上报
    server_updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_device_id     VARCHAR(64),
    created_by         UUID        NOT NULL,        -- 服务端从 token 写入
    updated_by         UUID        NOT NULL,        -- 服务端从 token 写入
    CONSTRAINT chk_books_version CHECK (version >= 1),
    CONSTRAINT chk_books_deleted CHECK (is_deleted = (deleted_at IS NOT NULL))
);
-- 账本行只有一行，seq 来自本账本流，故 (id, sync_seq) 即可
CREATE INDEX idx_books_pull ON books (id, sync_seq);

-- 第 1、2 节两张控制表对 books 的外键（books 在本节才创建）
ALTER TABLE book_sync_state   ADD CONSTRAINT fk_bss_book FOREIGN KEY (book_id) REFERENCES books (id);
ALTER TABLE sync_push_batches ADD CONSTRAINT fk_spb_book FOREIGN KEY (book_id) REFERENCES books (id);

-- =========================================================
-- 4. 账户表（仅同步初始余额，绝不同步实时余额）
-- =========================================================
CREATE TABLE accounts (
    book_id            UUID        NOT NULL,
    id                 UUID        NOT NULL,
    name               VARCHAR(64) NOT NULL,
    account_type       VARCHAR(24) NOT NULL,
    currency           VARCHAR(8)  NOT NULL DEFAULT 'CNY',
    initial_balance    BIGINT      NOT NULL DEFAULT 0,   -- 最小货币单位，可为负（如信用卡初始欠款）
    include_in_net     BOOLEAN     NOT NULL DEFAULT TRUE,
    sort_order         INT         NOT NULL DEFAULT 0,
    -- 同步标准元数据
    version            BIGINT      NOT NULL DEFAULT 1,
    sync_seq           BIGINT      NOT NULL,
    is_deleted         BOOLEAN     NOT NULL DEFAULT FALSE,
    deleted_at         TIMESTAMPTZ,
    created_at         TIMESTAMPTZ NOT NULL,
    updated_at         TIMESTAMPTZ NOT NULL,
    server_updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_device_id     VARCHAR(64),
    created_by         UUID        NOT NULL,
    updated_by         UUID        NOT NULL,
    PRIMARY KEY (book_id, id),
    CONSTRAINT fk_accounts_book FOREIGN KEY (book_id) REFERENCES books (id) DEFERRABLE INITIALLY DEFERRED,
    CONSTRAINT chk_accounts_type CHECK (account_type IN ('CASH', 'DEBIT', 'CREDIT', 'EWALLET', 'INVEST')),
    CONSTRAINT chk_accounts_version CHECK (version >= 1),
    CONSTRAINT chk_accounts_deleted CHECK (is_deleted = (deleted_at IS NOT NULL))
);
CREATE UNIQUE INDEX idx_accounts_pull ON accounts (book_id, sync_seq);

-- =========================================================
-- 5. 分类表（支持二级分类，层级深度由应用层限制为 2）
-- =========================================================
CREATE TABLE categories (
    book_id            UUID        NOT NULL,
    id                 UUID        NOT NULL,       -- 账本内默认分类为确定性 UUIDv5('<bookId>:category:<seedKey>')
    parent_id          UUID,
    name               VARCHAR(64) NOT NULL,
    tx_type            SMALLINT    NOT NULL,       -- 1: 支出, 2: 收入
    icon               VARCHAR(32) NOT NULL,
    color_hex          VARCHAR(16),
    sort_order         INT         NOT NULL DEFAULT 0,
    -- 同步标准元数据
    version            BIGINT      NOT NULL DEFAULT 1,
    sync_seq           BIGINT      NOT NULL,
    is_deleted         BOOLEAN     NOT NULL DEFAULT FALSE,
    deleted_at         TIMESTAMPTZ,
    created_at         TIMESTAMPTZ NOT NULL,
    updated_at         TIMESTAMPTZ NOT NULL,
    server_updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_device_id     VARCHAR(64),
    created_by         UUID        NOT NULL,
    updated_by         UUID        NOT NULL,
    PRIMARY KEY (book_id, id),
    CONSTRAINT fk_categories_book FOREIGN KEY (book_id) REFERENCES books (id) DEFERRABLE INITIALLY DEFERRED,
    CONSTRAINT fk_categories_parent FOREIGN KEY (book_id, parent_id)
        REFERENCES categories (book_id, id) DEFERRABLE INITIALLY DEFERRED,  -- parent_id 为 NULL 时不校验（MATCH SIMPLE）
    CONSTRAINT chk_categories_type CHECK (tx_type IN (1, 2)),
    CONSTRAINT chk_categories_parent CHECK (parent_id IS NULL OR parent_id <> id),
    CONSTRAINT chk_categories_version CHECK (version >= 1),
    CONSTRAINT chk_categories_deleted CHECK (is_deleted = (deleted_at IS NOT NULL))
);
CREATE UNIQUE INDEX idx_categories_pull ON categories (book_id, sync_seq);
CREATE INDEX idx_categories_parent ON categories (book_id, parent_id) WHERE parent_id IS NOT NULL;

-- =========================================================
-- 6. 账单流水表
-- =========================================================
CREATE TABLE transactions (
    book_id            UUID         NOT NULL,
    id                 UUID         NOT NULL,
    account_id         UUID         NOT NULL,
    to_account_id      UUID,                       -- 仅转账（tx_type = 3）时非空
    category_id        UUID,                       -- 转账时必须为空；收支可为空（未分类）
    tx_type            SMALLINT     NOT NULL,      -- 1: 支出, 2: 收入, 3: 转账
    amount             BIGINT       NOT NULL,      -- 非负，转出方币种的最小单位
    to_amount          BIGINT,                     -- 跨币种转账时转入方金额；同币种为 NULL（等同 amount）
    occurred_at        TIMESTAMPTZ  NOT NULL,      -- 账单实际发生时间
    tz_offset_min      SMALLINT,                   -- 记账时本地时区偏移（分钟），用于按本地日期分组
    note               VARCHAR(255),
    metadata           JSONB        NOT NULL DEFAULT '{}'::JSONB, -- 小票链接、定位、导入来源、AI 标签；客户端必须原样保留未知键
    -- 同步标准元数据
    version            BIGINT       NOT NULL DEFAULT 1,
    sync_seq           BIGINT       NOT NULL,
    is_deleted         BOOLEAN      NOT NULL DEFAULT FALSE,
    deleted_at         TIMESTAMPTZ,
    created_at         TIMESTAMPTZ  NOT NULL,
    updated_at         TIMESTAMPTZ  NOT NULL,
    server_updated_at  TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    last_device_id     VARCHAR(64),
    created_by         UUID         NOT NULL,      -- 「这笔是谁记的」，创建后不可变
    updated_by         UUID         NOT NULL,      -- 「最后由谁改的」，冲突归因必需
    PRIMARY KEY (book_id, id),
    CONSTRAINT fk_tx_book FOREIGN KEY (book_id) REFERENCES books (id) DEFERRABLE INITIALLY DEFERRED,
    CONSTRAINT fk_tx_account FOREIGN KEY (book_id, account_id)
        REFERENCES accounts (book_id, id) DEFERRABLE INITIALLY DEFERRED,
    CONSTRAINT fk_tx_to_account FOREIGN KEY (book_id, to_account_id)
        REFERENCES accounts (book_id, id) DEFERRABLE INITIALLY DEFERRED,
    CONSTRAINT fk_tx_category FOREIGN KEY (book_id, category_id)
        REFERENCES categories (book_id, id) DEFERRABLE INITIALLY DEFERRED,
    CONSTRAINT chk_tx_type CHECK (tx_type IN (1, 2, 3)),
    CONSTRAINT chk_tx_amount CHECK (
        amount >= 0 AND amount <= 10000000000000
        AND (to_amount IS NULL OR (to_amount >= 0 AND to_amount <= 10000000000000))
    ),
    CONSTRAINT chk_tx_shape CHECK (
        (tx_type = 3 AND to_account_id IS NOT NULL AND to_account_id <> account_id AND category_id IS NULL)
        OR (tx_type IN (1, 2) AND to_account_id IS NULL AND to_amount IS NULL)
    ),
    CONSTRAINT chk_tx_tz CHECK (tz_offset_min IS NULL OR tz_offset_min BETWEEN -720 AND 840),
    CONSTRAINT chk_tx_metadata CHECK (jsonb_typeof(metadata) = 'object'),
    CONSTRAINT chk_tx_version CHECK (version >= 1),
    CONSTRAINT chk_tx_deleted CHECK (is_deleted = (deleted_at IS NOT NULL))
);
CREATE UNIQUE INDEX idx_tx_pull ON transactions (book_id, sync_seq);
CREATE INDEX idx_tx_ledger_query ON transactions (book_id, occurred_at DESC)
    WHERE is_deleted = FALSE;
-- 外键列索引：支撑墓碑清理时的引用检查与服务端统计
CREATE INDEX idx_tx_account    ON transactions (book_id, account_id);
CREATE INDEX idx_tx_to_account ON transactions (book_id, to_account_id) WHERE to_account_id IS NOT NULL;
CREATE INDEX idx_tx_category   ON transactions (book_id, category_id)   WHERE category_id IS NOT NULL;
-- 还原影响面查询（还原点之后被写入的行，按写入者分组）
CREATE INDEX idx_tx_impact ON transactions (book_id, sync_seq, updated_by);

-- =========================================================
-- 7. 云端快照元数据表（支撑还原回滚与误操作急救），按账本
-- =========================================================
CREATE TABLE cloud_snapshots (
    id                UUID PRIMARY KEY,
    book_id           UUID         NOT NULL REFERENCES books (id),
    sync_epoch        INT          NOT NULL,       -- 生成快照时的纪元
    snapshot_seq      BIGINT       NOT NULL,       -- 生成快照时的 current_seq（一致性读视图），还原影响面查询的基准
    format_version    INT          NOT NULL,       -- 快照文件格式版本，还原时据此做数据格式升级
    trigger_type      VARCHAR(24)  NOT NULL,
    status            VARCHAR(16)  NOT NULL DEFAULT 'PENDING',
    storage_key       VARCHAR(255),                -- 本地快照文件相对路径（Docker volume 挂载目录内），READY 时必填
    checksum_sha256   CHAR(64),
    size_bytes        BIGINT,
    row_counts        JSONB,                       -- {"books":1,"accounts":8,"categories":40,"transactions":5321}
    source_device_id  VARCHAR(64),                 -- MANUAL / CLIENT_UPLOAD 的发起设备
    created_by        UUID,                        -- MANUAL / CLIENT_UPLOAD 的发起人；系统触发为 NULL
    expires_at        TIMESTAMPTZ,
    created_at        TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_snap_trigger CHECK (trigger_type IN ('AUTO_DAILY', 'MANUAL', 'PRE_RESTORE_GUARD', 'CLIENT_UPLOAD')),
    CONSTRAINT chk_snap_status  CHECK (status IN ('PENDING', 'READY', 'FAILED', 'EXPIRED')),
    CONSTRAINT chk_snap_ready   CHECK (status <> 'READY' OR (storage_key IS NOT NULL AND checksum_sha256 IS NOT NULL)),
    CONSTRAINT chk_snap_actor   CHECK (trigger_type NOT IN ('MANUAL', 'CLIENT_UPLOAD') OR created_by IS NOT NULL)
);
CREATE INDEX idx_cloud_snapshots_book ON cloud_snapshots (book_id, created_at DESC);

-- =========================================================
-- 8. 还原审计与幂等表，按账本
-- =========================================================
CREATE TABLE sync_restore_logs (
    book_id             UUID        NOT NULL REFERENCES books (id),
    restore_request_id  UUID        NOT NULL,      -- 客户端生成，超时重试时复用，保证还原幂等
    snapshot_id         UUID        NOT NULL REFERENCES cloud_snapshots (id),
    guard_snapshot_id   UUID        NOT NULL REFERENCES cloud_snapshots (id), -- 还原前自动生成的防护快照
    from_epoch          INT         NOT NULL,
    to_epoch            INT         NOT NULL,
    restored_seq        BIGINT      NOT NULL,      -- 还原完成后的 current_seq
    requested_by        UUID        NOT NULL,      -- 发起人（必须是 OWNER）
    device_id           VARCHAR(64) NOT NULL,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (book_id, restore_request_id),
    CONSTRAINT chk_restore_epoch CHECK (to_epoch = from_epoch + 1)
);

-- =========================================================
-- 9. 成员表：当前状态。不参与同步、不进快照、不被还原回滚
-- =========================================================
CREATE TABLE book_members (
    book_id     UUID        NOT NULL REFERENCES books (id),
    user_id     UUID        NOT NULL,
    role        VARCHAR(8)  NOT NULL,          -- OWNER / EDITOR
    status      VARCHAR(12) NOT NULL,          -- INVITED / ACTIVE / LEFT / REMOVED
    invited_by  UUID,
    invited_at  TIMESTAMPTZ,
    joined_at   TIMESTAMPTZ,
    left_at     TIMESTAMPTZ,
    removed_by  UUID,
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (book_id, user_id),
    CONSTRAINT chk_bm_role   CHECK (role   IN ('OWNER', 'EDITOR')),
    CONSTRAINT chk_bm_status CHECK (status IN ('INVITED', 'ACTIVE', 'LEFT', 'REMOVED')),
    CONSTRAINT chk_bm_joined CHECK (status <> 'ACTIVE' OR joined_at IS NOT NULL)
);
-- 数据库层保证「一本账最多一个 ACTIVE 所有者」；「至少一个」由应用层在创建 / 转让事务里保证
CREATE UNIQUE INDEX uq_book_single_owner ON book_members (book_id)
    WHERE role = 'OWNER' AND status = 'ACTIVE';
CREATE INDEX idx_book_members_user ON book_members (user_id, status);

-- 成员状态迁移审计链（append-only，v1 只写不读）
CREATE TABLE book_member_events (
    id         BIGSERIAL   PRIMARY KEY,
    book_id    UUID        NOT NULL REFERENCES books (id),
    user_id    UUID        NOT NULL,
    event      VARCHAR(24) NOT NULL,   -- INVITED / JOINED / LEFT / REMOVED / TRANSFERRED / ROLE_CHANGED
    actor      UUID        NOT NULL,
    detail     JSONB       NOT NULL DEFAULT '{}'::JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX idx_book_member_events ON book_member_events (book_id, id);
CREATE INDEX idx_book_member_events_cleanup ON book_member_events (created_at);

-- =========================================================
-- 10. 邀请码表：只存哈希；同一账本同一时刻只有一张有效码
-- =========================================================
CREATE TABLE book_invites (
    id          UUID        PRIMARY KEY,
    book_id     UUID        NOT NULL REFERENCES books (id),
    code_hash   CHAR(64)    NOT NULL UNIQUE,   -- 明文只在创建响应里返回一次
    role        VARCHAR(8)  NOT NULL DEFAULT 'EDITOR',
    created_by  UUID        NOT NULL,
    max_uses    INT         NOT NULL DEFAULT 1,
    used_count  INT         NOT NULL DEFAULT 0,
    expires_at  TIMESTAMPTZ NOT NULL,         -- 创建时刻 + 7 天
    revoked_at  TIMESTAMPTZ,                  -- 重新生成 / 被用尽 / 所有者作废时写入
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_bi_role  CHECK (role IN ('OWNER', 'EDITOR')),   -- OWNER 邀请码仅用于转让
    CONSTRAINT chk_bi_uses  CHECK (max_uses >= 1 AND used_count >= 0 AND used_count <= max_uses)
);
-- 「同一账本同一时刻只有一张有效码」；重新生成必须先作废旧码（同一事务内 UPDATE 再 INSERT）
CREATE UNIQUE INDEX uq_book_invite_live ON book_invites (book_id) WHERE revoked_at IS NULL;
CREATE INDEX idx_book_invites_cleanup ON book_invites (expires_at);

-- =========================================================
-- 11. 所有者转让请求：需对方接受才生效
-- =========================================================
CREATE TABLE book_transfer_requests (
    id            UUID        PRIMARY KEY,
    book_id       UUID        NOT NULL REFERENCES books (id),
    from_user_id  UUID        NOT NULL,
    to_user_id    UUID        NOT NULL,
    status        VARCHAR(12) NOT NULL DEFAULT 'PENDING',  -- PENDING / ACCEPTED / DECLINED / CANCELLED
    created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    decided_at    TIMESTAMPTZ,
    CONSTRAINT chk_btr_status  CHECK (status IN ('PENDING', 'ACCEPTED', 'DECLINED', 'CANCELLED')),
    CONSTRAINT chk_btr_self    CHECK (from_user_id <> to_user_id),
    CONSTRAINT chk_btr_decided CHECK ((status = 'PENDING') = (decided_at IS NULL))
);
CREATE UNIQUE INDEX uq_btr_pending ON book_transfer_requests (book_id) WHERE status = 'PENDING';

-- =========================================================
-- 12. 冲突表：保留双方版本，冲突是一等资源，不进 sync_seq 流
-- =========================================================
CREATE TABLE sync_conflicts (
    id                 UUID        PRIMARY KEY,      -- 服务端生成 UUIDv7
    book_id            UUID        NOT NULL REFERENCES books (id),
    entity             VARCHAR(16) NOT NULL,         -- books / accounts / categories / transactions
    row_id             UUID        NOT NULL,
    base_version       BIGINT      NOT NULL,         -- 推送方携带的 base_version
    server_version     BIGINT      NOT NULL,         -- 冲突发生时的服务端 version
    server_row         JSONB,                        -- 冲突发生时的服务端行快照
    incoming_fields    JSONB       NOT NULL,         -- 推送方提交的字段（只含 fields 中出现的键）
    incoming_row       JSONB,                        -- 可选：推送方上报的本地完整行，仅用于 Diff 展示
    pusher_user_id     UUID        NOT NULL,
    pusher_device_id   VARCHAR(64) NOT NULL,
    status             VARCHAR(12) NOT NULL DEFAULT 'OPEN',   -- OPEN / RESOLVED / INVALIDATED
    resolution         VARCHAR(16),                  -- MERGED / KEEP_SERVER / KEEP_INCOMING
    resolved_fields    JSONB,
    resolved_by        UUID,
    resolved_at        TIMESTAMPTZ,
    invalidated_reason VARCHAR(32),                  -- EPOCH_CHANGED
    created_at         TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at         TIMESTAMPTZ NOT NULL DEFAULT NOW(),  -- 状态每次变化都刷新，支撑 changed_since 增量查询
    CONSTRAINT chk_sc_entity CHECK (entity IN ('books', 'accounts', 'categories', 'transactions')),
    CONSTRAINT chk_sc_status CHECK (status IN ('OPEN', 'RESOLVED', 'INVALIDATED')),
    CONSTRAINT chk_sc_res    CHECK (
        (status = 'RESOLVED') = (resolution IS NOT NULL AND resolved_by IS NOT NULL AND resolved_at IS NOT NULL)
    ),
    CONSTRAINT chk_sc_inv    CHECK ((status = 'INVALIDATED') = (invalidated_reason IS NOT NULL))
);
CREATE INDEX idx_sc_open    ON sync_conflicts (book_id, created_at DESC) WHERE status = 'OPEN';
CREATE INDEX idx_sc_row     ON sync_conflicts (book_id, entity, row_id) WHERE status = 'OPEN';
-- 客户端必须能得知「工单在服务端已消失」（被他人消解 / 还原后 INVALIDATED），否则该行永久冻结
CREATE INDEX idx_sc_changed ON sync_conflicts (book_id, updated_at);
-- 清理按 COALESCE(resolved_at, created_at) 判定（INVALIDATED 行没有 resolved_at）
CREATE INDEX idx_sc_cleanup ON sync_conflicts (created_at) WHERE status <> 'OPEN';

-- =========================================================
-- 13. 账本事件表：v1 用轮询代替推送通道
-- =========================================================
CREATE TABLE book_events (
    id         BIGSERIAL   PRIMARY KEY,
    book_id    UUID        NOT NULL REFERENCES books (id),
    type       VARCHAR(24) NOT NULL,   -- CONFLICT_OPENED / CONFLICT_RESOLVED / MEMBER_JOINED / MEMBER_LEFT
                                       -- / MEMBER_REMOVED / OWNER_TRANSFERRED / EPOCH_CHANGED / BOOK_DELETED
    payload    JSONB       NOT NULL DEFAULT '{}'::JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX idx_book_events         ON book_events (book_id, id);
CREATE INDEX idx_book_events_cleanup ON book_events (created_at);
