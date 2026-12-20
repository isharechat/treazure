/// 本地行 ↔ 服务端 `fields` 的字段映射。纯 Dart（数据层）。
///
/// 规则：
/// - **上传只含同步字段**：`sync_status` / `local_rev` / `missing_parent_attempts`
///   与归属列（`created_by*` / `updated_by*` / `last_device_id`）永不上传。
/// - **下载按字段存在性**：只有 `fields` 中出现的键才会被写入，缺失的键保持本地原值
///   （新旧版本客户端共存时，防止旧设备把新字段抹成 NULL）。
/// - 金额、时间一律整数 / UTC 毫秒；时间在 wire 上是 ISO-8601 字符串。
library;

import 'dart:convert';

import '../../domain/sync/sync_entity.dart';

/// 字段值类型。
enum SyncFieldKind {
  text,
  integer,
  boolean,

  /// 本地 UTC 毫秒整数 ↔ wire ISO-8601 字符串。
  timestampMs,

  /// 本地 JSON 文本 ↔ wire JSON 对象（`transactions.metadata`）。
  jsonObject,
}

/// 一个同步字段：本地列名 ↔ wire 字段名。
class SyncField {
  const SyncField(this.localColumn, this.wireField, this.kind);

  final String localColumn;
  final String wireField;
  final SyncFieldKind kind;
}

/// 一个实体的同步字段清单。
class SyncEntitySchema {
  const SyncEntitySchema(this.entity, this.fields);

  final SyncEntity entity;
  final List<SyncField> fields;

  /// 客户端专用元数据列（永不上传）。
  static const List<String> metaColumns = [
    'id',
    'version',
    'sync_status',
    'local_rev',
    'missing_parent_attempts',
  ];

  /// 归属列：服务端写入，客户端只读不上传。
  static const List<String> ownershipColumns = [
    'created_by',
    'created_by_name',
    'updated_by',
    'updated_by_name',
    'last_device_id',
  ];

  List<String> get syncLocalColumns => [
    for (final field in fields) field.localColumn,
  ];

  List<String> get syncWireFields => [
    for (final field in fields) field.wireField,
  ];

  /// 插入一整行需要的全部列。
  List<String> get insertColumns => [
    ...metaColumns,
    ...ownershipColumns,
    ...syncLocalColumns,
  ];
}

