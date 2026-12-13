package com.isharechat.treazure.server.sync;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

/**
 * 业务行读写与下发形状。
 *
 * 下发行快照（Pull / Snapshot）必须带归属昵称（02 §4）：created_by / updated_by 及其 display_name，
 * 客户端不得降级为「其他成员」。冲突的 server_row 是扁平对象（含 version / updated_by / 昵称）。
 */
@Component
public class SyncRows {

    private final JdbcTemplate jdbc;
    private final SyncRowCodec codec;

    public SyncRows(JdbcTemplate jdbc, SyncRowCodec codec) {
        this.jdbc = jdbc;
        this.codec = codec;
    }

    /** 读取单行（含服务端管理列），不存在返回 null。 */
    public Map<String, Object> load(SyncTable table, UUID bookId, UUID rowId) {
        String sql = "SELECT " + table.businessSelectList()
                + ", version, sync_seq, server_updated_at, last_device_id, created_by, updated_by"
                + " FROM " + table.tableName() + " WHERE " + table.keyPredicate(null);
        Object[] args = table == SyncTable.BOOKS ? new Object[]{rowId} : new Object[]{bookId, rowId};
        List<Map<String, Object>> rows = jdbc.queryForList(sql, args);
        return rows.isEmpty() ? null : rows.getFirst();
    }

    /** 带归属昵称的单行（冲突 server_row 用）。 */
    public Map<String, Object> loadWithActors(SyncTable table, UUID bookId, UUID rowId) {
        String sql = selectWithActors(table) + " WHERE " + table.keyPredicate("t");
        Object[] args = table == SyncTable.BOOKS ? new Object[]{rowId} : new Object[]{bookId, rowId};
        List<Map<String, Object>> rows = jdbc.queryForList(sql, args);
        return rows.isEmpty() ? null : rows.getFirst();
    }

    /** SELECT 片段：业务列 + 服务端管理列 + 归属昵称（LEFT JOIN users，注销用户昵称为 null）。 */
    public String selectWithActors(SyncTable table) {
        return "SELECT t.id, t.version, t.sync_seq, t.server_updated_at, t.last_device_id,"
                + " t.created_by, cu.display_name AS created_by_display_name,"
                + " t.updated_by, uu.display_name AS updated_by_display_name,"
                + " " + prefixedBusinessColumns(table)
                + " FROM " + table.tableName() + " t"
                + " LEFT JOIN users cu ON cu.id = t.created_by"
                + " LEFT JOIN users uu ON uu.id = t.updated_by";
    }

    private String prefixedBusinessColumns(SyncTable table) {
        StringBuilder sb = new StringBuilder();
        for (SyncTable.Column c : table.columns()) {
            if (sb.length() > 0) {
                sb.append(", ");
            }
            sb.append(c.type() == SyncTable.ColumnType.JSON
                    ? "t." + c.name() + "::text AS " + c.name()
                    : "t." + c.name());
        }
        return sb.toString();
    }

    /** Pull / Snapshot 的行形状：table / id / version / sync_seq / fields / 归属。 */
    public Map<String, Object> toSyncRow(SyncTable table, Map<String, Object> db) {
        Map<String, Object> row = new LinkedHashMap<>();
        row.put("table", table.tableName());
        row.put("id", codec.normalize(db.get("id")));
        row.put("version", db.get("version"));
        row.put("sync_seq", db.get("sync_seq"));
        row.put("fields", codec.businessFields(table, db));
        row.put("created_by", codec.normalize(db.get("created_by")));
        row.put("created_by_display_name", db.get("created_by_display_name"));
        row.put("updated_by", codec.normalize(db.get("updated_by")));
        row.put("updated_by_display_name", db.get("updated_by_display_name"));
        return row;
    }

    /** 冲突 server_row：扁平对象，含 version / updated_by / 昵称（02 §3）。 */
    public Map<String, Object> toServerRow(SyncTable table, Map<String, Object> db) {
        Map<String, Object> row = new LinkedHashMap<>(codec.businessFields(table, db));
        row.put("id", codec.normalize(db.get("id")));
        row.put("version", db.get("version"));
        row.put("sync_seq", db.get("sync_seq"));
        row.put("server_updated_at", codec.normalize(db.get("server_updated_at")));
        row.put("last_device_id", db.get("last_device_id"));
        row.put("created_by", codec.normalize(db.get("created_by")));
        row.put("created_by_display_name", db.get("created_by_display_name"));
        row.put("updated_by", codec.normalize(db.get("updated_by")));
        row.put("updated_by_display_name", db.get("updated_by_display_name"));
        return row;
    }
}
