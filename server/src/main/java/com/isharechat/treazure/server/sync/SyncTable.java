package com.isharechat.treazure.server.sync;

import com.isharechat.treazure.server.common.ApiException;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.springframework.http.HttpStatus;

/**
 * 四张业务表的同步契约（02 §3/§4/§5）：可写列、类型、长度与建表默认值。
 *
 * 字段存在性语义（P0 #8）：Push 只写 {@code fields} 中出现的列，缺失的键保持服务端原值；
 * 新记录缺失的列取这里的默认值（等价于列默认值），因此旧版本客户端不会把新字段抹成 NULL。
 *
 * 服务端管理的列（version / sync_seq / server_updated_at / last_device_id / created_by / updated_by / id）
 * 永远不接受客户端写入；出现在 {@code fields} 里按 VALIDATION_FAILED 拒绝，避免「请求体里塞归属」。
 */
public enum SyncTable {

    BOOKS("books", true, List.of(
            new Column("name", ColumnType.STRING, 64, true, true),
            new Column("currency", ColumnType.STRING, 8, false, true),
            new Column("icon", ColumnType.STRING, 32, false, false),
            new Column("sort_order", ColumnType.INT, 0, false, true),
            new Column("is_deleted", ColumnType.BOOLEAN, 0, false, true),
            new Column("deleted_at", ColumnType.INSTANT, 0, false, false),
            new Column("created_at", ColumnType.INSTANT, 0, false, true),
            new Column("updated_at", ColumnType.INSTANT, 0, false, true)),
            Map.of("currency", "CNY", "sort_order", 0, "is_deleted", false)),

    ACCOUNTS("accounts", true, List.of(
            new Column("name", ColumnType.STRING, 64, true, true),
            new Column("account_type", ColumnType.STRING, 24, true, true),
            new Column("currency", ColumnType.STRING, 8, false, true),
            new Column("initial_balance", ColumnType.BIGINT, 0, false, true),
            new Column("credit_limit", ColumnType.BIGINT, 0, false, false),
            new Column("repayment_day", ColumnType.SMALLINT, 0, false, false),
            new Column("include_in_net", ColumnType.BOOLEAN, 0, false, true),
            new Column("sort_order", ColumnType.INT, 0, false, true),
            new Column("is_deleted", ColumnType.BOOLEAN, 0, false, true),
            new Column("deleted_at", ColumnType.INSTANT, 0, false, false),
            new Column("created_at", ColumnType.INSTANT, 0, false, true),
            new Column("updated_at", ColumnType.INSTANT, 0, false, true)),
            Map.of("currency", "CNY", "initial_balance", 0L, "include_in_net", true,
                    "sort_order", 0, "is_deleted", false)),

    CATEGORIES("categories", true, List.of(
            new Column("parent_id", ColumnType.UUID, 0, false, false),
            new Column("name", ColumnType.STRING, 64, true, true),
            new Column("tx_type", ColumnType.SMALLINT, 0, true, true),
            new Column("icon", ColumnType.STRING, 32, true, true),
            new Column("color_hex", ColumnType.STRING, 16, false, false),
            new Column("sort_order", ColumnType.INT, 0, false, true),
            new Column("is_deleted", ColumnType.BOOLEAN, 0, false, true),
            new Column("deleted_at", ColumnType.INSTANT, 0, false, false),
            new Column("created_at", ColumnType.INSTANT, 0, false, true),
            new Column("updated_at", ColumnType.INSTANT, 0, false, true)),
            Map.of("sort_order", 0, "is_deleted", false)),

