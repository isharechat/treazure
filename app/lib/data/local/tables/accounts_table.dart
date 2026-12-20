import 'package:drift/drift.dart';

import 'books_table.dart';
import 'sync_mixin.dart';

/// 账户：只同步期初余额，实时余额由 `LocalAccountBalances` 本地派生。
@DataClassName('Account')
@TableIndex.sql(
  'CREATE INDEX idx_accounts_pending ON accounts (sync_status) '
  'WHERE sync_status <> 0',
)
class Accounts extends Table with SyncableTable {
  TextColumn get bookId => text().references(Books, #id)();
  TextColumn get name => text()();

  /// CASH / DEBIT / CREDIT / EWALLET / INVEST。
  TextColumn get accountType => text()();

  TextColumn get currency => text().withDefault(const Constant('CNY'))();

  /// 最小货币单位，可为负（如信用卡初始欠款）。
  IntColumn get initialBalance => integer().withDefault(const Constant(0))();

  /// 信用卡额度（最小货币单位，可空；仅 CREDIT 有意义）。
  IntColumn get creditLimit => integer().nullable()();

  /// 信用卡每月还款日（1–31；仅 CREDIT 有意义）。
  IntColumn get repaymentDay => integer().nullable()();

  BoolColumn get includeInNet => boolean().withDefault(const Constant(true))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

/// 纯本地派生缓存表（不混入 `SyncableTable`，永不上传，可随时全量重建）。
@DataClassName('LocalAccountBalance')
class LocalAccountBalances extends Table {
  TextColumn get accountId =>
      text().references(Accounts, #id, onDelete: KeyAction.cascade)();
  IntColumn get computedBalance => integer().withDefault(const Constant(0))();
  IntColumn get recalculatedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {accountId};
}
