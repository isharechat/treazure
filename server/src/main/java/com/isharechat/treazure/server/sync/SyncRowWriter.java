package com.isharechat.treazure.server.sync;

import com.fasterxml.jackson.databind.JsonNode;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.Iterator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

/**
 * 业务行写入（Push 与冲突消解共用，保证字段存在性语义只有一份实现）。
 *
 * 字段存在性语义（P0 #8）：只写 {@code fields} 中出现的列；缺失的键保持服务端原值，
 * 新记录缺失的键取列默认值。服务端管理列（version / sync_seq / created_by / updated_by …）
 * 出现在 fields 里一律拒绝——归属只能由服务端从已验证 token 写入。
 */
@Component
public class SyncRowWriter {

    private final JdbcTemplate jdbc;
    private final SyncRowCodec codec;

    public SyncRowWriter(JdbcTemplate jdbc, SyncRowCodec codec) {
        this.jdbc = jdbc;
        this.codec = codec;
    }

    /** 转换并校验请求体中出现的字段；不可写字段直接拒绝。 */
    public Map<String, Object> convertProvided(SyncTable table, JsonNode fields) {
        if (fields == null || !fields.isObject()) {
            throw RowRejected.validation("fields 必须是 JSON 对象");
        }
        Map<String, Object> provided = new LinkedHashMap<>();
        Iterator<String> names = fields.fieldNames();
        while (names.hasNext()) {
            String name = names.next();
            if ("book_id".equals(name)) {
                continue;
            }
            if (SyncTable.SERVER_MANAGED.contains(name) || !table.writable(name)) {
                throw RowRejected.validation("不可写字段 " + name);
            }
            provided.put(name, codec.convert(table.column(name), fields.get(name)));
        }
        return provided;
    }

    public Map<String, Object> insertEffective(SyncTable table, UUID rowId, Map<String, Object> provided) {
        Map<String, Object> effective = new LinkedHashMap<>();
        effective.put("id", rowId);
        Instant now = Instant.now();
        for (SyncTable.Column column : table.columns()) {
            if (provided.containsKey(column.name())) {
                effective.put(column.name(), provided.get(column.name()));
            } else if (table.insertDefaults().containsKey(column.name())) {
                effective.put(column.name(), table.insertDefaults().get(column.name()));
            } else if ("created_at".equals(column.name()) || "updated_at".equals(column.name())) {
                // 客户端未上报业务时间时取服务端时间（列本身没有 DEFAULT）
                effective.put(column.name(), now);
            } else {
                effective.put(column.name(), null);
            }
        }
        return effective;
    }

    public Map<String, Object> updateEffective(SyncTable table, Map<String, Object> existing,
                                               Map<String, Object> provided) {
        Map<String, Object> effective = new LinkedHashMap<>();
        effective.put("id", existing.get("id"));
        for (SyncTable.Column column : table.columns()) {
            effective.put(column.name(), existing.get(column.name()));
        }
        effective.putAll(provided);
        return effective;
    }

    /** 引用与层级 / 类型一致性校验：父记录必须属于同一账本且存在（含软删除）。 */
    public void checkReferences(UUID bookId, SyncTable table, Map<String, Object> effective,
                                Set<String> acceptedInBatch) {
        switch (table) {
            case TRANSACTIONS -> {
                requireRef(bookId, SyncTable.ACCOUNTS, (UUID) effective.get("account_id"), "account_id");
                requireRef(bookId, SyncTable.ACCOUNTS, (UUID) effective.get("to_account_id"), "to_account_id");
                UUID categoryId = (UUID) effective.get("category_id");
                if (categoryId != null) {
                    Integer catTxType = jdbc.query(
                            "SELECT tx_type FROM categories WHERE book_id = ? AND id = ?",
                            (rs, n) -> rs.getInt("tx_type"), bookId, categoryId)
                            .stream().findFirst()
                            .orElseThrow(() -> RowRejected.missingParent("category_id"));
                    int txType = ((Number) effective.get("tx_type")).intValue();
                    if (catTxType != txType) {
                        throw RowRejected.validation("transactions.tx_type 与分类 tx_type 不匹配");
                    }
                }
            }
            case CATEGORIES -> {
                UUID id = (UUID) effective.get("id");
                int txType = ((Number) effective.get("tx_type")).intValue();
                UUID parentId = (UUID) effective.get("parent_id");
                if (parentId != null) {
                    record ParentInfo(UUID grandParentId, int txType) {
                    }
                    ParentInfo parent = jdbc.query(
                            "SELECT parent_id, tx_type FROM categories WHERE book_id = ? AND id = ?",
                            (rs, n) -> new ParentInfo(rs.getObject("parent_id", UUID.class), rs.getInt("tx_type")),
                            bookId, parentId).stream().findFirst()
                            .orElseThrow(() -> RowRejected.missingParent("parent_id"));
                    if (parent.grandParentId() != null) {
                        throw RowRejected.validation("分类层级深度不能超过 2");
                    }
                    if (parent.txType() != txType) {
                        throw RowRejected.validation("子分类 tx_type 必须与父分类一致");
                    }
                    boolean hasChildren = !jdbc.query(
                            "SELECT 1 FROM categories WHERE book_id = ? AND parent_id = ? LIMIT 1",
                            (rs, n) -> 1, bookId, id).isEmpty();
                    if (hasChildren) {
                        throw RowRejected.validation("已有子分类的父分类不能设为子分类");
                    }
                } else {
                    boolean mismatchedChild = !jdbc.query(
                            "SELECT 1 FROM categories WHERE book_id = ? AND parent_id = ? AND tx_type <> ? LIMIT 1",
                            (rs, n) -> 1, bookId, id, txType).isEmpty();
                    if (mismatchedChild) {
                        throw RowRejected.validation("存在不同 tx_type 的子分类，不能修改父分类 tx_type");
                    }
                }
            }
            default -> {
                // books / accounts 没有父引用
            }
        }
    }

