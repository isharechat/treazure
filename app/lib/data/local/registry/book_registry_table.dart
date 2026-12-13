import 'package:drift/drift.dart';

/// 账本目录：账本 → 文件 / 角色 / 成员状态 / 本地偏好。
///
/// 纯本地表，不参与同步、不进快照；丢失可从文件名扫描 + `GET /api/v1/books` 重建。
/// **目录不是唯一真相，服务端才是。**
@DataClassName('BookEntry')
class BookRegistry extends Table {
  TextColumn get bookId => text()();

  /// 对应 sqlite 文件名。
  TextColumn get fileName => text()();

  /// 账本名快照，仅列表展示。
  TextColumn get displayName => text()();

  TextColumn get currency => text().withDefault(const Constant('CNY'))();

  /// OWNER / EDITOR。
  TextColumn get role => text()();

  /// INVITED / ACTIVE / LEFT / REMOVED。
  TextColumn get membershipStatus => text()();

  BoolColumn get readOnly => boolean().withDefault(const Constant(false))();
  IntColumn get memberCount => integer().withDefault(const Constant(1))();
  IntColumn get removedAtMs => integer().nullable()();
  TextColumn get removedByName => text().nullable()();
  IntColumn get membershipUpdatedAtMs => integer()();

  /// 纯本地偏好：默认账本不上传（服务端已移除 `books.is_default`）。
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  /// 列表角标缓存（OPEN 冲突数），可随时从账本库重算。
  IntColumn get openConflictCount => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {bookId};
}
