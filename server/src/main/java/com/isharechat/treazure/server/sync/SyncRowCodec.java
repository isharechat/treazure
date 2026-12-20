package com.isharechat.treazure.server.sync;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ArrayNode;
import com.fasterxml.jackson.databind.node.ObjectNode;
import com.isharechat.treazure.server.sync.SyncTable.Column;
import com.isharechat.treazure.server.sync.SyncTable.ColumnType;
import java.math.BigDecimal;
import java.sql.Timestamp;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.Iterator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import java.util.UUID;
import org.springframework.stereotype.Component;

/**
 * 行编解码：JSON 字段值 ↔ JDBC 参数，以及服务端行 → 下发快照。
 *
 * 长度一律按 Unicode 码点计（P1 #14：与 PostgreSQL VARCHAR(n) 一致，不用 UTF-16 码元）。
 */
@Component
public final class SyncRowCodec {

    /** 单笔金额上限：10^13 最小货币单位（决策 16）。 */
    public static final long MAX_AMOUNT = 10_000_000_000_000L;

    private final ObjectMapper mapper;

    public SyncRowCodec(ObjectMapper mapper) {
        this.mapper = mapper;
    }

    // ---------------------------------------------------------------- 写入侧

    /** 把请求体里的一个字段值转成 JDBC 参数；显式 null 返回 null。 */
    public Object convert(Column column, JsonNode node) {
        if (node == null || node.isNull()) {
            return null;
        }
        return switch (column.type()) {
            case STRING -> {
                if (!node.isTextual()) {
                    throw RowRejected.validation(column.name() + " 必须是字符串");
                }
                String value = node.asText();
                int codePoints = value.codePointCount(0, value.length());
                if (column.maxCodePoints() > 0 && codePoints > column.maxCodePoints()) {
                    throw RowRejected.validation(column.name() + " 超过 " + column.maxCodePoints() + " 个字符");
                }
                yield value;
            }
            case UUID -> {
                if (!node.isTextual()) {
                    throw RowRejected.validation(column.name() + " 必须是 UUID 字符串");
                }
                try {
                    yield UUID.fromString(node.asText());
                } catch (IllegalArgumentException e) {
                    throw RowRejected.validation(column.name() + " 不是合法 UUID");
                }
            }
            case BOOLEAN -> {
                if (!node.isBoolean()) {
                    throw RowRejected.validation(column.name() + " 必须是布尔值");
                }
                yield node.asBoolean();
            }
            case INT, SMALLINT, BIGINT -> {
                if (!node.isIntegralNumber()) {
                    throw RowRejected.validation(column.name() + " 必须是整数（金额禁用浮点）");
                }
                if (!node.canConvertToLong()) {
                    throw RowRejected.validation(column.name() + " 超出 BIGINT 范围");
                }
                long value = node.asLong();
                if (column.type() == ColumnType.INT && (value < Integer.MIN_VALUE || value > Integer.MAX_VALUE)) {
                    throw RowRejected.validation(column.name() + " 超出 INT 范围");
                }
                if (column.type() == ColumnType.SMALLINT && (value < Short.MIN_VALUE || value > Short.MAX_VALUE)) {
                    throw RowRejected.validation(column.name() + " 超出 SMALLINT 范围");
                }
                yield value;
            }
            case INSTANT -> {
                if (!node.isTextual()) {
                    throw RowRejected.validation(column.name() + " 必须是 ISO-8601 时间字符串");
                }
                yield parseInstant(node.asText(), column.name());
            }
            case JSON -> {
                if (!node.isObject()) {
                    throw RowRejected.validation(column.name() + " 必须是 JSON 对象");
                }
                yield node.toString();
            }
        };
    }

