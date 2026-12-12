import 'package:drift/drift.dart';

import 'books_table.dart';
import 'sync_mixin.dart';

/// 分类（支持二级分类，层级深度由应用层限制为 2）。
@DataClassName('Category')
@TableIndex.sql(
  'CREATE INDEX idx_categories_pending ON categories (sync_status) '
  'WHERE sync_status <> 0',
)
class Categories extends Table with SyncableTable {
  TextColumn get bookId => text().references(Books, #id)();
  TextColumn get parentId => text().nullable().references(Categories, #id)();
  TextColumn get name => text()();

  /// 1: 支出, 2: 收入。
  IntColumn get txType => integer()();

  /// 图标存字符串键（表定义禁止引入 `package:flutter/...`）。
  TextColumn get icon => text()();

  /// 颜色存 hex 字符串。
  TextColumn get colorHex => text().nullable()();

  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}