    TRANSACTIONS("transactions", false, List.of(
            new Column("account_id", ColumnType.UUID, 0, true, true),
            new Column("to_account_id", ColumnType.UUID, 0, false, false),
            new Column("category_id", ColumnType.UUID, 0, false, false),
            new Column("tx_type", ColumnType.SMALLINT, 0, true, true),
            new Column("amount", ColumnType.BIGINT, 0, true, true),
            new Column("to_amount", ColumnType.BIGINT, 0, false, false),
            new Column("occurred_at", ColumnType.INSTANT, 0, true, true),
            new Column("tz_offset_min", ColumnType.SMALLINT, 0, false, false),
            new Column("note", ColumnType.STRING, 255, false, false),
            new Column("metadata", ColumnType.JSON, 0, false, true),
            new Column("is_deleted", ColumnType.BOOLEAN, 0, false, true),
            new Column("deleted_at", ColumnType.INSTANT, 0, false, false),
            new Column("created_at", ColumnType.INSTANT, 0, false, true),
            new Column("updated_at", ColumnType.INSTANT, 0, false, true)),
            Map.of("metadata", "{}", "is_deleted", false));

    /** 服务端管理的列：出现在 fields 里一律拒绝。 */
    public static final List<String> SERVER_MANAGED = List.of(
            "id", "version", "sync_seq", "server_updated_at", "last_device_id", "created_by", "updated_by");

    public enum ColumnType { STRING, UUID, BOOLEAN, INT, SMALLINT, BIGINT, INSTANT, JSON }

    public record Column(String name, ColumnType type, int maxCodePoints, boolean requiredOnInsert, boolean notNull) {
    }

    private final String tableName;
    private final boolean skeleton;
    private final List<Column> columns;
    private final Map<String, Object> insertDefaults;
    private final Map<String, Column> byName = new LinkedHashMap<>();

    SyncTable(String tableName, boolean skeleton, List<Column> columns, Map<String, Object> insertDefaults) {
        this.tableName = tableName;
        this.skeleton = skeleton;
        this.columns = columns;
        this.insertDefaults = insertDefaults;
        for (Column c : columns) {
            byName.put(c.name(), c);
        }
    }

    public String tableName() {
        return tableName;
    }

    /** 账本骨架：books / accounts / categories 只允许 OWNER 写（02 §3，S9）。 */
    public boolean skeleton() {
        return skeleton;
    }

    public List<Column> columns() {
        return columns;
    }

    public Map<String, Object> insertDefaults() {
        return insertDefaults;
    }

    public Column column(String name) {
        return byName.get(name);
    }

    public boolean writable(String name) {
        return byName.containsKey(name);
    }

    /** 业务列的 SELECT 列表（JSON 列转文本，便于统一解码）。 */
    public String businessSelectList() {
        StringBuilder sb = new StringBuilder();
        for (Column c : columns) {
            if (sb.length() > 0) {
                sb.append(", ");
            }
            sb.append(c.type() == ColumnType.JSON ? c.name() + "::text AS " + c.name() : c.name());
        }
        return sb.toString();
    }

    /** 行定位谓词：books 以 id 定位，其余表以 (book_id, id) 定位。 */
    public String keyPredicate(String alias) {
        String prefix = alias == null || alias.isBlank() ? "" : alias + ".";
        return this == BOOKS ? prefix + "id = ?" : prefix + "book_id = ? AND " + prefix + "id = ?";
    }

    /** 业务列的写入占位符（JSON 列显式转 jsonb）。 */
    public String placeholder(Column column) {
        return column.type() == ColumnType.JSON ? "?::jsonb" : "?";
    }

    /** 拓扑顺序的表序号：books(0) → accounts(1) → categories(2) → transactions(3)。 */
    public int order() {
        return ordinal();
    }

    public static SyncTable of(String name) {
        for (SyncTable t : values()) {
            if (t.tableName.equals(name)) {
                return t;
            }
        }
        throw ApiException.of(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "未知的表名: " + name);
    }

    public static SyncTable byOrder(int order) {
        SyncTable[] values = values();
        if (order < 0 || order >= values.length) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "INVALID_CURSOR", "快照游标越界");
        }
        return values[order];
    }
}
