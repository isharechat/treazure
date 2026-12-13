/// [SyncApi] 的 Dio 实现。契约以 `docs/sync/02-sync-protocol.md` 为准。
library;

import 'dart:convert';

import 'package:dio/dio.dart';

import '../../domain/sync/pause_reason.dart';
import '../../domain/sync/sync_api.dart';
import '../../domain/sync/sync_entity.dart';
import '../../domain/sync/sync_models.dart';

/// 同步接口的 HTTP 实现。
///
/// - 路径：`/api/v1/books/{book_id}/sync/*`（注册与列表在 `/api/v1/books`）。
/// - Header：`Authorization`（拦截器注入）/ `X-Device-Id` / `X-Sync-Protocol` /
///   `X-Sync-Epoch`（`state` 与 `restore` 不带纪元）。
/// - Push 直接发送**冻结的请求体原文**，保证重试逐字节相同。
class DioSyncApi implements SyncApi {
  DioSyncApi({
    required this.dio,
    required this.deviceId,
    this.protocolVersion = kSyncProtocolVersion,
  });

  final Dio dio;
  final String deviceId;
  final int protocolVersion;

  static const String _books = '/api/v1/books';

  String _syncPath(String bookId, String suffix) =>
      '$_books/$bookId/sync/$suffix';

  Options _options({int? epoch}) {
    return Options(
      headers: <String, Object?>{
        'X-Device-Id': deviceId,
        'X-Sync-Protocol': '$protocolVersion',
        if (epoch != null) 'X-Sync-Epoch': '$epoch',
      },
    );
  }

  @override
  Future<ServerSyncState> fetchState(String bookId) async {
    final data = await _get(_syncPath(bookId, 'state'), _options());
    return ServerSyncState(
      bookId: _str(data['book_id']) ?? bookId,
      epoch: _int(data['epoch']) ?? 1,
      currentSeq: _int(data['current_seq']) ?? 0,
      minValidSeq: _int(data['min_valid_seq']) ?? 0,
      role: _str(data['role']) ?? 'EDITOR',
      memberCount: _int(data['member_count']) ?? 1,
      lastEpochChange: _epochChange(data['last_epoch_change']),
      lastRestore: _lastRestore(data['last_restore']),
    );
  }

  @override
  Future<BookRegistrationResult> registerBook({
    required String bookId,
    required String name,
    required String currency,
    String? icon,
    int? sortOrder,
    int? createdAtMs,
    int? updatedAtMs,
  }) async {
    final body = <String, Object?>{
      'id': bookId,
      'name': name,
      'currency': currency,
    };
    if (icon != null) body['icon'] = icon;
    if (sortOrder != null) body['sort_order'] = sortOrder;
    if (createdAtMs != null) body['created_at'] = _iso(createdAtMs);
    if (updatedAtMs != null) body['updated_at'] = _iso(updatedAtMs);

    final data = await _send('POST', _books, _options(), body: body);
    return BookRegistrationResult(
      bookId: _str(data['book_id']) ?? bookId,
      epoch: _int(data['epoch']) ?? 1,
      currentSeq: _int(data['current_seq']) ?? 0,
      role: _str(data['role']) ?? 'OWNER',
    );
  }

  @override
  Future<List<RemoteBook>> listBooks() async {
    final response = await _guard(() => dio.get<dynamic>(_books, options: _options()));
    final data = response.data;
    if (data is! List) return const [];
    return [
      for (final item in data)
        if (item is Map) _book(_asMap(item)),
    ];
  }

  @override
  Future<PushResponse> push({
    required String bookId,
    required int epoch,
    required String frozenPayloadJson,
  }) async {
    final response = await _guard(
      () => dio.post<dynamic>(
        _syncPath(bookId, 'push'),
        data: frozenPayloadJson,
        options: _options(epoch: epoch).copyWith(
          contentType: Headers.jsonContentType,
        ),
      ),
    );
    final data = _asMap(response.data);
    final results = data['results'];
    return PushResponse(
      epoch: _int(data['epoch']) ?? epoch,
      currentSeq: _int(data['current_seq']) ?? 0,
      results: [
        if (results is List)
          for (final item in results)
            if (item is Map) _pushRowResult(_asMap(item)),
      ],
    );
  }

