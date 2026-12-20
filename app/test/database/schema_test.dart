import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treazure/data/local/app_database.dart';
import 'package:treazure/data/local/registry_database.dart';

/// 账本库与目录库的表定义、约束与索引。
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Future<List<String>> tableNames(GeneratedDatabase database) async {
    final rows = await database
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' "
          "AND name NOT LIKE 'sqlite_%' ORDER BY name",
        )
        .get();
    return rows.map((r) => r.read<String>('name')).toList();
  }

  Future<String> createSql(GeneratedDatabase database, String name) async {
    final row = await database
        .customSelect(
          "SELECT sql FROM sqlite_master WHERE name = ?",
          variables: [Variable.withString(name)],
        )
        .getSingle();
    return row.read<String>('sql');
  }

  test('账本库建出全部 9 张表', () async {
    expect(await tableNames(db), [
      'accounts',
      'books',
      'categories',
      'local_account_balances',
      'sync_conflicts',
      'sync_inbox',
      'sync_outbox',
      'sync_states',
      'transactions',
    ]);
  });

  test('books 表不含 is_default（默认账本改由目录库本地偏好承载）', () async {
    final columns = await db
        .customSelect('PRAGMA table_info(books)')
        .get();
    final names = columns.map((r) => r.read<String>('name')).toSet();
    expect(names, isNot(contains('is_default')));
    expect(names, containsAll(['id', 'version', 'sync_status', 'local_rev']));
  });

  test('业务表带归属列，且由服务端写入（客户端只读不上传）', () async {
    for (final table in ['books', 'accounts', 'categories', 'transactions']) {
      final columns = await db.customSelect('PRAGMA table_info($table)').get();
      final names = columns.map((r) => r.read<String>('name')).toSet();
      expect(
        names,
        containsAll([
          'created_by',
          'created_by_name',
          'updated_by',
          'updated_by_name',
          'last_device_id',
        ]),
        reason: '$table 缺少归属列',
      );
    }
  });

  test('sync_conflicts 取代已删除的 sync_conflict_logs', () async {
    final names = await tableNames(db);
    expect(names, contains('sync_conflicts'));
    expect(names, isNot(contains('sync_conflict_logs')));

    final columns = await db
        .customSelect('PRAGMA table_info(sync_conflicts)')
        .get();
    final columnNames = columns.map((r) => r.read<String>('name')).toSet();
    // GONE 冲突服务端不留记录，server_conflict_id 必须可空
    final serverConflictId = columns.firstWhere(
      (r) => r.read<String>('name') == 'server_conflict_id',
    );
    expect(serverConflictId.read<int>('notnull'), 0);
    expect(columnNames, containsAll(['local_row_json', 'server_row_json']));
  });

  test('同步表不使用 withLength：建表语句不含长度 CHECK', () async {
    for (final table in [
      'books',
      'accounts',
      'categories',
      'transactions',
      'sync_states',
      'sync_outbox',
      'sync_inbox',
      'sync_conflicts',
    ]) {
      final sql = (await createSql(db, table)).toLowerCase();
      expect(
        sql,
        isNot(contains('length(')),
        reason: '$table 使用了长度校验，会导致 Pull Apply 永久卡死',
      );
    }
  });

  test('金额列是整数列（禁用 double）', () async {
    final columns = await db
        .customSelect('PRAGMA table_info(transactions)')
        .get();
    for (final name in ['amount', 'to_amount']) {
      final column = columns.firstWhere((r) => r.read<String>('name') == name);
      expect(column.read<String>('type'), 'INTEGER');
    }
  });

  test('账本库索引齐备（含 OPEN 冲突部分索引）', () async {
    final rows = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'index' "
          "AND name NOT LIKE 'sqlite_%'",
        )
        .get();
    final names = rows.map((r) => r.read<String>('name')).toSet();
    expect(
      names,
      containsAll([
        'idx_books_pending',
        'idx_accounts_pending',
        'idx_categories_pending',
        'idx_tx_pending',
        'idx_tx_book_time',
        'idx_tx_account',
        'idx_tx_to_account',
        'idx_tx_category',
        'idx_conflicts_open',
        'idx_conflicts_row',
      ]),
    );
  });

  test('目录库独立 schemaVersion，含 book_registry 与 account_auth_states', () async {
    final registry = RegistryDatabase(NativeDatabase.memory());
    addTearDown(registry.close);

    expect(registry.schemaVersion, 2);
    expect(AppDatabase.latestSchemaVersion, 4);
    expect(
      await tableNames(registry),
      unorderedEquals(['book_registry', 'account_auth_states']),
    );

    final columns = await registry
        .customSelect('PRAGMA table_info(book_registry)')
        .get();
    final names = columns.map((r) => r.read<String>('name')).toSet();
    expect(
      names,
      containsAll([
        'book_id',
        'file_name',
        'role',
        'membership_status',
        'read_only',
        'is_default',
        'open_conflict_count',
      ]),
    );
  });

  test('v4 accounts 表包含可空信用卡额度与每月还款日', () async {
    final columns = await db.customSelect('PRAGMA table_info(accounts)').get();
    final byName = {
      for (final column in columns) column.read<String>('name'): column,
    };
    expect(byName.keys, containsAll(['credit_limit', 'repayment_day']));
    expect(byName['credit_limit']!.read<int>('notnull'), 0);
    expect(byName['repayment_day']!.read<int>('notnull'), 0);
  });

  test('onCreate 不写业务种子数据', () async {
    for (final table in ['books', 'accounts', 'categories', 'transactions']) {
      final row = await db
          .customSelect('SELECT COUNT(*) AS c FROM $table')
          .getSingle();
      expect(row.read<int>('c'), 0, reason: '$table 不应有种子数据');
    }
  });

  test('v1 快照已归档：两个库各一份', () {
    expect(
      File('drift_schemas/app_database/drift_schema_v1.json').existsSync(),
      isTrue,
    );
    expect(
      File('drift_schemas/registry_database/drift_schema_v1.json').existsSync(),
      isTrue,
    );
  });
}
