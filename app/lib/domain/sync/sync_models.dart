/// 同步接口的数据传输对象。纯 Dart，不依赖任何网络库。
library;

import 'sync_entity.dart';

/// Push 逐行结果状态。
abstract final class PushRowStatus {
  static const String accepted = 'ACCEPTED';
  static const String conflict = 'CONFLICT';
  static const String rejected = 'REJECTED';
}

/// Push 逐行结果原因。
abstract final class PushRowReason {
  static const String versionMismatch = 'VERSION_MISMATCH';
  static const String gone = 'GONE';
  static const String validationFailed = 'VALIDATION_FAILED';
  static const String missingParent = 'MISSING_PARENT';
  static const String forbiddenEntity = 'FORBIDDEN_ENTITY';
  static const String crossBookReference = 'CROSS_BOOK_REFERENCE';
}

/// Push 响应中的一行结果。
class PushRowResult {
  const PushRowResult({
    required this.entity,
    required this.id,
    required this.status,
    this.reason,
    this.version,
    this.syncSeq,
    this.conflictId,
    this.baseVersion,
    this.serverVersion,
    this.serverRow,
    this.detail,
  });

  final SyncEntity entity;
  final String id;

  /// ACCEPTED / CONFLICT / REJECTED。
  final String status;

  /// CONFLICT / REJECTED 的细分原因。
  final String? reason;

  /// ACCEPTED 后的新 `version`。
  final int? version;

  final int? syncSeq;

  /// CONFLICT / VERSION_MISMATCH 的服务端工单 ID（后续 resolve 的凭据）。
  final String? conflictId;

  final int? baseVersion;
  final int? serverVersion;

  /// 服务端行快照（含 `version` / `updated_by` / `updated_by_display_name` /
  /// `updated_at` / `last_device_id`）；GONE 时为 null。
  final Map<String, Object?>? serverRow;

  final String? detail;

  bool get isAccepted => status == PushRowStatus.accepted;
  bool get isConflict => status == PushRowStatus.conflict;
  bool get isRejected => status == PushRowStatus.rejected;
}

/// Push 响应。
class PushResponse {
  const PushResponse({
    required this.epoch,
    required this.currentSeq,
    required this.results,
  });

  final int epoch;
  final int currentSeq;
  final List<PushRowResult> results;
}

/// 服务端行快照（Pull / Snapshot）。
class RemoteRow {
  const RemoteRow({
    required this.entity,
    required this.id,
    required this.version,
    required this.fields,
    this.syncSeq,
    this.createdBy,
    this.createdByName,
    this.updatedBy,
    this.updatedByName,
    this.lastDeviceId,
  });

  final SyncEntity entity;
  final String id;
  final int version;
  final int? syncSeq;

  /// 同步字段（`fields` 中出现的键才会被写入）。
  final Map<String, Object?> fields;

  // —— 归属：服务端写入，客户端只读不上传 ——
  final String? createdBy;
  final String? createdByName;
  final String? updatedBy;
  final String? updatedByName;
  final String? lastDeviceId;

  bool get isDeleted => fields['is_deleted'] == true;
}

/// Pull 一页。
class PullPage {
  const PullPage({
    required this.epoch,
    required this.changes,
    required this.nextCursor,
    required this.highWatermark,
    required this.hasMore,
    this.forceFullResync = false,
    this.resyncReason,
  });

  final int epoch;
  final List<RemoteRow> changes;
  final int nextCursor;
  final int highWatermark;
  final bool hasMore;

  /// 游标过期（CURSOR_EXPIRED）或超前（CURSOR_AHEAD）：必须走 Soft Reset。
  final bool forceFullResync;

  /// CURSOR_EXPIRED / CURSOR_AHEAD。
  final String? resyncReason;
}

/// Snapshot 一页。
class SnapshotPage {
  const SnapshotPage({
    required this.epoch,
    required this.snapshotWatermark,
    required this.rows,
    required this.hasMore,
    this.nextCursor,
  });

  final int epoch;

  /// 快照**起始**水位：`last_sync_seq` 必须取它，而不是已下载行的最大 seq。
  final int snapshotWatermark;

  final List<RemoteRow> rows;

  /// 不透明分页游标；`hasMore = false` 时为 null。
  final String? nextCursor;

  final bool hasMore;
}

/// 服务端冲突工单。
class ServerConflict {
  const ServerConflict({
    required this.conflictId,
    required this.entity,
    required this.rowId,
    required this.baseVersion,
    required this.serverVersion,
    required this.status,
    required this.createdAtMs,
    required this.updatedAtMs,
    this.serverRow,
    this.incomingFields = const {},
    this.pusherUserId,
    this.pusherDisplayName,
    this.resolution,
    this.resolvedBy,
    this.resolvedAtMs,
    this.invalidatedReason,
  });