/// 四张业务表的同步字段清单。
const Map<SyncEntity, SyncEntitySchema> kSyncSchemas = {
  SyncEntity.books: SyncEntitySchema(SyncEntity.books, [
    SyncField('name', 'name', SyncFieldKind.text),
    SyncField('currency', 'currency', SyncFieldKind.text),
    SyncField('icon', 'icon', SyncFieldKind.text),
    SyncField('sort_order', 'sort_order', SyncFieldKind.integer),
    SyncField('is_deleted', 'is_deleted', SyncFieldKind.boolean),
    SyncField('deleted_at_ms', 'deleted_at', SyncFieldKind.timestampMs),
    SyncField('created_at_ms', 'created_at', SyncFieldKind.timestampMs),
    SyncField('updated_at_ms', 'updated_at', SyncFieldKind.timestampMs),
  ]),
  SyncEntity.accounts: SyncEntitySchema(SyncEntity.accounts, [
    SyncField('book_id', 'book_id', SyncFieldKind.text),
    SyncField('name', 'name', SyncFieldKind.text),
    SyncField('account_type', 'account_type', SyncFieldKind.text),
    SyncField('currency', 'currency', SyncFieldKind.text),
    SyncField('initial_balance', 'initial_balance', SyncFieldKind.integer),
    SyncField('credit_limit', 'credit_limit', SyncFieldKind.integer),
    SyncField('repayment_day', 'repayment_day', SyncFieldKind.integer),
    SyncField('include_in_net', 'include_in_net', SyncFieldKind.boolean),
    SyncField('sort_order', 'sort_order', SyncFieldKind.integer),
    SyncField('is_deleted', 'is_deleted', SyncFieldKind.boolean),
    SyncField('deleted_at_ms', 'deleted_at', SyncFieldKind.timestampMs),
    SyncField('created_at_ms', 'created_at', SyncFieldKind.timestampMs),
    SyncField('updated_at_ms', 'updated_at', SyncFieldKind.timestampMs),
  ]),
  SyncEntity.categories: SyncEntitySchema(SyncEntity.categories, [
    SyncField('book_id', 'book_id', SyncFieldKind.text),
    SyncField('parent_id', 'parent_id', SyncFieldKind.text),
    SyncField('name', 'name', SyncFieldKind.text),
    SyncField('tx_type', 'tx_type', SyncFieldKind.integer),
    SyncField('icon', 'icon', SyncFieldKind.text),
    SyncField('color_hex', 'color_hex', SyncFieldKind.text),
    SyncField('sort_order', 'sort_order', SyncFieldKind.integer),
    SyncField('is_deleted', 'is_deleted', SyncFieldKind.boolean),
    SyncField('deleted_at_ms', 'deleted_at', SyncFieldKind.timestampMs),
    SyncField('created_at_ms', 'created_at', SyncFieldKind.timestampMs),
    SyncField('updated_at_ms', 'updated_at', SyncFieldKind.timestampMs),
  ]),
  SyncEntity.transactions: SyncEntitySchema(SyncEntity.transactions, [
    SyncField('book_id', 'book_id', SyncFieldKind.text),
    SyncField('account_id', 'account_id', SyncFieldKind.text),
    SyncField('to_account_id', 'to_account_id', SyncFieldKind.text),
    SyncField('category_id', 'category_id', SyncFieldKind.text),
    SyncField('tx_type', 'tx_type', SyncFieldKind.integer),
    SyncField('amount', 'amount', SyncFieldKind.integer),
    SyncField('to_amount', 'to_amount', SyncFieldKind.integer),
    SyncField('occurred_at_ms', 'occurred_at', SyncFieldKind.timestampMs),
    SyncField('tz_offset_min', 'tz_offset_min', SyncFieldKind.integer),
    SyncField('note', 'note', SyncFieldKind.text),
    SyncField('metadata_json', 'metadata', SyncFieldKind.jsonObject),
    SyncField('is_deleted', 'is_deleted', SyncFieldKind.boolean),
    SyncField('deleted_at_ms', 'deleted_at', SyncFieldKind.timestampMs),
    SyncField('created_at_ms', 'created_at', SyncFieldKind.timestampMs),
    SyncField('updated_at_ms', 'updated_at', SyncFieldKind.timestampMs),
  ]),
};

/// 字段编解码与比较。
class SyncRowCodec {
  const SyncRowCodec._();

  static SyncEntitySchema schemaOf(SyncEntity entity) => kSyncSchemas[entity]!;

  /// 本地行（列名 → 值）→ 上传用的 `fields`。
  static Map<String, Object?> toWireFields(
    SyncEntity entity,
    Map<String, Object?> localRow,
  ) {
    final result = <String, Object?>{};
    for (final field in schemaOf(entity).fields) {
      result[field.wireField] = _encode(field, localRow[field.localColumn]);
    }
    return result;
  }

  /// wire `fields`（或 `server_row`）→ 本地列值，**只含 wire 中出现的键**。
  static Map<String, Object?> toLocalValues(
    SyncEntity entity,
    Map<String, Object?> wire,
  ) {
    final result = <String, Object?>{};
    for (final field in schemaOf(entity).fields) {
      if (!wire.containsKey(field.wireField)) continue;
      result[field.localColumn] = _decode(field, wire[field.wireField]);
    }
    return result;
  }

  /// 两个来源在**全部同步字段**上是否完全相同（缺失的 wire 键按 null 参与比较）。
  ///
  /// 用于「种子冲突自动收敛」：内容一致时不开工单。
  static bool sameSyncFields(
    SyncEntity entity,
    Map<String, Object?> localRow,
    Map<String, Object?> wireRow,
  ) {
    for (final field in schemaOf(entity).fields) {
      final local = _canonical(field, localRow[field.localColumn]);
      final remote = _canonical(
        field,
        _decode(field, wireRow[field.wireField]),
      );
      if (local != remote) return false;
    }
    return true;
  }