    private void requireRef(UUID bookId, SyncTable refTable, UUID refId, String field) {
        if (refId == null) {
            return;
        }
        boolean exists = !jdbc.query("SELECT 1 FROM " + refTable.tableName() + " WHERE book_id = ? AND id = ?",
                (rs, n) -> 1, bookId, refId).isEmpty();
        if (!exists) {
            throw RowRejected.missingParent(field);
        }
    }

    public void insertRow(UUID bookId, UUID userId, String deviceId, SyncTable table, UUID rowId,
                          Map<String, Object> effective, long seq) {
        List<String> columns = new ArrayList<>();
        List<String> placeholders = new ArrayList<>();
        List<Object> args = new ArrayList<>();
        if (table != SyncTable.BOOKS) {
            columns.add("book_id");
            placeholders.add("?");
            args.add(bookId);
        }
        columns.add("id");
        placeholders.add("?");
        args.add(rowId);
        for (SyncTable.Column column : table.columns()) {
            columns.add(column.name());
            placeholders.add(table.placeholder(column));
            args.add(param(column, effective.get(column.name())));
        }
        columns.add("version");
        placeholders.add("?");
        args.add(1L);
        columns.add("sync_seq");
        placeholders.add("?");
        args.add(seq);
        columns.add("server_updated_at");
        placeholders.add("NOW()");
        columns.add("last_device_id");
        placeholders.add("?");
        args.add(deviceId);
        columns.add("created_by");
        placeholders.add("?");
        args.add(userId);
        columns.add("updated_by");
        placeholders.add("?");
        args.add(userId);

        jdbc.update("INSERT INTO " + table.tableName() + " (" + String.join(", ", columns) + ") VALUES ("
                + String.join(", ", placeholders) + ")", args.toArray());
    }

    public void updateRow(UUID bookId, UUID userId, String deviceId, SyncTable table, UUID rowId,
                          Map<String, Object> provided, long seq) {
        List<String> assignments = new ArrayList<>();
        List<Object> args = new ArrayList<>();
        for (Map.Entry<String, Object> entry : provided.entrySet()) {
            SyncTable.Column column = table.column(entry.getKey());
            assignments.add(column.name() + " = " + table.placeholder(column));
            args.add(param(column, entry.getValue()));
        }
        assignments.add("version = version + 1");
        assignments.add("sync_seq = ?");
        args.add(seq);
        assignments.add("server_updated_at = NOW()");
        assignments.add("last_device_id = ?");
        args.add(deviceId);
        assignments.add("updated_by = ?");
        args.add(userId);

        Object[] keyArgs = table == SyncTable.BOOKS ? new Object[]{rowId} : new Object[]{bookId, rowId};
        Object[] all = new Object[args.size() + keyArgs.length];
        System.arraycopy(args.toArray(), 0, all, 0, args.size());
        System.arraycopy(keyArgs, 0, all, args.size(), keyArgs.length);

        jdbc.update("UPDATE " + table.tableName() + " SET " + String.join(", ", assignments)
                + " WHERE " + table.keyPredicate(null), all);
    }

    /**
     * 校验 + 写入一次更新（冲突消解用）：字段存在性语义与 Push 完全一致。
     * 返回新 version。
     */
    public long applyResolvedFields(UUID bookId, UUID userId, String deviceId, SyncTable table, UUID rowId,
                                    Map<String, Object> existing, JsonNode fields, long seq) {
        Map<String, Object> provided = convertProvided(table, fields);
        Map<String, Object> effective = updateEffective(table, existing, provided);
        codec.validateEffective(table, effective, false);
        checkReferences(bookId, table, effective, null);
        updateRow(bookId, userId, deviceId, table, rowId, provided, seq);
        return ((Number) existing.get("version")).longValue() + 1;
    }

    private Object param(SyncTable.Column column, Object value) {
        if (value == null) {
            return null;
        }
        return switch (column.type()) {
            case INSTANT -> value instanceof Instant instant ? OffsetDateTime.ofInstant(instant, ZoneOffset.UTC) : value;
            case JSON -> value instanceof JsonNode node ? node.toString() : value.toString();
            default -> value;
        };
    }
}