  @override
  Future<PullPage> pull({
    required String bookId,
    required int epoch,
    required int cursor,
    int limit = 500,
  }) async {
    final data = await _get(
      _syncPath(bookId, 'pull'),
      _options(epoch: epoch),
      query: {'cursor': '$cursor', 'limit': '$limit'},
    );
    final changes = data['changes'];
    return PullPage(
      epoch: _int(data['epoch']) ?? epoch,
      changes: [
        if (changes is List)
          for (final item in changes)
            if (item is Map) _remoteRow(_asMap(item)),
      ],
      nextCursor: _int(data['next_cursor']) ?? cursor,
      highWatermark: _int(data['high_watermark']) ?? cursor,
      hasMore: data['has_more'] == true,
      forceFullResync: data['force_full_resync'] == true,
      resyncReason: _str(data['resync_reason']),
    );
  }

  @override
  Future<SnapshotPage> snapshot({
    required String bookId,
    required int epoch,
    String? cursor,
    int limit = 1000,
  }) async {
    final data = await _get(
      _syncPath(bookId, 'snapshot'),
      _options(epoch: epoch),
      query: <String, Object?>{
        'limit': '$limit',
        'cursor': ?cursor,
      },
    );
    final rows = data['rows'];
    return SnapshotPage(
      epoch: _int(data['epoch']) ?? epoch,
      snapshotWatermark: _int(data['snapshot_watermark']) ?? 0,
      rows: [
        if (rows is List)
          for (final item in rows)
            if (item is Map) _remoteRow(_asMap(item)),
      ],
      nextCursor: _str(data['next_cursor']),
      hasMore: data['has_more'] == true,
    );
  }

  @override
  Future<List<ServerConflict>> listConflicts({
    required String bookId,
    required int epoch,
    String? status,
    int? changedSinceMs,
  }) async {
    final response = await _guard(
      () => dio.get<dynamic>(
        _syncPath(bookId, 'conflicts'),
        queryParameters: {
          'status': ?status,
          if (changedSinceMs != null) 'changed_since': _iso(changedSinceMs),
        },
        options: _options(epoch: epoch),
      ),
    );
    final raw = response.data;
    final items = raw is List
        ? raw
        : (_asMap(raw)['items'] ?? _asMap(raw)['conflicts']);
    if (items is! List) return const [];
    return [
      for (final item in items)
        if (item is Map) _serverConflict(_asMap(item)),
    ];
  }

  @override
  Future<BookEventPage> listEvents({
    required String bookId,
    required int afterId,
    int limit = 100,
  }) async {
    final data = await _get(
      '$_books/$bookId/events',
      _options(),
      query: {'after_id': '$afterId', 'limit': '$limit'},
    );
    final events = data['events'];
    return BookEventPage(
      events: [
        if (events is List)
          for (final item in events)
            if (item is Map)
              BookEvent(
                id: _int(_asMap(item)['id']) ?? 0,
                type: _str(_asMap(item)['type']) ?? '',
                payload: _asMap(_asMap(item)['payload']),
                createdAtMs: _timeMs(_asMap(item)['created_at']) ?? 0,
              ),
      ],
      nextId: _int(data['next_id']) ?? afterId,
      hasMore: data['has_more'] == true,
    );
  }

  @override
  Future<ResolveConflictResult> resolveConflict({
    required String bookId,
    required int epoch,
    required ResolveConflictRequest request,
  }) async {
    final data = await _send(
      'POST',
      _syncPath(bookId, 'conflicts/${request.conflictId}/resolve'),
      _options(epoch: epoch),
      body: <String, Object?>{
        'resolution': request.resolution,
        if (request.fields != null) 'fields': request.fields,
        'expected_server_version': request.expectedServerVersion,
        'expected_open_conflict_ids': request.expectedOpenConflictIds,
      },
    );
    return ResolveConflictResult(
      conflictId: _str(data['conflict_id']) ?? request.conflictId,
      status: _str(data['status']) ?? ConflictState.resolved,
      resolution: _str(data['resolution']) ?? request.resolution,
      resolvedAtMs: _timeMs(data['resolved_at']),
      resolvedByName: _str(data['resolved_by_display_name']),
      newVersion: _int(data['new_version']) ?? _int(data['version']),
    );
  }