  /// 差异字段名（wire 口径），供 UI 只展示差异。
  static List<String> diffWireFields(
    SyncEntity entity,
    Map<String, Object?> localRow,
    Map<String, Object?> wireRow,
  ) {
    final diff = <String>[];
    for (final field in schemaOf(entity).fields) {
      final local = _canonical(field, localRow[field.localColumn]);
      final remote = _canonical(
        field,
        _decode(field, wireRow[field.wireField]),
      );
      if (local != remote) diff.add(field.wireField);
    }
    return diff;
  }

  // ------------------------------------------------------------------
  // 值转换
  // ------------------------------------------------------------------

  static Object? _encode(SyncField field, Object? local) {
    switch (field.kind) {
      case SyncFieldKind.text:
      case SyncFieldKind.integer:
        return local;
      case SyncFieldKind.boolean:
        if (local == null) return null;
        // 裸 SELECT 返回的是 0/1 整数，统一成 wire 上的布尔值。
        return local is bool ? local : (local as num) != 0;
      case SyncFieldKind.timestampMs:
        if (local == null) return null;
        final ms = _asInt(local, field);
        return DateTime.fromMillisecondsSinceEpoch(
          ms,
          isUtc: true,
        ).toIso8601String();
      case SyncFieldKind.jsonObject:
        final text = local as String?;
        if (text == null || text.isEmpty) return <String, Object?>{};
        final decoded = jsonDecode(text);
        if (decoded is! Map) {
          throw FormatException('${field.localColumn} 必须是 JSON 对象');
        }
        return decoded;
    }
  }

  static Object? _decode(SyncField field, Object? wire) {
    switch (field.kind) {
      case SyncFieldKind.text:
        if (wire == null) return null;
        if (wire is String) return wire;
        throw FormatException(
          '${field.wireField} 必须是字符串，实际 ${wire.runtimeType}',
        );
      case SyncFieldKind.integer:
        if (wire == null) return null;
        return _asInt(wire, field);
      case SyncFieldKind.boolean:
        if (wire == null) return null;
        if (wire is bool) return wire;
        if (wire is num) return wire != 0;
        throw FormatException('${field.wireField} 必须是布尔值');
      case SyncFieldKind.timestampMs:
        if (wire == null) return null;
        if (wire is int) return wire;
        if (wire is String) {
          return DateTime.parse(wire).toUtc().millisecondsSinceEpoch;
        }
        throw FormatException('${field.wireField} 必须是 ISO-8601 时间或整数毫秒');
      case SyncFieldKind.jsonObject:
        if (wire == null) return '{}';
        if (wire is String) return wire;
        if (wire is Map) return jsonEncode(wire);
        throw FormatException('${field.wireField} 必须是 JSON 对象');
    }
  }

  /// 比较用的规范值：布尔归一为 bool，JSON 归一为字符串。
  static Object? _canonical(SyncField field, Object? value) {
    if (value == null) return null;
    switch (field.kind) {
      case SyncFieldKind.boolean:
        return value is bool ? value : (value as int) != 0;
      case SyncFieldKind.integer:
      case SyncFieldKind.timestampMs:
        if (value is int) return value;
        throw FormatException(
          '${field.wireField} 禁止浮点值，实际 ${value.runtimeType}',
        );
      case SyncFieldKind.jsonObject:
        if (value is String) {
          final decoded = jsonDecode(value);
          return jsonEncode(decoded);
        }
        return jsonEncode(value);
      case SyncFieldKind.text:
        return value;
    }
  }

  static int _asInt(Object value, SyncField field) {
    if (value is int) return value;
    if (value is String) return int.parse(value);
    throw FormatException(
      '${field.wireField} 必须是整数（禁止 double），实际 ${value.runtimeType}',
    );
  }
}
