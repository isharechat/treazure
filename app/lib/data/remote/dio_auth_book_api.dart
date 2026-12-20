/// 认证、共享成员、邀请码、转让与快照管理的 Dio 实现。
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../domain/sync/auth_models.dart';
import '../../domain/sync/pause_reason.dart';
import '../../domain/sync/sync_api.dart';
import '../../domain/sync/sync_models.dart';
import 'dio_sync_api.dart';
import 'sync_auth.dart';

const String kDefaultApiBaseUrl = String.fromEnvironment(
  'TREAZURE_API_BASE_URL',
  defaultValue: '',
);

/// 平台自适应默认后端地址：Android 模拟器用 `10.0.2.2`，其余平台用 `127.0.0.1`。
String defaultPlatformApiBaseUrl() {
  if (kDefaultApiBaseUrl.isNotEmpty) return kDefaultApiBaseUrl;
  return Platform.isAndroid
      ? 'http://10.0.2.2:18080'
      : 'http://127.0.0.1:18080';
}

/// 构造共享同一连接池与 401 单飞刷新拦截器的 Dio 实例。
Dio createTreazureDio({
  required String baseUrl,
  required SyncTokenStore tokenStore,
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
      sendTimeout: const Duration(seconds: 20),
      contentType: Headers.jsonContentType,
    ),
  );
  final refresher = DioAuthRefresher(dio: dio, tokens: tokenStore);
  dio.interceptors.add(
    SyncAuthInterceptor(tokens: tokenStore, refresher: refresher, dio: dio),
  );
  return dio;
}

/// `GET/PATCH /api/v1/auth/me` 的响应资料，两处同构。
class RemoteProfile {
  const RemoteProfile({
    required this.userId,
    required this.username,
    required this.displayName,
    this.avatarKey,
  });

  final String userId;
  final String username;
  final String displayName;
  final String? avatarKey;
}

/// 资料更新能力接口：[DioAuthBookApi] 实现。
///
/// 控制器通过 `is` 分派，避免为单个端点扩 [AuthBookApi] 接口、
/// 波及全部既有 fake 实现。
abstract interface class ProfileUpdateApi {
  /// `PATCH /api/v1/auth/me`：`displayName` / `avatarKey` 至少提供其一，
  /// 否则服务端返回 400 `VALIDATION_FAILED`。
  Future<RemoteProfile> updateProfile({
    String? displayName,
    String? avatarKey,
  });
}

class DioAuthBookApi implements AuthBookApi, ProfileUpdateApi {
  DioAuthBookApi({
    required this.dio,
    required this.deviceId,
    this.protocolVersion = kSyncProtocolVersion,
  });

  final Dio dio;
  final String deviceId;
  final int protocolVersion;

  Options _baseOptions({bool skipAuth = false, int? epoch}) {
    return Options(
      headers: <String, Object?>{
        'X-Device-Id': deviceId,
        'X-Sync-Protocol': '$protocolVersion',
        if (epoch != null) 'X-Sync-Epoch': '$epoch',
      },
      extra: skipAuth
          ? const {SyncAuthInterceptor.skipRefreshKey: true}
          : const <String, Object?>{},
    );
  }

  @override
  Future<AuthSession> register({
    required String username,
    required String password,
    required String displayName,
  }) async {
    final data = await _send(
      'POST',
      '/api/v1/auth/register',
      _baseOptions(skipAuth: true),
      body: {
        'username': username.trim(),
        'password': password,
        'display_name': displayName.trim(),
      },
    );
    return _parseTokenResponse(data);
  }

  @override
  Future<AuthSession> login({
    required String username,
    required String password,
  }) async {
    final data = await _send(
      'POST',
      '/api/v1/auth/login',
      _baseOptions(skipAuth: true),
      body: {'username': username.trim(), 'password': password},
    );
    return _parseTokenResponse(data);
  }