  final String conflictId;
  final SyncEntity entity;
  final String rowId;
  final int baseVersion;
  final int serverVersion;

  /// OPEN / RESOLVED / INVALIDATED。
  final String status;

  final Map<String, Object?>? serverRow;
  final Map<String, Object?> incomingFields;
  final String? pusherUserId;
  final String? pusherDisplayName;
  final String? resolution;
  final String? resolvedBy;
  final int? resolvedAtMs;
  final String? invalidatedReason;
  final int createdAtMs;
  final int updatedAtMs;

  bool get isOpen => status == ConflictState.open;
}

/// 冲突工单状态（与服务端三态一致）。
abstract final class ConflictState {
  static const String open = 'OPEN';
  static const String resolved = 'RESOLVED';
  static const String invalidated = 'INVALIDATED';
}

/// 冲突工单种类。
abstract final class ConflictKind {
  static const String versionMismatch = 'VERSION_MISMATCH';
  static const String gone = 'GONE';
  static const String orphaned = 'ORPHANED';
}

/// 冲突消解方式。
abstract final class ConflictResolution {
  static const String keepServer = 'KEEP_SERVER';
  static const String keepIncoming = 'KEEP_INCOMING';
  static const String merged = 'MERGED';

  /// 本地细分：GONE + 以新 UUID 重建。
  static const String recreated = 'RECREATED';

  /// 本地细分：GONE + 放弃。
  static const String discarded = 'DISCARDED';
}

/// 消解冲突请求。
class ResolveConflictRequest {
  const ResolveConflictRequest({
    required this.conflictId,
    required this.resolution,
    required this.expectedServerVersion,
    required this.expectedOpenConflictIds,
    this.fields,
  });

  final String conflictId;

  /// KEEP_SERVER / KEEP_INCOMING / MERGED。
  final String resolution;

  /// KEEP_INCOMING / MERGED 必填。
  final Map<String, Object?>? fields;

  final int expectedServerVersion;

  /// 该行**全部** OPEN 冲突，必须一并处理（否则 409 CONFLICT_SET_CHANGED）。
  final List<String> expectedOpenConflictIds;
}

/// 消解冲突结果。
class ResolveConflictResult {
  const ResolveConflictResult({
    required this.conflictId,
    required this.status,
    this.resolution,
    this.resolvedAtMs,
    this.resolvedByName,
    this.newVersion,
  });

  final String conflictId;
  final String status;
  final String? resolution;
  final int? resolvedAtMs;
  final String? resolvedByName;

  /// KEEP_INCOMING / MERGED 时服务端写入后的新版本号。
  final int? newVersion;
}

/// 账本事件。
class BookEvent {
  const BookEvent({
    required this.id,
    required this.type,
    required this.createdAtMs,
    this.payload = const {},
  });

  final int id;

  /// CONFLICT_OPENED / CONFLICT_RESOLVED / MEMBER_JOINED / MEMBER_LEFT /
  /// MEMBER_REMOVED / OWNER_TRANSFERRED / EPOCH_CHANGED / BOOK_DELETED。
  final String type;

  final Map<String, Object?> payload;
  final int createdAtMs;
}

/// 事件一页。
class BookEventPage {
  const BookEventPage({
    required this.events,
    required this.nextId,
    required this.hasMore,
  });

  final List<BookEvent> events;
  final int nextId;
  final bool hasMore;
}

/// 事件类型。
abstract final class BookEventType {
  static const String conflictOpened = 'CONFLICT_OPENED';
  static const String conflictResolved = 'CONFLICT_RESOLVED';
  static const String memberJoined = 'MEMBER_JOINED';
  static const String memberLeft = 'MEMBER_LEFT';
  static const String memberRemoved = 'MEMBER_REMOVED';
  static const String ownerTransferred = 'OWNER_TRANSFERRED';
  static const String epochChanged = 'EPOCH_CHANGED';
  static const String bookDeleted = 'BOOK_DELETED';
}

/// 账本成员。
class RemoteMember {
  const RemoteMember({
    required this.userId,
    required this.displayName,
    required this.role,
    required this.status,
  });

  final String userId;
  final String displayName;
  final String role;
  final String status;
}

/// `GET /api/v1/books` 的一项。
class RemoteBook {
  const RemoteBook({
    required this.bookId,
    required this.name,
    required this.currency,
    required this.role,
    required this.membershipStatus,
    required this.memberCount,
    this.epoch,
    this.currentSeq,
    this.isDeleted = false,
    this.removedAtMs,
    this.removedBy,
    this.members = const [],
  });

