import 'package:drift/drift.dart';

import 'native_connection.dart';

/// 只读副本连接（成员退出 / 被移除后的定格快照）。
///
/// 三层保险：连接级 `PRAGMA query_only = ON`（真只读）+ 目录 `readOnly = true`
/// + DAO 角色断言。只读副本**不迁移、不备份**，只按其现有 schema 打开。
///
/// 副本 = 退出那一刻**已同步成功**的账本状态；不再对该账本发 Push / Pull。
QueryExecutor openReadOnlyBookDatabase(String userId, String bookId) =>
    openBookDatabase(userId, bookId, readOnly: true);

/// 还原预览库连接：临时、只读、取消即删。
QueryExecutor openRestorePreviewDatabase(String userId, String bookId) {
  return LazyDatabase(() async {
    final file = await previewDatabaseFile(userId, bookId);
    return openReadOnlyDatabaseFile(file);
  });
}