    /** 校验「写入后的整行」：等价于数据库 CHECK 约束，但给出可读原因（毒丸不炸整批）。 */
    public void validateEffective(SyncTable table, Map<String, Object> row, boolean insert) {
        for (Column column : table.columns()) {
            if (insert && column.requiredOnInsert() && row.get(column.name()) == null) {
                throw RowRejected.validation("缺少必填字段 " + column.name());
            }
            if (column.notNull() && row.get(column.name()) == null) {
                throw RowRejected.validation(column.name() + " 不能为空");
            }
        }

        Boolean deleted = (Boolean) row.get("is_deleted");
        boolean isDeleted = deleted != null && deleted;
        if (isDeleted != (row.get("deleted_at") != null)) {
            throw RowRejected.validation("is_deleted 与 deleted_at 必须一致");
        }

        switch (table) {
            case BOOKS -> {
                // 无额外形状约束
            }
            case ACCOUNTS -> {
                String type = (String) row.get("account_type");
                if (type != null && !List.of("CASH", "DEBIT", "CREDIT", "EWALLET", "INVEST").contains(type)) {
                    throw RowRejected.validation("account_type 取值非法: " + type);
                }
                Long creditLimit = longOf(row.get("credit_limit"));
                if (creditLimit != null && (creditLimit <= 0 || creditLimit > MAX_AMOUNT)) {
                    throw RowRejected.validation("credit_limit 必须在 1 ~ " + MAX_AMOUNT + " 之间");
                }
                Integer repaymentDay = intOf(row.get("repayment_day"));
                if (repaymentDay != null && (repaymentDay < 1 || repaymentDay > 31)) {
                    throw RowRejected.validation("repayment_day 必须在 1 ~ 31 之间");
                }
                if ((creditLimit != null || repaymentDay != null) && !"CREDIT".equals(type)) {
                    throw RowRejected.validation("credit_limit / repayment_day 仅 CREDIT 账户可设置");
                }
            }
            case CATEGORIES -> {
                Integer txType = intOf(row.get("tx_type"));
                if (txType != null && txType != 1 && txType != 2) {
                    throw RowRejected.validation("categories.tx_type 只能是 1 或 2");
                }
                UUID parent = (UUID) row.get("parent_id");
                UUID id = (UUID) row.get("id");
                if (parent != null && parent.equals(id)) {
                    throw RowRejected.validation("parent_id 不能指向自身");
                }
            }
            case TRANSACTIONS -> {
                Integer txType = intOf(row.get("tx_type"));
                UUID accountId = (UUID) row.get("account_id");
                UUID toAccountId = (UUID) row.get("to_account_id");
                UUID categoryId = (UUID) row.get("category_id");
                if (txType != null) {
                    if (txType != 1 && txType != 2 && txType != 3) {
                        throw RowRejected.validation("tx_type 只能是 1 / 2 / 3");
                    }
                    if (txType == 3) {
                        if (toAccountId == null || accountId == null || toAccountId.equals(accountId)) {
                            throw RowRejected.validation("转账必须指定不同的转出 / 转入账户");
                        }
                        if (categoryId != null) {
                            throw RowRejected.validation("转账不能带 category_id");
                        }
                    } else if (toAccountId != null || row.get("to_amount") != null) {
                        throw RowRejected.validation("收支不能带 to_account_id / to_amount");
                    }
                }
                checkAmount(row.get("amount"), "amount");
                checkAmount(row.get("to_amount"), "to_amount");
                Integer tz = intOf(row.get("tz_offset_min"));
                if (tz != null && (tz < -720 || tz > 840)) {
                    throw RowRejected.validation("tz_offset_min 必须在 -720 ~ 840 之间");
                }
            }
        }
    }

    private static void checkAmount(Object value, String field) {
        if (value == null) {
            return;
        }
        long amount = ((Number) value).longValue();
        if (amount < 0 || amount > MAX_AMOUNT) {
            throw RowRejected.validation(field + " 必须在 0 ~ " + MAX_AMOUNT + " 之间");
        }
    }

    private static Integer intOf(Object value) {
        return value == null ? null : ((Number) value).intValue();
    }

    private static Long longOf(Object value) {
        return value == null ? null : ((Number) value).longValue();
    }

    // ---------------------------------------------------------------- 读取侧

    /** JDBC 返回值 → 可直接序列化的 JSON 友好值。 */
    public Object normalize(Object value) {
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
        // jsonb 列在查询里一律 ::text 取出；这里只兜底驱动返回的 PGobject（不直接依赖驱动类）
        if ("PGobject".equals(value.getClass().getSimpleName())) {
            String text = value.toString();
            if (text.startsWith("{")) {
                try {
                    return mapper.readTree(text);
                } catch (Exception e) {
                    return text;
                }
            }
            return text;
        }
        return value;
    }

