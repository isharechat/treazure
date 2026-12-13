/// 应用启动与切换账本时的本地库安全打开包装器：
/// 在 `LocalDatabaseManager.openBook` 外层串联 `SQLITE_CORRUPT` `.corrupt` 改名救援 +
/// 自动 Hard Reset（SHARE-15 剩余风险 #3 / SHARE-26 任务 #4）。
library;

import 'dart:io';

import '../../core/logging/structured_log.dart';
import '../sync/sync_engine.dart';
import 'app_database.dart';
import 'connection/connection_manager.dart';
import 'connection/native_connection.dart';
import 'daos/sync_dao.dart';

class CorruptRescueNotice {
  const CorruptRescueNotice({
    required this.bookId,
    required this.rescueFilePath,
    required this.recoveredFromCloud,
    required this.timestampMs,
  });

  final String bookId;
  final String rescueFilePath;
  final bool recoveredFromCloud;
  final int timestampMs;
}

class SafeOpenBookResult {
  const SafeOpenBookResult({required this.database, this.rescueNotice});

  final AppDatabase database;
  final CorruptRescueNotice? rescueNotice;
}

class SafeDatabaseOpener {
  SafeDatabaseOpener({
    required this.manager,
    required this.log,
    Future<File> Function(String userId, String bookId)? bookFileProvider,
    Future<void> Function(AppDatabase db)? healthProbe,
    int Function()? clock,
  }) : _bookFileProvider = bookFileProvider ?? bookDatabaseFile,
       _healthProbe = healthProbe ?? _defaultHealthProbe,
       _clock = clock ?? _systemClock;

  final LocalDatabaseManager manager;
  final LocalStructuredLog log;
  final Future<File> Function(String userId, String bookId) _bookFileProvider;
  final Future<void> Function(AppDatabase db) _healthProbe;
  final int Function() _clock;

  static int _systemClock() => DateTime.now().toUtc().millisecondsSinceEpoch;

  static Future<void> _defaultHealthProbe(AppDatabase db) async {
    await db.customSelect('SELECT count(*) FROM sqlite_master').get();
    final rows = await db.customSelect('PRAGMA quick_check(1)').get();
    if (rows.isNotEmpty) {
      final result = rows.first.data.values.first?.toString().toLowerCase();
      if (result != null && result != 'ok') {
        throw StateError('SQLITE_CORRUPT: quick_check failed ($result)');
      }
    }
  }

  /// 判断异常是否属于 SQLite 文件损坏。
  static bool isCorruptError(Object error) {
    final text = error.toString().toUpperCase();
    return text.contains('SQLITE_CORRUPT') ||
        text.contains('DATABASE DISK IMAGE IS MALFORMED') ||
        text.contains('FILE IS NOT A DATABASE') ||
        text.contains('SQLITE_NOTADB');
  }

  /// 安全打开账本库；若命中损坏则 `.corrupt` 改名救援并在可联网时自动 Hard Reset 拉齐云端。
  Future<SafeOpenBookResult> openBookSafely({
    required String userId,
    required String bookId,
    required bool readOnly,
    required String deviceId,
    required String role,
    required int epoch,
    SyncEngine? syncEngine,
    bool isGuest = false,
  }) async {
    try {
      final db = await manager.openBook(userId, bookId, readOnly: readOnly);
      await _healthProbe(db);
      return SafeOpenBookResult(database: db);
    } on Object catch (error) {
      if (!isCorruptError(error)) rethrow;

      await manager.closeBook(userId, bookId);
      final file = await _bookFileProvider(userId, bookId);
      final ts = _clock();
      final rescuePath = await _renameCorruptFiles(file, ts);

      await log.appendDefect(
        kind: 'SQLITE_CORRUPT_RESCUED',
        detail: {
          'user_id': userId,
          'book_id': bookId,
          'rescue_file': rescuePath,
          'error': error.toString(),
        },
      );

      if (readOnly) {
        rethrow;
      }

      var recoveredFromCloud = false;
      if (!isGuest && syncEngine != null) {
        final preDb = await manager.openBook(userId, bookId, readOnly: false);
        final dao = SyncDao(preDb, clock: _clock);
        final existingState = await dao.readState();
        if (existingState == null) {
          await dao.initJoinedBookState(
            bookId: bookId,
            userId: userId,
            deviceId: deviceId,
            role: role,
            epoch: epoch,
          );
        }
        try {
          await syncEngine.hardReset(userId, bookId, targetEpoch: epoch);
          recoveredFromCloud = true;
        } on Object catch (resetError) {
          await log.appendDefect(
            kind: 'CORRUPT_AUTO_HARD_RESET_FAILED',
            detail: {'book_id': bookId, 'error': resetError.toString()},
          );
        }
      }

      final freshDb = await manager.openBook(userId, bookId, readOnly: false);
      return SafeOpenBookResult(
        database: freshDb,
        rescueNotice: CorruptRescueNotice(
          bookId: bookId,
          rescueFilePath: rescuePath,
          recoveredFromCloud: recoveredFromCloud,
          timestampMs: ts,
        ),
      );
    }
  }

  Future<String> _renameCorruptFiles(File file, int timestampMs) async {
    final baseName = file.path.endsWith('.sqlite')
        ? file.path.substring(0, file.path.length - '.sqlite'.length)
        : file.path;
    final rescueMain = '$baseName.corrupt.$timestampMs.sqlite';
    if (await file.exists()) {
      await file.rename(rescueMain);
    }
    for (final suffix in const ['-wal', '-shm']) {
      final sidecar = File('${file.path}$suffix');
      if (await sidecar.exists()) {
        await sidecar.rename('$rescueMain$suffix');
      }
    }
    return rescueMain;
  }
}