  @override
  Future<RemoteProfile> updateProfile({
    String? displayName,
    String? avatarKey,
  }) async {
    final body = <String, Object?>{};
    final trimmedName = displayName?.trim();
    if (trimmedName != null) body['display_name'] = trimmedName;
    if (avatarKey != null) body['avatar_key'] = avatarKey;
    final data = await _send(
      'PATCH',
      '/api/v1/auth/me',
      _baseOptions(),
      body: body,
    );
    return RemoteProfile(
      userId: _str(data['user_id']) ?? '',
      username: _str(data['username']) ?? '',
      displayName: _str(data['display_name']) ?? '',
      avatarKey: _str(data['avatar_key']),
    );
  }

  @override
  Future<void> logout(String? refreshToken) async {
    await _guard(
      () => dio.post<dynamic>(
        '/api/v1/auth/logout',
        data: refreshToken == null ? null : {'refresh_token': refreshToken},
        options: _baseOptions(),
      ),
    );
  }

  @override
  Future<void> deleteBook(String bookId) async {
    await _guard(
      () => dio.delete<dynamic>('/api/v1/books/$bookId', options: _baseOptions()),
    );
  }

  @override
  Future<void> leaveBook(String bookId) async {
    await _guard(
      () => dio.post<dynamic>(
        '/api/v1/books/$bookId/leave',
        options: _baseOptions(),
      ),
    );
  }

  @override
  Future<void> removeMember({
    required String bookId,
    required String targetUserId,
  }) async {
    await _guard(
      () => dio.delete<dynamic>(
        '/api/v1/books/$bookId/members/$targetUserId',
        options: _baseOptions(),
      ),
    );
  }

  @override
  Future<BookInviteInfo> createInvite(String bookId) async {
    final data = await _send(
      'POST',
      '/api/v1/books/$bookId/invites',
      _baseOptions(),
    );
    return BookInviteInfo(
      inviteId: _str(data['invite_id']) ?? '',
      code: _str(data['code']) ?? '',
      role: _str(data['role']) ?? 'EDITOR',
      expiresAtMs: _timeMs(data['expires_at']) ?? 0,
    );
  }

  @override
  Future<void> revokeInvite({
    required String bookId,
    required String inviteId,
  }) async {
    await _guard(
      () => dio.delete<dynamic>(
        '/api/v1/books/$bookId/invites/$inviteId',
        options: _baseOptions(),
      ),
    );
  }

  @override
  Future<AcceptInviteResult> acceptInvite(String code) async {
    final data = await _send(
      'POST',
      '/api/v1/books/invites/accept',
      _baseOptions(),
      body: {'code': code.trim().toUpperCase()},
    );
    return AcceptInviteResult(
      bookId: _str(data['book_id']) ?? '',
      role: _str(data['role']) ?? 'EDITOR',
      epoch: _int(data['epoch']) ?? 1,
      currentSeq: _int(data['current_seq']) ?? 0,
      memberCount: _int(data['member_count']) ?? 1,
    );
  }

  @override
  Future<TransferRequestInfo> createTransfer({
    required String bookId,
    required String toUserId,
  }) async {
    final data = await _send(
      'POST',
      '/api/v1/books/$bookId/transfer',
      _baseOptions(),
      body: {'to_user_id': toUserId},
    );
    return TransferRequestInfo(
      id: _str(data['id']) ?? '',
      bookId: _str(data['book_id']) ?? bookId,
      fromUserId: _str(data['from_user_id']) ?? '',
      toUserId: _str(data['to_user_id']) ?? toUserId,
      status: _str(data['status']) ?? 'PENDING',
      createdAtMs: _timeMs(data['created_at']) ?? 0,
      decidedAtMs: _timeMs(data['decided_at']),
    );
  }

  @override
  Future<void> acceptTransfer({
    required String bookId,
    required String requestId,
  }) async {
    await _guard(
      () => dio.post<dynamic>(
        '/api/v1/books/$bookId/transfer/$requestId/accept',
        options: _baseOptions(),
      ),
    );
  }

