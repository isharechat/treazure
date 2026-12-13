/// SyncDao 的返回结构。纯 Dart。
library;

import '../../domain/sync/sync_entity.dart';

/// 收敛后的种子冲突：本地不开工单，但仍须调 `resolve(KEEP_SERVER)` 关掉服务端工单。
class SeedConflictToResolve {
  const SeedConflictToResolve({
    required this.conflictId,
    required this.entity,
    required this.rowId,
    required this.serverVersion,
  });

  final String conflictId;
  final SyncEntity entity;
  final String rowId;
  final int serverVersion;
}

/// Push 响应单事务回写的统计。
class PushApplySummary {
  const PushApplySummary({
    this.pushed = 0,
    this.accepted = 0,
    this.conflicts = 0,
    this.rejected = 0,
    this.convergedSeeds = 0,
    this.goneTickets = 0,
    this.serverConflictsToResolve = const [],
    this.forbiddenEntity = false,
    this.crossBookDefects = const [],
  });

  /// 批次内行数。
  final int pushed;

  /// ACCEPTED 行数。
  final int accepted;

  /// 开冲突工单的行数（VERSION_MISMATCH）。
  final int conflicts;

  /// 置 `sync_status = 3` 的行数。
  final int rejected;

  /// 种子冲突内容一致、直接采用服务端版本的行数（不开本地工单）。
  final int convergedSeeds;

  /// GONE 工单数。
  final int goneTickets;

  /// 收敛后仍须调 `resolve(KEEP_SERVER)` 关掉的服务端工单。
  final List<SeedConflictToResolve> serverConflictsToResolve;

  /// 出现 `REJECTED / FORBIDDEN_ENTITY`：角色缓存可能已过期，须刷新目录。
  final bool forbiddenEntity;

  /// `REJECTED / CROSS_BOOK_REFERENCE`：客户端缺陷，写本地结构化日志。
  final List<String> crossBookDefects;
}

/// Inbox 单事务 Apply 的统计。
class InboxApplySummary {
  const InboxApplySummary({
    required this.inserted,
    required this.updated,
    required this.skipped,
    required this.nextCursor,
  });

  final int inserted;
  final int updated;

  /// 版本号幂等跳过 / 本地非 SYNCED 不覆盖 / 本地从未拥有过的账单墓碑。
  final int skipped;

  final int nextCursor;

  int get pulled => inserted + updated;
}

/// 冲突与事件增量刷新的统计。
class ConflictRefreshSummary {
  const ConflictRefreshSummary({
    this.upserted = 0,
    this.vanished = 0,
    this.unfrozenRows = 0,
    this.openTickets = 0,
  });

  final int upserted;

  /// 工单在服务端已消失（被他人消解 / 还原后 INVALIDATED）。
  final int vanished;

  /// 解冻的业务行数。
  final int unfrozenRows;

  /// 刷新后本地 OPEN 工单数。
  final int openTickets;
}

/// 本机未同步状态统计（Hard Reset 二次确认 / 409 对齐页 / 「待处理」列表）。
class UnsyncedSummary {
  const UnsyncedSummary({
    required this.byEntity,
    required this.hasOutboxBatch,
    required this.openTickets,
  });

  final Map<SyncEntity, int> byEntity;
  final bool hasOutboxBatch;
  final int openTickets;

  int get unsyncedRows =>
      byEntity.values.fold(0, (sum, value) => sum + value);

  bool get hasUnsynced => unsyncedRows > 0 || hasOutboxBatch;
}

/// 救援导出（Hard Reset / 409 对齐前必须先导出）。
class RescueExport {
  const RescueExport({
    required this.document,
    required this.unsyncedRows,
    required this.openTickets,
    required this.hasOutboxBatch,
  });

  /// 可直接 `jsonEncode` 的导出内容。
  final Map<String, Object?> document;

  final int unsyncedRows;
  final int openTickets;
  final bool hasOutboxBatch;
}

/// 冲突行上的动作被拒绝（安全拒绝，绝不静默丢数据）。
class ConflictActionException implements Exception {
  const ConflictActionException(this.message);

  final String message;

  @override
  String toString() => 'ConflictActionException: $message';
}
