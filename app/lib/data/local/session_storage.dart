/// 客户端持久化会话状态（Token / deviceId / 活跃账本 / 幂等 restoreRequestId）。
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/seed/seed_ids.dart';
import '../../domain/sync/auth_models.dart';
import '../../domain/sync/sync_api.dart';

class PendingRestoreIntent {
  const PendingRestoreIntent({
    required this.restoreRequestId,
    required this.snapshotId,
    required this.createdAtMs,
  });

  final String restoreRequestId;
  final String snapshotId;
  final int createdAtMs;

  Map<String, Object?> toJson() => {
    'restore_request_id': restoreRequestId,
    'snapshot_id': snapshotId,
    'created_at_ms': createdAtMs,
  };

  static PendingRestoreIntent? fromJson(Map<String, Object?>? json) {
    if (json == null) return null;
    final reqId = json['restore_request_id'];
    final snapId = json['snapshot_id'];
    final ts = json['created_at_ms'];
    if (reqId is! String || snapId is! String || ts is! int) return null;
    return PendingRestoreIntent(
      restoreRequestId: reqId,
      snapshotId: snapId,
      createdAtMs: ts,
    );
  }
}

class SessionSnapshot {
  const SessionSnapshot({
    required this.deviceId,
    this.auth,
    this.activeBookId,
    this.themeMode = 'system',
    this.apiBaseUrl,
    this.monthlyBudgets = const {},
    this.privacyMasked = false,
    this.pendingRestores = const {},
    this.pendingTransfers = const {},
  });

  final String deviceId;
  final AuthSession? auth;
  final String? activeBookId;
  final String themeMode; // system | light | dark
  final String? apiBaseUrl;
  /// 月度预算按账本或账本月份键存储。
  ///
  /// 新键使用 `$bookId:$yearMonth`，旧版本仅使用 `$bookId`。保留旧键让升级
  /// 后的会话继续可读，控制器在按月读取时负责兼容回退。
  final Map<String, int> monthlyBudgets;
  final bool privacyMasked;
  final Map<String, PendingRestoreIntent> pendingRestores;
  final Map<String, TransferRequestInfo> pendingTransfers;

  SessionSnapshot copyWith({
    String? deviceId,
    AuthSession? auth,
    bool clearAuth = false,
    String? activeBookId,
    bool clearActiveBookId = false,
    String? themeMode,
    String? apiBaseUrl,
    bool clearApiBaseUrl = false,
    Map<String, int>? monthlyBudgets,
    bool? privacyMasked,
    Map<String, PendingRestoreIntent>? pendingRestores,
    Map<String, TransferRequestInfo>? pendingTransfers,
  }) {
    return SessionSnapshot(
      deviceId: deviceId ?? this.deviceId,
      auth: clearAuth ? null : (auth ?? this.auth),
      activeBookId:
          clearActiveBookId ? null : (activeBookId ?? this.activeBookId),
      themeMode: themeMode ?? this.themeMode,
      apiBaseUrl: clearApiBaseUrl ? null : (apiBaseUrl ?? this.apiBaseUrl),
      monthlyBudgets: monthlyBudgets ?? this.monthlyBudgets,
      privacyMasked: privacyMasked ?? this.privacyMasked,
      pendingRestores: pendingRestores ?? this.pendingRestores,
      pendingTransfers: pendingTransfers ?? this.pendingTransfers,
    );
  }

  Map<String, Object?> toJson() => {
    'device_id': deviceId,
    if (auth != null) 'auth': auth!.toJson(),
    if (activeBookId != null) 'active_book_id': activeBookId,
    'theme_mode': themeMode,
    if (apiBaseUrl != null) 'api_base_url': apiBaseUrl,
    if (monthlyBudgets.isNotEmpty) 'monthly_budgets': monthlyBudgets,
    if (privacyMasked) 'privacy_masked': privacyMasked,
    'pending_restores': {
      for (final e in pendingRestores.entries) e.key: e.value.toJson(),
    },
    'pending_transfers': {
      for (final e in pendingTransfers.entries) e.key: e.value.toJson(),
    },
  };

