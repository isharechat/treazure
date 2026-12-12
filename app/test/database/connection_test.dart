import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:treazure/data/local/app_database.dart';
import 'package:treazure/data/local/connection/native_connection.dart';

/// 连接层：连接级 PRAGMA、只读副本、迁移前 `VACUUM INTO` 备份。
///
/// 本测试直接驱动 `openReadOnlyDatabaseFile` 与
/// `backupBeforeMigrationIfNeeded`，不经过 `path_provider`。
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('treazure_conn_test');
  });

  tearDown(() async {
    if (await tmp.exists()) {
      await tmp.delete(recursive: true);
    }
  });

  Future<File> seedDatabase(String name, {int userVersion = 1}) async {
    final file = File(p.join(tmp.path, name));
    final raw = sqlite.sqlite3.open(file.path);
    try {
      raw.execute('CREATE TABLE t (id INTEGER PRIMARY KEY, v TEXT);');
      raw.execute("INSERT INTO t (v) VALUES ('a');");
      raw.userVersion = userVersion;
    } finally {
      raw.close();
    }
    return file;
  }

  group('迁移前备份', () {
    test('版本低于目标时先 VACUUM INTO 备份', () async {
      final file = await seedDatabase('book.sqlite', userVersion: 1);

      await backupBeforeMigrationIfNeeded(file, 2);

      final backupDir = Directory(p.join(tmp.path, 'backup'));
      expect(await backupDir.exists(), isTrue);
      final backups = await backupDir.list().toList();
      expect(backups, hasLength(1));
      expect(p.basename(backups.first.path), startsWith('book.v1.'));

      // 备份是一致性单文件副本，含数据
      final raw = sqlite.sqlite3.open(backups.first.path);
      try {
        expect(raw.select('SELECT v FROM t').first['v'], 'a');
      } finally {
        raw.close();
      }
    });

    test('版本不低于目标时不备份', () async {
      final file = await seedDatabase('book.sqlite', userVersion: 2);
      await backupBeforeMigrationIfNeeded(file, 2);
      expect(await Directory(p.join(tmp.path, 'backup')).exists(), isFalse);
    });

    test('全新文件（user_version = 0）不备份', () async {
      final file = File(p.join(tmp.path, 'fresh.sqlite'));
      final raw = sqlite.sqlite3.open(file.path);
      raw.close();
      await backupBeforeMigrationIfNeeded(file, 2);
      expect(await Directory(p.join(tmp.path, 'backup')).exists(), isFalse);
    });

    test('只保留最近 3 份备份', () async {
      final file = await seedDatabase('book.sqlite', userVersion: 1);
      for (var i = 0; i < 5; i++) {
        await backupBeforeMigrationIfNeeded(file, 2);
        await Future<void>.delayed(const Duration(milliseconds: 2));
      }
      final backups = await Directory(p.join(tmp.path, 'backup')).list().toList();
      expect(backups.length, lessThanOrEqualTo(3));
    });
  });

  group('只读副本', () {
    test('query_only 连接拒绝一切写入', () async {
      final file = await seedDatabase('readonly.sqlite');

      final db = AppDatabase(openReadOnlyDatabaseFile(file));
      addTearDown(db.close);

      final rows = await db.customSelect('SELECT v FROM t').get();
      expect(rows, hasLength(1));

      // 后台 isolate 的异常会被包成 DriftRemoteException，这里断言语义而不是具体类型
      await expectLater(
        db.customStatement("INSERT INTO t (v) VALUES ('b');"),
        throwsA(
          predicate<Object>(
            (e) => e.toString().contains('readonly database'),
            '写入被 query_only 拒绝',
          ),
        ),
      );
    });

    test('只读副本不迁移、不备份', () async {
      // user_version 故意低于目标：只读打开不得触发迁移与备份
      final file = await seedDatabase('readonly.sqlite', userVersion: 1);

      final db = AppDatabase(openReadOnlyDatabaseFile(file));
      addTearDown(db.close);
      await db.customSelect('SELECT 1').get();

      expect(await Directory(p.join(tmp.path, 'backup')).exists(), isFalse);

      final raw = sqlite.sqlite3.open(file.path);
      try {
        expect(raw.userVersion, 1, reason: '只读打开不得回写 user_version');
      } finally {
        raw.close();
      }
    });

    test('只读打开不存在的文件直接报错', () async {
      final missing = File(p.join(tmp.path, 'missing.sqlite'));
      final db = AppDatabase(openReadOnlyDatabaseFile(missing));
      Object? caught;
      try {
        await db.customSelect('SELECT 1').get();
      } catch (e) {
        caught = e;
      }
      expect(caught, isA<StateError>());
      expect(caught.toString(), contains('只读库文件不存在'));
      // 打开失败的连接不再复用，关闭时同样报错，吞掉即可
      await db.close().catchError((_) {});
    });
  });

  group('可写连接', () {
    test('连接级 PRAGMA 生效（WAL / foreign_keys / busy_timeout）', () async {
      final file = File(p.join(tmp.path, 'writable.sqlite'));

      final db = AppDatabase(
        NativeDatabase.createInBackground(
          file,
          setup: (raw) {
            raw.execute('PRAGMA journal_mode = WAL;');
            raw.execute('PRAGMA busy_timeout = 5000;');
            raw.execute('PRAGMA foreign_keys = ON;');
          },
        ),
      );
      addTearDown(db.close);

      await db.customSelect('SELECT 1').get();

      final journal = await db
          .customSelect('PRAGMA journal_mode')
          .getSingle();
      expect(journal.read<String>('journal_mode').toLowerCase(), 'wal');

      final fk = await db.customSelect('PRAGMA foreign_keys').getSingle();
      expect(fk.read<int>('foreign_keys'), 1);

      final timeout = await db.customSelect('PRAGMA busy_timeout').getSingle();
      expect(timeout.read<int>('timeout'), 5000);
    });
  });
}