  final String bookId;
  final String name;
  final String currency;
  final String role;
  final String membershipStatus;
  final int memberCount;
  final int? epoch;
  final int? currentSeq;
  final bool isDeleted;
  final int? removedAtMs;
  final String? removedBy;
  final List<RemoteMember> members;

  /// 退出 / 被移除 / 账本已删除：本机转只读副本，不再有任何云端读写。
  bool get isReadOnly =>
      isDeleted ||
      membershipStatus == 'LEFT' ||
      membershipStatus == 'REMOVED';
}

/// 账本注册结果。
class BookRegistrationResult {
  const BookRegistrationResult({
    required this.bookId,
    required this.epoch,
    required this.currentSeq,
    required this.role,
  });

  final String bookId;
  final int epoch;
  final int currentSeq;
  final String role;
}

/// 纪元变更说明（409 文案的数据来源）。
class EpochChange {
  const EpochChange({
    required this.reason,
    this.changedByUserId,
    this.changedByDisplayName,
    this.changedAtMs,
    this.snapshotId,
  });

  /// RESTORE / PITR。
  final String reason;
  final String? changedByUserId;
  final String? changedByDisplayName;
  final int? changedAtMs;
  final String? snapshotId;
}

/// 最近一次还原记录（用于客户端还原请求超时后的幂等恢复）。
class LastRestoreInfo {
  const LastRestoreInfo({
    required this.restoreRequestId,
    required this.toEpoch,
  });

  final String restoreRequestId;
  final int toEpoch;
}

/// `GET /books/{book_id}/sync/state`。
class ServerSyncState {
  const ServerSyncState({
    required this.bookId,
    required this.epoch,
    required this.currentSeq,
    required this.minValidSeq,
    required this.role,
    required this.memberCount,
    this.lastEpochChange,
    this.lastRestore,
  });

  final String bookId;
  final int epoch;
  final int currentSeq;
  final int minValidSeq;
  final String role;
  final int memberCount;
  final EpochChange? lastEpochChange;
  final LastRestoreInfo? lastRestore;
}

/// 还原影响面预览。
class RestoreImpact {
  const RestoreImpact({
    required this.snapshotId,
    required this.snapshotSeq,
    required this.currentSeq,
    required this.willDisappearCount,
    required this.willRevertCount,
    required this.willResurrectCount,
    this.willDisappearByMember = const [],
    this.samples = const [],
    this.snapshotCreatedAtMs,
  });

  final String snapshotId;
  final int snapshotSeq;
  final int currentSeq;
  final int? snapshotCreatedAtMs;

  /// 还原后不再出现的行数（快照中不存在且当前存活）。
  final int willDisappearCount;

  /// 还原后回退到旧版本的行数。
  final int willRevertCount;

  /// 还原后会复活的行数。
  final int willResurrectCount;

  /// 按 `updated_by` 分组的将被丢弃修改。
  final List<RestoreImpactMember> willDisappearByMember;

  /// 最多 20 条摘要。
  final List<Map<String, Object?>> samples;
}

/// 将被丢弃修改的成员分组。
class RestoreImpactMember {
  const RestoreImpactMember({
    required this.userId,
    required this.displayName,
    required this.count,
  });

  final String userId;
  final String displayName;
  final int count;
}

/// 还原结果。
class RestoreResult {
  const RestoreResult({
    required this.newEpoch,
    required this.restoredSeq,
    required this.guardSnapshotId,
    required this.discardedRows,
  });

  final int newEpoch;
  final int restoredSeq;
  final String guardSnapshotId;
  final int discardedRows;
}

/// 云端快照元数据。
class RemoteSnapshot {
  const RemoteSnapshot({
    required this.id,
    required this.triggerType,
    required this.status,
    required this.createdAtMs,
    this.snapshotSeq,
    this.formatVersion,
    this.checksumSha256,
    this.rowCounts = const {},
  });

  final String id;

  /// AUTO_DAILY / MANUAL / PRE_RESTORE_GUARD / CLIENT_UPLOAD。
  final String triggerType;

  /// PENDING / READY / FAILED / EXPIRED。
  final String status;

  final int createdAtMs;
  final int? snapshotSeq;
  final int? formatVersion;
  final String? checksumSha256;
  final Map<String, Object?> rowCounts;
}

/// 快照文件下载（密文流 + 校验和 + 格式版本）。
class SnapshotDownload {
  const SnapshotDownload({
    required this.bytes,
    required this.checksumSha256,
    required this.formatVersion,
  });

  /// 密文字节流（服务端 AES-256-GCM：12 字节 IV ‖ 密文 ‖ tag）。
  final Stream<List<int>> bytes;
  final String checksumSha256;
  final int formatVersion;
}