    /** 从数据库行里取出业务列（可写列），值已归一化。 */
    public Map<String, Object> businessFields(SyncTable table, Map<String, Object> dbRow) {
        Map<String, Object> fields = new LinkedHashMap<>();
        for (Column column : table.columns()) {
            fields.put(column.name(), normalize(dbRow.get(column.name())));
        }
        return fields;
    }

    // ---------------------------------------------------------------- 规范化哈希

    /**
     * 规范化 JSON（键有序、数字去尾零），用于批次幂等的 request_hash。
     * 重试批次逐字节相同时哈希必然相同；键顺序不同也不会误判成「同 ID 不同内容」。
     */
    public String canonical(JsonNode node) {
        StringBuilder sb = new StringBuilder();
        writeCanonical(node, sb);
        return sb.toString();
    }

    private void writeCanonical(JsonNode node, StringBuilder sb) {
        if (node == null || node.isNull()) {
            sb.append("null");
        } else if (node.isObject()) {
            Map<String, JsonNode> sorted = new TreeMap<>();
            Iterator<Map.Entry<String, JsonNode>> it = node.fields();
            while (it.hasNext()) {
                Map.Entry<String, JsonNode> e = it.next();
                sorted.put(e.getKey(), e.getValue());
            }
            sb.append('{');
            boolean first = true;
            for (Map.Entry<String, JsonNode> e : sorted.entrySet()) {
                if (!first) {
                    sb.append(',');
                }
                first = false;
                sb.append(quote(e.getKey())).append(':');
                writeCanonical(e.getValue(), sb);
            }
            sb.append('}');
        } else if (node.isArray()) {
            sb.append('[');
            ArrayNode array = (ArrayNode) node;
            for (int i = 0; i < array.size(); i++) {
                if (i > 0) {
                    sb.append(',');
                }
                writeCanonical(array.get(i), sb);
            }
            sb.append(']');
        } else if (node.isNumber()) {
            BigDecimal decimal = node.decimalValue().stripTrailingZeros();
            sb.append(decimal.toPlainString());
        } else if (node.isBoolean()) {
            sb.append(node.asBoolean());
        } else {
            sb.append(quote(node.asText()));
        }
    }

    private String quote(String value) {
        try {
            return mapper.writeValueAsString(value);
        } catch (Exception e) {
            throw new IllegalStateException("字符串转义失败", e);
        }
    }

    // ---------------------------------------------------------------- 工具

    public static Instant parseInstant(String text, String field) {
        try {
            return Instant.parse(text);
        } catch (DateTimeParseException e) {
            try {
                return OffsetDateTime.parse(text).toInstant();
            } catch (DateTimeParseException ex) {
                throw RowRejected.validation(field + " 不是合法 ISO-8601 时间");
            }
        }
    }

    /**
     * 快照文件里的行值 → JDBC 参数（还原阶段 1 读出的 JSON 行）。
     * 时间统一转成 OffsetDateTime：pgjdbc 不接受 java.time.Instant 作为 timestamptz 参数。
     */
    public Object fromDocument(Column column, Object value) {
        if (value == null) {
            return null;
        }
        return switch (column.type()) {
            case STRING -> value.toString();
            case UUID -> value instanceof UUID uuid ? uuid : UUID.fromString(value.toString());
            case BOOLEAN -> value instanceof Boolean b ? b : Boolean.parseBoolean(value.toString());
            case INT, SMALLINT, BIGINT -> ((Number) value).longValue();
            case INSTANT -> {
                Instant instant = value instanceof Instant i ? i : parseInstant(value.toString(), column.name());
                yield OffsetDateTime.ofInstant(instant, ZoneOffset.UTC);
            }
            case JSON -> {
                if (value instanceof String s) {
                    yield s;
                }
                try {
                    yield mapper.writeValueAsString(value);
                } catch (Exception e) {
                    throw new IllegalStateException("JSON 列序列化失败: " + column.name(), e);
                }
            }
        };
    }

    /** 还原时校验未知列，忽略快照里多出来的列（向前兼容）。 */
    public static List<String> knownColumns(SyncTable table) {
        List<String> names = new ArrayList<>();
        for (Column column : table.columns()) {
            names.add(column.name());
        }
        return names;
    }

    public ObjectNode emptyObject() {
        return mapper.createObjectNode();
    }
}