  @override
  Future<RestoreImpact> restoreImpact({
    required String bookId,
    required int epoch,
    required String snapshotId,
  }) async {
    final data = await _get(
      _syncPath(bookId, 'restore/impact'),
      _options(epoch: epoch),
      query: {'snapshot_id': snapshotId},
    );
    final disappear = _asMap(data['will_disappear']);
    final byMember = disappear['by_member'];
    return RestoreImpact(
      snapshotId: _str(data['snapshot_id']) ?? snapshotId,
      snapshotSeq: _int(data['snapshot_seq']) ?? 0,
      currentSeq: _int(data['current_seq']) ?? 0,
      snapshotCreatedAtMs: _timeMs(data['snapshot_created_at']),
      willDisappearCount: _int(disappear['count']) ?? 0,
      willRevertCount: _int(_asMap(data['will_revert'])['count']) ?? 0,
      willResurrectCount: _int(_asMap(data['will_resurrect'])['count']) ?? 0,
      willDisappearByMember: [
        if (byMember is List)
          for (final item in byMember)
            if (item is Map)
              RestoreImpactMember(
                userId: _str(_asMap(item)['user_id']) ?? '',
                displayName: _str(_asMap(item)['display_name']) ?? '',
                count: _int(_asMap(item)['count']) ?? 0,
              ),
      ],
      samples: [
        if (disappear['samples'] is List)
          for (final item in disappear['samples'] as List)
            if (item is Map) _asMap(item),
      ],
    );
  }

  @override
  Future<RestoreResult> restore({
    required String bookId,
    required String restoreRequestId,
    required String snapshotId,
    required int expectedEpoch,
  }) async {
    // /sync/restore 不带 X-Sync-Epoch。
    final data = await _send(
      'POST',
      _syncPath(bookId, 'restore'),
      _options(),
      body: <String, Object?>{
        'restore_request_id': restoreRequestId,
        'snapshot_id': snapshotId,
        'expected_epoch': expectedEpoch,
      },
    );
    return RestoreResult(
      newEpoch: _int(data['new_epoch']) ?? expectedEpoch + 1,
      restoredSeq: _int(data['restored_seq']) ?? 0,
      guardSnapshotId: _str(data['guard_snapshot_id']) ?? '',
      discardedRows: _int(data['discarded_rows']) ?? 0,
    );
  }

  @override
  Future<List<RemoteSnapshot>> listSnapshots({
    required String bookId,
    required int epoch,
  }) async {
    final response = await _guard(
      () => dio.get<dynamic>(
        _syncPath(bookId, 'snapshots'),
        options: _options(epoch: epoch),
      ),
    );
    final raw = response.data;
    final items = raw is List ? raw : _asMap(raw)['snapshots'];
    if (items is! List) return const [];
    return [
      for (final item in items)
        if (item is Map) _snapshot(_asMap(item)),
    ];
  }

  @override
  Future<SnapshotDownload> downloadSnapshot({
    required String bookId,
    required int epoch,
    required String snapshotId,
  }) async {
    final response = await _guard(
      () => dio.get<ResponseBody>(
        _syncPath(bookId, 'snapshots/$snapshotId/download'),
        options: _options(epoch: epoch).copyWith(responseType: ResponseType.stream),
      ),
    );
    final headers = response.headers;
    final checksum =
        headers.value('X-Checksum-Sha256') ??
        headers.value('checksum_sha256') ??
        '';
    final formatVersion =
        int.tryParse(headers.value('X-Format-Version') ?? '') ?? 1;
    final body = response.data;
    if (body == null) {
      throw const SyncApiException(
        code: SyncErrorCode.unavailable,
        message: '快照下载响应为空',
      );
    }
    return SnapshotDownload(
      bytes: body.stream,
      checksumSha256: checksum,
      formatVersion: formatVersion,
    );
  }

