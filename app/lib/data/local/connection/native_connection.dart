import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../../core/logging/structured_log.dart';
import '../app_database.dart';
import '../registry_database.dart';

/// 游客占位 userId：未登录时的个人账本。
const String kGuestUserId = 'guest';

/// 本地数据库根目录：`<ApplicationSupport>/db/`。
Future<Directory> databaseDirectory() async {
  final dir = await getApplicationSupportDirectory();
  final dbDir = Directory(p.join(dir.path, 'db'));
  if (!await dbDir.exists()) {
    await dbDir.create(recursive: true);
  }
  return dbDir;
}

/// 账本库文件：`treazure_<userId>__b_<bookId>.sqlite`。
///
/// 个人账本与共享账本**同构**——文件 = 账本 = 同步租户 = 权限边界。
Future<File> bookDatabaseFile(String userId, String bookId) async {
  final dir = await databaseDirectory();
  return File(p.join(dir.path, 'treazure_${userId}__b_$bookId.sqlite'));
}

/// 还原预览库：`treazure_<userId>__b_<bookId>_preview.sqlite`
/// （临时、只读、取消即删）。
Future<File> previewDatabaseFile(String userId, String bookId) async {
  final dir = await databaseDirectory();
  return File(
    p.join(dir.path, 'treazure_${userId}__b_${bookId}_preview.sqlite'),
  );
}

/// 目录库文件：`treazure_<userId>_registry.sqlite`（纯本地，不同步、不进快照）。
Future<File> registryDatabaseFile(String userId) async {
  final dir = await databaseDirectory();
  return File(p.join(dir.path, 'treazure_${userId}_registry.sqlite'));
}

/// 本地结构化日志目录：`<ApplicationSupport>/logs/`。
Future<Directory> logDirectory() async {
  final dir = await getApplicationSupportDirectory();
  final logs = Directory(p.join(dir.path, 'logs'));
  if (!await logs.exists()) {
    await logs.create(recursive: true);
  }
  return logs;
}

/// 打开本地结构化日志（「高级诊断」导出入口）。
Future<LocalStructuredLog> openLocalStructuredLog() async =>
    LocalStructuredLog(await logDirectory());

/// 把两个库的迁移后外键违例钩子接到本地结构化日志。
///
/// 个人使用、不上架：**不引入 Sentry 等外部 SaaS**，违例只写本地日志。
void wireForeignKeyViolationLogging(LocalStructuredLog log) {
  void report(List<Map<String, Object?>> violations) {
    // 钩子是同步回调，日志写入异步进行，失败不影响启动
    unawaited(
      log.appendDefect(
        kind: 'FOREIGN_KEY_VIOLATION',
        detail: {'violations': violations},
      ),
    );
  }

  AppDatabase.onForeignKeyViolation = report;
  RegistryDatabase.onForeignKeyViolation = report;
}

/// 打开账本库。
///
/// 连接级 PRAGMA 统一放在 [NativeDatabase.createInBackground] 的 `setup` 回调中：
/// `foreign_keys` / `busy_timeout` 是**连接级**设置，放在 `beforeOpen` 只作用于
/// Drift 主连接，启用 `readPool` 后读连接不会生效；`journal_mode = WAL` 持久化在
/// 文件里，且不能在事务内修改。
///
/// [readOnly] 为 true 时叠加连接级 `PRAGMA query_only = ON`（真只读，不落文件、
/// WAL 下仍可读），并且**不迁移、不备份**——只读副本只按其现有 schema 打开。
QueryExecutor openBookDatabase(
  String userId,
  String bookId, {
  required bool readOnly,
}) {
  return LazyDatabase(() async {
    final file = await bookDatabaseFile(userId, bookId);
    if (!await file.parent.exists()) {
      await file.parent.create(recursive: true);
    }
    if (readOnly) return _openReadOnlyFile(file);

    await backupBeforeMigrationIfNeeded(file, AppDatabase.latestSchemaVersion);
    return _openWritableFile(file);
  });
}

/// 打开目录库。目录库没有只读形态：它不含任何业务数据。
QueryExecutor openRegistryDatabase(String userId) {
  return LazyDatabase(() async {
    final file = await registryDatabaseFile(userId);
    if (!await file.parent.exists()) {
      await file.parent.create(recursive: true);
    }
    await backupBeforeMigrationIfNeeded(
      file,
      RegistryDatabase.latestSchemaVersion,
    );
    return _openWritableFile(file);
  });
}

/// 以只读方式打开任意已存在的库文件。
///
/// **不迁移、不备份**：`enableMigrations: false` 让 Drift 跳过版本检查与
/// `user_version` 回写，`query_only` 让 SQLite 在连接级拒绝一切写入。
QueryExecutor openReadOnlyDatabaseFile(File file) {
  return LazyDatabase(() async {
    if (!await file.exists()) {
      throw StateError('只读库文件不存在：${file.path}');
    }
    return _openReadOnlyFile(file);
  });
}

QueryExecutor _openReadOnlyFile(File file) {
  return NativeDatabase.createInBackground(
    file,
    enableMigrations: false,
    setup: (db) {
      db.execute('PRAGMA journal_mode = WAL;');
      db.execute('PRAGMA busy_timeout = 5000;');
      db.execute('PRAGMA foreign_keys = ON;');
      db.execute('PRAGMA query_only = ON;');
    },
  );
}

QueryExecutor _openWritableFile(File file) {
  return NativeDatabase.createInBackground(
    file,
    setup: (db) {
      db.execute('PRAGMA journal_mode = WAL;');
      db.execute('PRAGMA busy_timeout = 5000;');
      db.execute('PRAGMA foreign_keys = ON;');
      // synchronous 保持默认 FULL：财务数据优先保证断电持久性
    },
  );
}

/// 本地库版本低于目标版本时，先做一份一致性备份再交给 Drift 迁移。
///
/// 账本库与目录库共用此函数；目标版本由调用方传入。
/// `VACUUM INTO` 生成包含 WAL 内容的一致性单文件副本。
///
/// 空间不足（`SQLITE_FULL`）时**不得继续迁移**：异常向上抛出，
/// 保持旧版本数据库不动。
Future<void> backupBeforeMigrationIfNeeded(File file, int targetVersion) async {
  if (!await file.exists()) return;

  final raw = sqlite3.open(file.path);
  try {
    final current = raw.userVersion;
    if (current == 0 || current >= targetVersion) return;

    final backupDir = Directory(p.join(file.parent.path, 'backup'));
    if (!await backupDir.exists()) {
      await backupDir.create(recursive: true);
    }
    final target = p.join(
      backupDir.path,
      '${p.basenameWithoutExtension(file.path)}.v$current.'
      '${DateTime.now().toUtc().millisecondsSinceEpoch}.sqlite',
    );
    // 备份名带账本文件名，避免 50 本账互相覆盖
    raw.execute("VACUUM INTO '${target.replaceAll("'", "''")}'");
  } finally {
    raw.close();
  }

  await _pruneMigrationBackups(file);
}

/// 仅保留最近 3 份迁移前备份。
Future<void> _pruneMigrationBackups(File file) async {
  final backupDir = Directory(p.join(file.parent.path, 'backup'));
  if (!await backupDir.exists()) return;

  final prefix = '${p.basenameWithoutExtension(file.path)}.v';
  final backups = await backupDir
      .list()
      .where((e) => e is File && p.basename(e.path).startsWith(prefix))
      .cast<File>()
      .toList();
  if (backups.length <= 3) return;

  backups.sort((a, b) => a.path.compareTo(b.path));
  for (final old in backups.take(backups.length - 3)) {
    await old.delete();
  }
}
