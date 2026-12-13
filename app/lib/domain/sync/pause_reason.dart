/// 熔断原因与终态判定。纯 Dart。
library;

/// `sync_states.pause_reason` 取值。
///
/// `AUTH_REQUIRED` 是**账号级**，不落账本库（见 05 §2）。
abstract final class PauseReason {
  /// 用户进入还原预览。
  static const String restorePreview = 'RESTORE_PREVIEW';

  /// 409 EPOCH_MISMATCH：他人还原或服务端回档。硬熔断，必须走 Hard Reset。
  static const String epochMismatch = 'EPOCH_MISMATCH';

  /// 426 CLIENT_TOO_OLD。
  static const String clientTooOld = 'CLIENT_TOO_OLD';

  /// SQLITE_FULL / SQLITE_READONLY / SQLITE_IOERR。
  static const String storageFull = 'STORAGE_FULL';

  /// 重置后 Apply 仍失败。
  static const String applyFailed = 'APPLY_FAILED';

  /// 正在执行 Soft Reset（中途被杀后重启按此恢复）。
  static const String resettingSoft = 'RESETTING_SOFT';

  /// 正在执行 Hard Reset。
  static const String resettingHard = 'RESETTING_HARD';

  // —— 终态：不退避重试，且**不得渲染成冲突** ——

  static const String memberRemoved = 'MEMBER_REMOVED';
  static const String notAMember = 'NOT_A_MEMBER';
  static const String inviteNotAccepted = 'INVITE_NOT_ACCEPTED';
  static const String forbiddenRole = 'FORBIDDEN_ROLE';

  /// 注册账本时 ID 已被他人占用（409 BOOK_ID_TAKEN）。
  ///
  /// 文档的 `pauseReason` 清单未列这一项；它是**不可重试**的阻断态，
  /// 放在这里以便 UI 引导「换 ID 或放弃」，而不是反复重试注册。
  static const String bookIdTaken = 'BOOK_ID_TAKEN';

  /// 账号级：Refresh Token 失效，需要重新登录。不落账本库。
  static const String authRequired = 'AUTH_REQUIRED';

  /// 终态集合：这些原因下该账本**不再有任何自动 Push / Pull**。
  static const Set<String> terminal = {
    memberRemoved,
    notAMember,
    inviteNotAccepted,
    forbiddenRole,
    bookIdTaken,
  };

  /// 重置进行中：重启后必须重跑对应模式的重置流程（流程本身幂等）。
  static const Set<String> resetting = {resettingSoft, resettingHard};

  static bool isTerminal(String? reason) =>
      reason != null && terminal.contains(reason);
}

/// 服务端错误码（`{ code, message, ... }`）。
abstract final class SyncErrorCode {
  static const String unauthorized = 'UNAUTHORIZED';
  static const String notAMember = 'NOT_A_MEMBER';
  static const String memberRemoved = 'MEMBER_REMOVED';
  static const String inviteNotAccepted = 'INVITE_NOT_ACCEPTED';
  static const String forbiddenRole = 'FORBIDDEN_ROLE';
  static const String quotaExceeded = 'QUOTA_EXCEEDED';
  static const String bookNotFound = 'BOOK_NOT_FOUND';
  static const String epochMismatch = 'EPOCH_MISMATCH';
  static const String conflictSetChanged = 'CONFLICT_SET_CHANGED';
  static const String bookIdTaken = 'BOOK_ID_TAKEN';
  static const String payloadTooLarge = 'PAYLOAD_TOO_LARGE';
  static const String batchIdReused = 'BATCH_ID_REUSED';
  static const String clientTooOld = 'CLIENT_TOO_OLD';
  static const String rateLimited = 'RATE_LIMITED';
  static const String unavailable = 'UNAVAILABLE';

  /// 无 HTTP 响应（超时、断网、DNS）。
  static const String network = 'NETWORK';

  /// Refresh Token 失效（账号级）。
  static const String authRequired = 'AUTH_REQUIRED';
}