  // ------------------------------------------------------------------
  // 传输
  // ------------------------------------------------------------------

  Future<Map<String, Object?>> _get(
    String path,
    Options options, {
    Map<String, Object?>? query,
  }) async {
    final response = await _guard(
      () => dio.get<dynamic>(path, queryParameters: query, options: options),
    );
    return _asMap(response.data);
  }

  Future<Map<String, Object?>> _send(
    String method,
    String path,
    Options options, {
    required Map<String, Object?> body,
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

  /// 统一把 Dio 异常换成领域异常：调用方（SyncEngine）只处理 [SyncApiException]。
  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DioException catch (error) {
      throw toApiException(error);
    }
  }

  // ------------------------------------------------------------------
  // 解析
  // ------------------------------------------------------------------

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

  static String _iso(int ms) =>
      DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toIso8601String();

  static EpochChange? _epochChange(Object? value) {
    if (value is! Map) return null;
    final map = _asMap(value);
    return EpochChange(
      reason: _str(map['reason']) ?? 'RESTORE',
      changedByUserId: _str(map['changed_by_user_id']),
      changedByDisplayName: _str(map['changed_by_display_name']),
      changedAtMs: _timeMs(map['changed_at']),
      snapshotId: _str(map['snapshot_id']),
    );
  }

  static LastRestoreInfo? _lastRestore(Object? value) {
    if (value is! Map) return null;
    final map = _asMap(value);
    final requestId = _str(map['restore_request_id']);
    final toEpoch = _int(map['to_epoch']);
    if (requestId == null || toEpoch == null) return null;
    return LastRestoreInfo(restoreRequestId: requestId, toEpoch: toEpoch);
  }

  static RemoteBook _book(Map<String, Object?> json) {
    final members = json['members'];
    return RemoteBook(
      bookId: _str(json['book_id']) ?? '',
      name: _str(json['name']) ?? '',
      currency: _str(json['currency']) ?? 'CNY',
      role: _str(json['role']) ?? 'EDITOR',
      membershipStatus: _str(json['membership_status']) ?? 'ACTIVE',
      memberCount: _int(json['member_count']) ?? 1,
      epoch: _int(json['epoch']),
      currentSeq: _int(json['current_seq']),
      isDeleted: json['is_deleted'] == true,
      removedAtMs: _timeMs(json['removed_at']),
      removedBy: _str(json['removed_by']),
      members: [
        if (members is List)
          for (final item in members)
            if (item is Map)
              RemoteMember(
                userId: _str(_asMap(item)['user_id']) ?? '',
                displayName: _str(_asMap(item)['display_name']) ?? '',
                role: _str(_asMap(item)['role']) ?? 'EDITOR',
                status: _str(_asMap(item)['status']) ?? 'ACTIVE',
              ),
      ],
    );
  }

  static RemoteRow _remoteRow(Map<String, Object?> json) {
    final fields = _asMap(json['fields']);
    return RemoteRow(
      entity: SyncEntity.fromWire(_str(json['table']) ?? ''),
      id: _str(json['id']) ?? '',
      version: _int(json['version']) ?? 0,
      syncSeq: _int(json['sync_seq']),
      fields: fields,
      createdBy: _str(json['created_by']) ?? _str(fields['created_by']),
      createdByName:
          _str(json['created_by_display_name']) ??
          _str(fields['created_by_display_name']),
      updatedBy: _str(json['updated_by']) ?? _str(fields['updated_by']),
      updatedByName:
          _str(json['updated_by_display_name']) ??
          _str(fields['updated_by_display_name']),
      lastDeviceId:
          _str(json['last_device_id']) ?? _str(fields['last_device_id']),
    );
  }

  static PushRowResult _pushRowResult(Map<String, Object?> json) {
    final serverRow = json['server_row'];
    return PushRowResult(
      entity: SyncEntity.fromWire(_str(json['table']) ?? ''),
      id: _str(json['id']) ?? '',
      status: _str(json['status']) ?? '',
      reason: _str(json['reason']),
      version: _int(json['version']),
      syncSeq: _int(json['sync_seq']),
      conflictId: _str(json['conflict_id']),
      baseVersion: _int(json['base_version']),
      serverVersion: _int(json['server_version']),
      serverRow: serverRow == null ? null : _asMap(serverRow),
      detail: _str(json['detail']),
    );
  }

  static ServerConflict _serverConflict(Map<String, Object?> json) {
    final serverRow = json['server_row'];
    return ServerConflict(
      conflictId: _str(json['conflict_id']) ?? _str(json['id']) ?? '',
      entity: SyncEntity.fromWire(_str(json['entity']) ?? ''),
      rowId: _str(json['row_id']) ?? '',
      baseVersion: _int(json['base_version']) ?? 0,
      serverVersion: _int(json['server_version']) ?? 0,
      status: _str(json['status']) ?? ConflictState.open,
      serverRow: serverRow == null ? null : _asMap(serverRow),
      incomingFields: _asMap(json['incoming_fields']),
      pusherUserId: _str(json['pusher_user_id']),
      pusherDisplayName: _str(json['pusher_display_name']),
      resolution: _str(json['resolution']),
      resolvedBy: _str(json['resolved_by_display_name']) ??
          _str(json['resolved_by']),
      resolvedAtMs: _timeMs(json['resolved_at']),
      invalidatedReason: _str(json['invalidated_reason']),
      createdAtMs: _timeMs(json['created_at']) ?? 0,
      updatedAtMs: _timeMs(json['updated_at']) ?? 0,
    );
  }

  static RemoteSnapshot _snapshot(Map<String, Object?> json) {
    return RemoteSnapshot(
      id: _str(json['id']) ?? _str(json['snapshot_id']) ?? '',
      triggerType: _str(json['trigger_type']) ?? 'AUTO_DAILY',
      status: _str(json['status']) ?? 'READY',
      createdAtMs: _timeMs(json['created_at']) ?? 0,
      snapshotSeq: _int(json['snapshot_seq']),
      formatVersion: _int(json['format_version']),
      checksumSha256: _str(json['checksum_sha256']),
      rowCounts: _asMap(json['row_counts']),
    );
  }

  /// 把 Dio 异常映射成 [SyncApiException]。
  static SyncApiException toApiException(DioException error) {
    final inner = error.error;
    if (inner is SyncApiException) return inner;

    final response = error.response;
    if (response == null) {
      return SyncApiException(
        code: SyncErrorCode.network,
        message: error.message ?? '网络异常',
      );
    }

    final body = _asMap(response.data);
    final details = <String, Object?>{
      for (final entry in body.entries)
        if (entry.key != 'code' && entry.key != 'message')
          entry.key: entry.value,
    };
    return SyncApiException(
      code: _str(body['code']) ?? 'HTTP_${response.statusCode}',
      message: _str(body['message']) ?? error.message ?? '',
      statusCode: response.statusCode,
      details: details,
      retryAfterMs: retryAfterMs(response.headers),
    );
  }

  /// 解析 `Retry-After`（秒或 HTTP 日期）。
  static int? retryAfterMs(Headers headers) {
    final raw = headers.value('retry-after');
    if (raw == null) return null;
    final seconds = int.tryParse(raw.trim());
    if (seconds != null) return seconds * 1000;
    final date = DateTime.tryParse(raw);
    if (date == null) return null;
    final delta = date.toUtc().millisecondsSinceEpoch -
        DateTime.now().toUtc().millisecondsSinceEpoch;
    return delta > 0 ? delta : 0;
  }
}

/// 导出给引擎使用的 JSON 解码工具（救援导出落盘）。
String encodeJsonDocument(Map<String, Object?> document) =>
    const JsonEncoder.withIndent('  ').convert(document);
