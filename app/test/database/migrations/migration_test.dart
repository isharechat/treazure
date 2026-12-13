import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as raw_sqlite;
import 'package:treazure/data/local/app_database.dart';
import 'package:treazure/data/local/connection/native_connection.dart';
import 'package:treazure/data/local/registry_database.dart';

import 'app_database/generated/schema.dart' as app_schema;
import 'app_database/generated/schema_v1.dart' as app_v1;
import 'registry_database/generated/schema.dart' as registry_schema;
import 'registry_database/generated/schema_v1.dart' as registry_v1;

/// 迁移矩阵基线：v1 快照与当前表定义一致，且 v1 数据逐行保留。
///
/// v1 是首个版本（绿地建表，不写兼容路径），因此这里没有 `fromXToY` 步骤；
/// 后续每次递增 `latestSchemaVersion` 都要在此追加对应版本的历史升级用例。
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('账本库', () {
    late SchemaVerifier verifier;

    setUpAll(() {
      verifier = SchemaVerifier(app_schema.GeneratedHelper());
    });

    test('所有历史版本都能升级到最新版本', () async {
      for (var from = 1; from < AppDatabase.latestSchemaVersion; from++) {
        final schema = await verifier.schemaAt(from);
        final db = AppDatabase(schema.newConnection());
        await verifier.migrateAndValidate(db, AppDatabase.latestSchemaVersion);
        await db.close();
      }
    });

    test('v1 数据保留：角色缓存 / 归属列 / OPEN 工单 / 离线账单 / 跨币种转账 / 二级分类', () async {
      final schema = await verifier.schemaAt(1);
      final oldDb = app_v1.DatabaseAtV1(schema.newConnection());
      await oldDb.customStatement('PRAGMA foreign_keys = ON;');

      await oldDb.customStatement(
        "INSERT INTO sync_states (book_id, user_id, device_id, role, "
        "membership_status) VALUES ('book-1', 'user-1', 'dev-1', 'EDITOR', "
        "'ACTIVE');",
      );
      await oldDb.customStatement(
        "INSERT INTO books (id, version, created_at_ms, updated_at_ms, name, "
        "created_by, updated_by) VALUES ('book-1', 3, 1, 2, '家庭账本', "
        "'user-1', 'user-2');",
      );
      await oldDb.customStatement(
        "INSERT INTO accounts (id, version, created_at_ms, updated_at_ms, "
        "book_id, name, account_type, currency, created_by, updated_by) VALUES "
        "('acc-1', 1, 1, 2, 'book-1', '现金', 'CASH', 'CNY', 'user-1', 'user-1');",
      );
      await oldDb.customStatement(
        "INSERT INTO accounts (id, version, created_at_ms, updated_at_ms, "
        "book_id, name, account_type, currency, created_by, updated_by) VALUES "
        "('acc-usd', 1, 1, 2, 'book-1', '美元卡', 'DEBIT', 'USD', 'user-1', 'user-1');",
      );
      await oldDb.customStatement(
        "INSERT INTO categories (id, version, created_at_ms, updated_at_ms, "
        "book_id, name, tx_type, icon) VALUES "
        "('cat-1', 1, 1, 2, 'book-1', '餐饮', 1, 'food');",
      );
      await oldDb.customStatement(
        "INSERT INTO categories (id, version, created_at_ms, updated_at_ms, "
        "book_id, parent_id, name, tx_type, icon) VALUES "
        "('cat-2', 1, 1, 2, 'book-1', 'cat-1', '午餐', 1, 'lunch');",
      );
      // PENDING 离线账单 + 跨币种转账 + 软删除行
      await oldDb.customStatement(
        "INSERT INTO transactions (id, version, created_at_ms, updated_at_ms, "
        "book_id, account_id, category_id, tx_type, amount, occurred_at_ms, "
        "sync_status, local_rev) VALUES ('tx-pending', 0, 1, 2, 'book-1', "
        "'acc-1', 'cat-2', 1, 1200, 10, 1, 1);",
      );
      await oldDb.customStatement(
        "INSERT INTO transactions (id, version, created_at_ms, updated_at_ms, "
        "book_id, account_id, to_account_id, tx_type, amount, "
        "to_amount, occurred_at_ms) "
        "VALUES ('tx-transfer', 2, 1, 2, 'book-1', 'acc-1', 'acc-usd', 3, "
        "72000, 10000, 11);",
      );
      // CONFLICT 冻结行
      await oldDb.customStatement(
        "INSERT INTO transactions (id, version, created_at_ms, updated_at_ms, "
        "book_id, account_id, tx_type, amount, occurred_at_ms, sync_status) "
        "VALUES ('tx-conflict', 1, 1, 2, 'book-1', 'acc-1', 2, 300, 12, 2);",
      );
      // 软删除行
      await oldDb.customStatement(
        "INSERT INTO transactions (id, version, created_at_ms, updated_at_ms, "
        "book_id, account_id, tx_type, amount, occurred_at_ms, is_deleted, "
        "deleted_at_ms) VALUES ('tx-deleted', 1, 1, 2, 'book-1', 'acc-1', 1, "
        "100, 13, 1, 99);",
      );
      // OPEN 工单（含 server_conflict_id 为空的 GONE 工单）
      await oldDb.customStatement(
        "INSERT INTO sync_conflicts (id, entity, row_id, kind, state, "
        "base_version, local_row_json, opened_at_ms, server_updated_at_ms) "
        "VALUES ('conf-1', 'transactions', 'tx-conflict', 'VERSION_MISMATCH', "
        "'OPEN', 1, '{}', 100, 100);",
      );
      await oldDb.customStatement(
        "INSERT INTO sync_conflicts (id, entity, row_id, kind, state, "
        "base_version, local_row_json, opened_at_ms, server_updated_at_ms) "
        "VALUES ('conf-gone', 'transactions', 'tx-gone', 'GONE', 'OPEN', 2, "
        "'{}', 101, 101);",
      );
      await oldDb.close();

      final db = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(db, AppDatabase.latestSchemaVersion);

      // 角色缓存不丢、不被重置为 OWNER
      final state = await db.select(db.syncStates).getSingle();
      expect(state.role, 'EDITOR');
      expect(state.membershipStatus, 'ACTIVE');

      // 归属列不被置空（服务端是唯一写入方）
      final book = await db.select(db.books).getSingle();
      expect(book.createdBy, 'user-1');
      expect(book.updatedBy, 'user-2');
      expect(book.version, 3);

      final categories = await db.select(db.categories).get();
      expect(categories, hasLength(2));
      final subCat = categories.firstWhere((c) => c.id == 'cat-2');
      expect(subCat.parentId, 'cat-1');

      final transactions = await db.select(db.transactions).get();
      expect(transactions, hasLength(4));
      final byId = {for (final t in transactions) t.id: t};

      expect(byId['tx-pending']!.syncStatus, 1);
      expect(byId['tx-pending']!.localRev, 1);
      expect(byId['tx-pending']!.version, 0);
      expect(byId['tx-pending']!.categoryId, 'cat-2');
      expect(byId['tx-transfer']!.txType, 3);
      expect(byId['tx-transfer']!.toAccountId, 'acc-usd');
      expect(byId['tx-transfer']!.amount, 72000);
      expect(byId['tx-transfer']!.toAmount, 10000);
      expect(byId['tx-conflict']!.syncStatus, 2);
      expect(byId['tx-deleted']!.isDeleted, isTrue);
      expect(byId['tx-deleted']!.deletedAtMs, 99);

      // 工单与业务行 sync_status = 2 的对应关系不被破坏
      final conflicts = await db.select(db.syncConflicts).get();
      expect(conflicts, hasLength(2));
      final gone = conflicts.firstWhere((c) => c.id == 'conf-gone');
      expect(gone.serverConflictId, isNull);
      expect(gone.kind, 'GONE');

      // 外键完整性
      final violations = await db.customSelect('PRAGMA foreign_key_check;').get();
      expect(violations, isEmpty);

      await db.close();
    });

    test('真文件迁移前 VACUUM INTO 备份（且只读副本不迁移不备份）', () async {
      final dir = await Directory.systemTemp.createTemp('treazure_mig_bk_');
      addTearDown(() async {
        if (await dir.exists()) await dir.delete(recursive: true);
      });

      final dbFile = File(p.join(dir.path, 'treazure_u1__b_b1.sqlite'));
      final raw = raw_sqlite.sqlite3.open(dbFile.path);
      raw.execute('CREATE TABLE t (id TEXT PRIMARY KEY);');
      raw.execute("INSERT INTO t VALUES ('row-1');");
      raw.userVersion = 1;
      raw.close();

      await backupBeforeMigrationIfNeeded(dbFile, 2);
      final backupDir = Directory(p.join(dir.path, 'backup'));
      expect(await backupDir.exists(), isTrue);
      final backups = await backupDir.list().toList();
      expect(backups, hasLength(1));
      expect(p.basename(backups.single.path), startsWith('treazure_u1__b_b1.v1.'));

      // 只读连接打开旧文件不迁移不触发 user_version 升级
      final roDb = AppDatabase(openReadOnlyDatabaseFile(dbFile));
      final rows = await roDb.customSelect('SELECT id FROM t').get();
      expect(rows.single.read<String>('id'), 'row-1');
      await roDb.close();

      final checkRaw = raw_sqlite.sqlite3.open(dbFile.path);
      expect(checkRaw.userVersion, 1);
      checkRaw.close();
    });
  });

  group('目录库', () {
    late SchemaVerifier verifier;

    setUpAll(() {
      verifier = SchemaVerifier(registry_schema.GeneratedHelper());
    });

    test('所有历史版本都能升级到最新版本', () async {
      for (var from = 1; from < RegistryDatabase.latestSchemaVersion; from++) {
        final schema = await verifier.schemaAt(from);
        final db = RegistryDatabase(schema.newConnection());
        await verifier.migrateAndValidate(
          db,
          RegistryDatabase.latestSchemaVersion,
        );
        await db.close();
      }
    });

    test('v1 → v2 数据保留：只读标记与 is_default 本地偏好不丢，且新建 account_auth_states', () async {
      final schema = await verifier.schemaAt(1);
      final oldDb = registry_v1.DatabaseAtV1(schema.newConnection());
      await oldDb.customStatement(
        "INSERT INTO book_registry (book_id, file_name, display_name, role, "
        "membership_status, read_only, membership_updated_at_ms, is_default, "
        "open_conflict_count) "
        "VALUES ('book-1', 'treazure_u1__b_book-1.sqlite', '家庭账本', "
        "'EDITOR', 'REMOVED', 1, 100, 1, 3);",
      );
      await oldDb.close();

      final db = RegistryDatabase(schema.newConnection());
      await verifier.migrateAndValidate(
        db,
        RegistryDatabase.latestSchemaVersion,
      );

      final entry = await db.select(db.bookRegistry).getSingle();
      expect(entry.readOnly, isTrue);
      expect(entry.isDefault, isTrue);
      expect(entry.membershipStatus, 'REMOVED');
      expect(entry.openConflictCount, 3);
      expect(entry.fileName, 'treazure_u1__b_book-1.sqlite');

      // v2 新增的 account_auth_states 可正常读写
      await db.into(db.accountAuthStates).insert(
        AccountAuthStatesCompanion.insert(
          userId: 'u1',
          authRequired: const Value(true),
        ),
      );
      final authState = await db.select(db.accountAuthStates).getSingle();
      expect(authState.authRequired, isTrue);

      final violations = await db.customSelect('PRAGMA foreign_key_check;').get();
      expect(violations, isEmpty);

      await db.close();
    });
  });
}
