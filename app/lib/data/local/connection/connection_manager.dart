import 'dart:collection';

import '../app_database.dart';
import '../registry_database.dart';
import 'native_connection.dart';
import 'readonly_connection.dart';

/// 本地数据库连接管理：控制同时活跃连接数。
///
/// 连接数随账本数增长（上限 50 本）。缓解手段：
/// ① 同步引擎**串行轮转**各 ACTIVE 账本，一次只开一个连接，同步完即关；
/// ② 仅当前 UI 账本保持常驻连接；
/// ③ 同时活跃连接上限 [maxActiveConnections]（2~3）；
/// ④ 后台任务逐账本获取租约，不并发。
///
/// 本类只负责 ②③：超过上限时关闭**最久未使用**的连接。
/// 轮转与租约由 SyncEngine 负责。
class LocalDatabaseManager {
  LocalDatabaseManager({this.maxActiveConnections = 3});

  /// 同时活跃连接上限。
  final int maxActiveConnections;

  final LinkedHashMap<String, AppDatabase> _bookConnections =
      LinkedHashMap<String, AppDatabase>();
  final Map<String, RegistryDatabase> _registryConnections =
      <String, RegistryDatabase>{};

  /// 打开（或复用）账本库连接。
  ///
  /// [readOnly] 为 true 时以只读副本方式打开（`query_only`）。
  Future<AppDatabase> openBook(
    String userId,
    String bookId, {
    bool readOnly = false,
  }) async {
    final key = '$userId/$bookId/${readOnly ? 'ro' : 'rw'}';
    final existing = _bookConnections.remove(key);
    if (existing != null) {
      // 重新插入到 MRU 端
      _bookConnections[key] = existing;
      return existing;
    }

    final db = AppDatabase(
      readOnly
          ? openReadOnlyBookDatabase(userId, bookId)
          : openBookDatabase(userId, bookId, readOnly: false),
    );
    _bookConnections[key] = db;
    await _evictIfNeeded();
    return db;
  }

  /// 打开（或复用）目录库连接。
  Future<RegistryDatabase> openRegistry(String userId) async {
    final existing = _registryConnections[userId];
    if (existing != null) return existing;

    final db = RegistryDatabase(openRegistryDatabase(userId));
    _registryConnections[userId] = db;
    return db;
  }

  /// 关闭指定账本连接。
  Future<void> closeBook(String userId, String bookId) async {
    final keys = _bookConnections.keys
        .where((k) => k.startsWith('$userId/$bookId/'))
        .toList();
    for (final key in keys) {
      final db = _bookConnections.remove(key);
      await db?.close();
    }
  }

  /// 切换账号：关闭该 `userId` 下全部连接（所有账本库 + 目录库），文件全部保留。
  Future<void> closeAllForUser(String userId) async {
    final keys = _bookConnections.keys
        .where((k) => k.startsWith('$userId/'))
        .toList();
    for (final key in keys) {
      final db = _bookConnections.remove(key);
      await db?.close();
    }
    final registry = _registryConnections.remove(userId);
    await registry?.close();
  }

  /// 关闭全部连接。
  Future<void> closeAll() async {
    for (final db in _bookConnections.values.toList()) {
      await db.close();
    }
    _bookConnections.clear();
    for (final db in _registryConnections.values.toList()) {
      await db.close();
    }
    _registryConnections.clear();
  }

  /// 当前活跃账本连接数。
  int get activeBookConnections => _bookConnections.length;

  Future<void> _evictIfNeeded() async {
    while (_bookConnections.length > maxActiveConnections) {
      final lruKey = _bookConnections.keys.first;
      final db = _bookConnections.remove(lruKey);
      await db?.close();
    }
  }
}
