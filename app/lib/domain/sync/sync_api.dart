/// 同步接口抽象。纯 Dart：实现放在 `lib/data/remote/`。
///
/// 契约以 `docs/sync/02-sync-protocol.md` 为准。所有接口位于
/// `/api/v1/books/{book_id}/sync/*`（账本注册与列表除外）。
library;

import 'sync_models.dart';

/// 同步协议版本（`X-Sync-Protocol`）。从 1 开始就是多人语义。
const int kSyncProtocolVersion = 1;

/// 同步接口错误。
///
/// 403（权限失败）与 409（纪元 / 冲突集变化）必须走**不同通道**：
/// 权限失败是终态，不开冲突工单、不退避重试。
class SyncApiException implements Exception {
  const SyncApiException({
    required this.code,
    required this.message,
    this.statusCode,
    this.details = const {},
    this.retryAfterMs,
  });

  /// 服务端 `code`，或本地合成的 `NETWORK` / `AUTH_REQUIRED`。
  final String code;

  final String message;

  /// HTTP 状态码；无响应（超时 / 断网）时为 null。
  final int? statusCode;

  /// 错误体里的扩展字段（`server_epoch` / `last_epoch_change` /
  /// `removed_at` / `removed_by` / `lock_timeout` 等）。
  final Map<String, Object?> details;

  /// `Retry-After` 换算成毫秒。
  final int? retryAfterMs;

  bool get isNetwork => statusCode == null;

  /// 401：走 token 刷新，**不落库**。
  bool get isUnauthorized => statusCode == 401;

  /// 403：成员资格 / 角色失败，**终态**。
  bool get isForbidden => statusCode == 403;

  bool get isNotFound => statusCode == 404;

  /// 409：纪元不一致或冲突集已变。
  bool get isConflictStatus => statusCode == 409;

  /// 429 / 5xx：可退避重试。
  bool get isRetryable =>
      isNetwork ||
      statusCode == 429 ||
      statusCode == 500 ||
      statusCode == 502 ||
      statusCode == 503 ||
      statusCode == 504;

  @override
  String toString() =>
      'SyncApiException($code, status=$statusCode): $message';
}

/// 同步接口。
abstract interface class SyncApi {
  /// `GET /books/{book_id}/sync/state`：不校验纪元，但做成员校验。
  Future<ServerSyncState> fetchState(String bookId);

  /// `POST /api/v1/books`：注册账本。**不允许 Push 隐式建账**。
  Future<BookRegistrationResult> registerBook({
    required String bookId,
    required String name,
    required String currency,
    String? icon,
    int? sortOrder,
    int? createdAtMs,
    int? updatedAtMs,
  });

  /// `GET /api/v1/books`：刷新本地目录（角色 / 成员状态 / 只读标记）。
  Future<List<RemoteBook>> listBooks();

  /// `POST /books/{book_id}/sync/push`。
  ///
  /// [frozenPayloadJson] 是**冻结在 `sync_outbox` 的请求体原文**：重试必须
  /// 逐字节相同（同一 `batch_id`），因此这里直接发送原始字符串，不重新序列化。
  Future<PushResponse> push({
    required String bookId,
    required int epoch,
    required String frozenPayloadJson,
  });

  /// `GET /books/{book_id}/sync/pull`。
  Future<PullPage> pull({
    required String bookId,
    required int epoch,
    required int cursor,
    int limit = 500,
  });

  /// `GET /books/{book_id}/sync/snapshot`。
  Future<SnapshotPage> snapshot({
    required String bookId,
    required int epoch,
    String? cursor,
    int limit = 1000,
  });

  /// `GET /books/{book_id}/sync/conflicts`：`status` 与 `changed_since` 二选一。
  Future<List<ServerConflict>> listConflicts({
    required String bookId,
    required int epoch,
    String? status,
    int? changedSinceMs,
  });

  /// `GET /books/{book_id}/events`。
  Future<BookEventPage> listEvents({
    required String bookId,
    required int afterId,
    int limit = 100,
  });

  /// `POST /books/{book_id}/sync/conflicts/{conflict_id}/resolve`。
  Future<ResolveConflictResult> resolveConflict({
    required String bookId,
    required int epoch,
    required ResolveConflictRequest request,
  });

  /// `GET /books/{book_id}/sync/restore/impact`。
  Future<RestoreImpact> restoreImpact({
    required String bookId,
    required int epoch,
    required String snapshotId,
  });

  /// `POST /books/{book_id}/sync/restore`：仅 OWNER。
  Future<RestoreResult> restore({
    required String bookId,
    required String restoreRequestId,
    required String snapshotId,
    required int expectedEpoch,
  });

  /// `GET /books/{book_id}/sync/snapshots`。
  Future<List<RemoteSnapshot>> listSnapshots({
    required String bookId,
    required int epoch,
  });

  /// `GET /books/{book_id}/sync/snapshots/{id}/download`：流式返回文件 + 校验和。
  Future<SnapshotDownload> downloadSnapshot({
    required String bookId,
    required int epoch,
    required String snapshotId,
  });
}

/// 访问令牌存取（由应用层注入，值不落本仓库）。
abstract interface class SyncTokenStore {
  Future<String?> accessToken();
  Future<String?> refreshToken();
  Future<void> save({required String accessToken, required String refreshToken});
  Future<void> clear();
}

/// Refresh Token 轮换刷新。**必须单飞**：同一 token 并发使用第二次会被
/// 服务端判定为泄露，整条登录会话作废。
abstract interface class SyncAuthRefresher {
  /// 刷新成功返回 true；失败（需要重新登录）返回 false。
  Future<bool> refresh();
}