  static SessionSnapshot fromJson(Map<String, Object?> json) {
    final restoresRaw = json['pending_restores'];
    final restores = <String, PendingRestoreIntent>{};
    if (restoresRaw is Map) {
      for (final entry in restoresRaw.entries) {
        if (entry.value is Map) {
          final parsed = PendingRestoreIntent.fromJson(
            (entry.value as Map).map((k, v) => MapEntry('$k', v)),
          );
          if (parsed != null) restores['${entry.key}'] = parsed;
        }
      }
    }

    final transfersRaw = json['pending_transfers'];
    final transfers = <String, TransferRequestInfo>{};
    if (transfersRaw is Map) {
      for (final entry in transfersRaw.entries) {
        if (entry.value is Map) {
          final parsed = TransferRequestInfo.fromJson(
            (entry.value as Map).map((k, v) => MapEntry('$k', v)),
          );
          if (parsed != null) transfers['${entry.key}'] = parsed;
        }
      }
    }

    final budgetsRaw = json['monthly_budgets'];
    final budgets = <String, int>{};
    if (budgetsRaw is Map) {
      for (final entry in budgetsRaw.entries) {
        final v = entry.value;
        if (v is int) budgets['${entry.key}'] = v;
      }
    }

    final authRaw = json['auth'];
    final auth = authRaw is Map
        ? AuthSession.fromJson(authRaw.map((k, v) => MapEntry('$k', v)))
        : null;

    return SessionSnapshot(
      deviceId: (json['device_id'] as String?) ?? newUuidV7(),
      auth: auth,
      activeBookId: json['active_book_id'] as String?,
      themeMode: (json['theme_mode'] as String?) ?? 'system',
      apiBaseUrl: json['api_base_url'] as String?,
      monthlyBudgets: budgets,
      privacyMasked: json['privacy_masked'] == true,
      pendingRestores: restores,
      pendingTransfers: transfers,
    );
  }
}

abstract interface class SessionStorage {
  Future<SessionSnapshot> load();
  Future<void> save(SessionSnapshot snapshot);
}

class FileSessionStorage implements SessionStorage {
  FileSessionStorage({Future<File> Function()? fileProvider})
    : _fileProvider = fileProvider ?? defaultSessionFile;

  final Future<File> Function() _fileProvider;

  static Future<File> defaultSessionFile() async {
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, 'treazure_session.json'));
  }

  @override
  Future<SessionSnapshot> load() async {
    final file = await _fileProvider();
    if (!await file.exists()) {
      final initial = SessionSnapshot(deviceId: newUuidV7());
      await save(initial);
      return initial;
    }
    try {
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return SessionSnapshot.fromJson(
          decoded.map((k, v) => MapEntry('$k', v)),
        );
      }
    } on Object {
      // 文件损坏时重建干净会话，避免应用无法启动。
    }
    final fallback = SessionSnapshot(deviceId: newUuidV7());
    await save(fallback);
    return fallback;
  }

  @override
  Future<void> save(SessionSnapshot snapshot) async {
    final file = await _fileProvider();
    if (!await file.parent.exists()) {
      await file.parent.create(recursive: true);
    }
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(
      const JsonEncoder.withIndent('  ').convert(snapshot.toJson()),
      flush: true,
    );
    await tmp.rename(file.path);
  }
}

class InMemorySessionStorage implements SessionStorage {
  InMemorySessionStorage([SessionSnapshot? initial])
    : _snapshot = initial ?? SessionSnapshot(deviceId: 'test-device-1');

  SessionSnapshot _snapshot;

  @override
  Future<SessionSnapshot> load() async => _snapshot;

  @override
  Future<void> save(SessionSnapshot snapshot) async {
    _snapshot = snapshot;
  }
}

/// 持久化 TokenStore：由 [SessionStorage] 驱动，刷新时同步回写磁盘。
class PersistentSyncTokenStore implements SyncTokenStore {
  PersistentSyncTokenStore(this._storage);

  final SessionStorage _storage;
  SessionSnapshot? _cached;

  Future<SessionSnapshot> snapshot() async =>
      _cached ??= await _storage.load();

  Future<void> updateSnapshot(SessionSnapshot next) async {
    _cached = next;
    await _storage.save(next);
  }

  @override
  Future<String?> accessToken() async => (await snapshot()).auth?.accessToken;

  @override
  Future<String?> refreshToken() async => (await snapshot()).auth?.refreshToken;

  @override
  Future<void> save({
    required String accessToken,
    required String refreshToken,
  }) async {
    final cur = await snapshot();
    final auth = cur.auth;
    if (auth == null) return;
    await updateSnapshot(
      cur.copyWith(
        auth: AuthSession(
          userId: auth.userId,
          username: auth.username,
          displayName: auth.displayName,
          accessToken: accessToken,
          refreshToken: refreshToken,
        ),
      ),
    );
  }

  @override
  Future<void> clear() async {
    final cur = await snapshot();
    await updateSnapshot(cur.copyWith(clearAuth: true));
  }
}
