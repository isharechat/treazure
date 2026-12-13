import 'package:drift/drift.dart';

import 'accounts_table.dart';
import 'books_table.dart';
import 'categories_table.dart';
import 'sync_mixin.dart';

/// 账单流水。金额一律整数（ISO 4217 最小货币单位），禁止 `double`。
@DataClassName('LedgerTransaction')
@TableIndex.sql(
  'CREATE INDEX idx_tx_pending ON transactions (sync_status) '
  'WHERE sync_status <> 0',
)
@TableIndex(name: 'idx_tx_book_time', columns: {#bookId, #isDeleted, #occurredAtMs})
@TableIndex(name: 'idx_tx_account', columns: {#accountId})
@TableIndex(name: 'idx_tx_to_account', columns: {#toAccountId})
@TableIndex(name: 'idx_tx_category', columns: {#categoryId})
class Transactions extends Table with SyncableTable {
  TextColumn get bookId => text().references(Books, #id)();
  TextColumn get accountId => text().references(Accounts, #id)();

  @ReferenceName('toAccountTransactions')
  TextColumn get toAccountId => text().nullable().references(Accounts, #id)();
  TextColumn get categoryId =>
      text().nullable().references(Categories, #id)();

  /// 1: 支出, 2: 收入, 3: 转账。
  IntColumn get txType => integer()();

  /// 最小货币单位，非负。
  IntColumn get amount => integer()();

  /// 跨币种转账的转入金额；同币种为 NULL（等同 `amount`）。
  IntColumn get toAmount => integer().nullable()();

  IntColumn get occurredAtMs => integer()();
  IntColumn get tzOffsetMin => integer().nullable()();
  TextColumn get note => text().nullable()();

  /// 未知键必须原样保留（小票 / 导入来源 / AI 标签等 v2 预留键位）。
  TextColumn get metadataJson => text().withDefault(const Constant('{}'))();
}
