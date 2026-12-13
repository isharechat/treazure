import 'package:drift/drift.dart';

import 'sync_mixin.dart';

/// 每个账本文件中只有一行（文件 = 账本）。
///
/// `is_default` 已移出同步字段：默认账本是「每人 / 每设备」的本地偏好，
/// 改由目录库 `book_registry.is_default` 承载。
@DataClassName('Book')
@TableIndex.sql(
  'CREATE INDEX idx_books_pending ON books (sync_status) '
  'WHERE sync_status <> 0',
)
class Books extends Table with SyncableTable {
  TextColumn get name => text()();
  TextColumn get currency => text().withDefault(const Constant('CNY'))();
  TextColumn get icon => text().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}
