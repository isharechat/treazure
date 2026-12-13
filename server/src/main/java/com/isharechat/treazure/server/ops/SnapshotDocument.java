package com.isharechat.treazure.server.ops;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.sql.Timestamp;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/**
 * 快照文件里的行格式：值一律归一化成 JSON 友好类型（UUID → 字符串、时间 → ISO-8601、
 * jsonb 列 → JSON 对象），保证「写快照」与「还原读快照」之间格式稳定、可审计。
 *
 * jsonb 列必须显式声明：不能靠「字符串长得像 JSON」判断，否则 note = "{备注}" 会被误解析。
 */
public final class SnapshotDocument {

    public static final String TABLE_BOOKS = "books";
    public static final String TABLE_ACCOUNTS = "accounts";
    public static final String TABLE_CATEGORIES = "categories";
    public static final String TABLE_TRANSACTIONS = "transactions";

    public static final java.util.List<String> TABLES = java.util.List.of(
            TABLE_BOOKS, TABLE_ACCOUNTS, TABLE_CATEGORIES, TABLE_TRANSACTIONS);

    /** 目前只有 transactions.metadata 是 jsonb。 */
    public static final Set<String> JSON_COLUMNS = Set.of("metadata");

    private SnapshotDocument() {
    }

    public static Map<String, Object> normalizeRow(ObjectMapper mapper, Map<String, Object> dbRow) {
        Map<String, Object> row = new LinkedHashMap<>();
        for (Map.Entry<String, Object> entry : dbRow.entrySet()) {
            row.put(entry.getKey(), normalizeValue(mapper, entry.getKey(), entry.getValue()));
        }
        return row;
    }

    private static Object normalizeValue(ObjectMapper mapper, String column, Object value) {
        if (value == null) {
            return null;
        }
        if (value instanceof UUID uuid) {
            return uuid.toString();
        }
        if (value instanceof Timestamp ts) {
            return ts.toInstant().toString();
        }
        if (value instanceof Instant instant) {
            return instant.toString();
        }
        if (value instanceof OffsetDateTime odt) {
            return odt.toInstant().toString();
        }
        if (JSON_COLUMNS.contains(column) && value instanceof String text) {
            try {
                return mapper.readTree(text);
            } catch (Exception e) {
                throw new IllegalStateException("jsonb 列解析失败: " + column, e);
            }
        }
        return value;
    }
}