  @override
  Future<void> declineTransfer({
    required String bookId,
    required String requestId,
  }) async {
    await _guard(
      () => dio.post<dynamic>(
        '/api/v1/books/$bookId/transfer/$requestId/decline',
        options: _baseOptions(),
      ),
    );
  }

  @override
  Future<void> cancelTransfer({
    required String bookId,
    required String requestId,
  }) async {
    await _guard(
      () => dio.post<dynamic>(
        '/api/v1/books/$bookId/transfer/$requestId/cancel',
        options: _baseOptions(),
      ),
    );
  }

  @override
  Future<RemoteSnapshot> createSnapshot({
    required String bookId,
    required int epoch,
  }) async {
    final data = await _send(
      'POST',
      '/api/v1/books/$bookId/sync/snapshots',
      _baseOptions(epoch: epoch),
    );
    return _snapshot(data);
  }

  @override
  Future<RemoteSnapshot> uploadSnapshot({
    required String bookId,
    required int epoch,
    required List<int> bytes,
    required String checksumSha256,
  }) async {
    final response = await _guard(
      () => dio.post<dynamic>(
        '/api/v1/books/$bookId/sync/snapshots/upload',
        data: Uint8List.fromList(bytes),
        options: _baseOptions(epoch: epoch).copyWith(
          contentType: Headers.jsonContentType,
          headers: {
            ..._baseOptions(epoch: epoch).headers!,
            'X-Checksum-Sha256': checksumSha256,
          },
        ),
      ),
    );
    return _snapshot(_asMap(response.data));
  }

  Future<Map<String, Object?>> _send(
    String method,
    String path,
    Options options, {
    Map<String, Object?>? body,
  }) async {
    final response = await _guard(
      () => dio.request<dynamic>(
        path,
        data: body,
        options: options.copyWith(method: method),
      ),
    );
    return _asMap(response.data);
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DioException catch (e) {
      throw DioSyncApi.toApiException(e);
    }
  }

  AuthSession _parseTokenResponse(Map<String, Object?> data) {
    final userId = _str(data['user_id']) ?? '';
    final username = _str(data['username']) ?? '';
    final displayName = _str(data['display_name']) ?? username;
    final accessToken = _str(data['access_token']) ?? '';
    final refreshToken = _str(data['refresh_token']) ?? '';
    if (userId.isEmpty || accessToken.isEmpty || refreshToken.isEmpty) {
      throw const SyncApiException(
        code: SyncErrorCode.unavailable,
        message: '登录响应缺少必要凭据',
      );
    }
    return AuthSession(
      userId: userId,
      username: username,
      displayName: displayName,
      accessToken: accessToken,
      refreshToken: refreshToken,
    );
  }

  static RemoteSnapshot _snapshot(Map<String, Object?> json) {
    return RemoteSnapshot(
      id: _str(json['snapshot_id']) ?? _str(json['id']) ?? '',
      triggerType: _str(json['trigger_type']) ?? 'MANUAL',
      status: _str(json['status']) ?? 'READY',
      createdAtMs: _timeMs(json['created_at']) ?? 0,
      snapshotSeq: _int(json['snapshot_seq']),
      formatVersion: _int(json['format_version']),
      checksumSha256: _str(json['checksum_sha256']),
      rowCounts: _asMap(json['row_counts']),
    );
  }

  static Map<String, Object?> _asMap(Object? value) {
    if (value is Map) {
      return value.map((key, v) => MapEntry('$key', v));
    }
    return const <String, Object?>{};
  }

  static String? _str(Object? value) => value is String ? value : null;

  static int? _int(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static int? _timeMs(Object? value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) {
      return DateTime.tryParse(value)?.toUtc().millisecondsSinceEpoch;
    }
    return null;
  }
}
