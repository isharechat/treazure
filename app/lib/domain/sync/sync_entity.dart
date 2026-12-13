/// 参与同步的实体白名单。纯 Dart。
///
/// **表名只能来自这里**：数据层拼 SQL 时用 [SyncEntity.wireName]，
/// 绝不允许把外部输入（服务端返回的 `table` 字段）直接拼进语句。
library;

/// 同步实体。顺序即**拓扑顺序**：`books → accounts → categories → transactions`。
enum SyncEntity {
  books('books', 0),
  accounts('accounts', 1),
  categories('categories', 2),
  transactions('transactions', 3);

  const SyncEntity(this.wireName, this.order);

  /// 服务端与本地表名（白名单）。
  final String wireName;

  /// 拓扑序号，越小越先处理。
  final int order;

  /// 拓扑顺序列表。
  static const List<SyncEntity> topological = [
    books,
    accounts,
    categories,
    transactions,
  ];

  /// 账本骨架：仅 OWNER 可写（服务端逐行 `REJECTED / FORBIDDEN_ENTITY`）。
  bool get isSkeleton => this != SyncEntity.transactions;

  /// 按白名单解析表名；未知表名抛 [FormatException]（服务端返回了未知实体）。
  static SyncEntity fromWire(String name) {
    for (final entity in values) {
      if (entity.wireName == name) return entity;
    }
    throw FormatException('未知的同步实体：$name');
  }

  /// [key] 形如 `transactions:<id>`，用于 `revMap`。
  static String revMapKey(SyncEntity entity, String rowId) =>
      '${entity.wireName}:$rowId';
}

/// `revMap` 的键：`{"transactions:<id>": localRev, ...}`。
String revMapKeyOf(SyncEntity entity, String rowId) =>
    SyncEntity.revMapKey(entity, rowId);
