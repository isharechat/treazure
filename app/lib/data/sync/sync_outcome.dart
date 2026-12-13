/// 一轮同步的结果。纯 Dart。
library;

import '../../domain/sync/sync_trigger.dart';

/// 单本账本一轮同步的结果（同时是结构化日志的数据来源）。
class SyncRoundResult {
  const SyncRoundResult({
    required this.session,
    required this.trigger,
    required this.bookId,
    required this.epoch,
    required this.role,
    required this.cursorFrom,
    required this.cursorTo,
    required this.pushed,
    required this.accepted,
    required this.conflicts,
    required this.rejected,
    required this.pulled,
    required this.openConflicts,
    required this.durationMs,
    this.error,
    this.skippedReason,
    this.pausedReason,
  });

  /// 本轮未执行（租约被占、熔断、成员非 ACTIVE、账号级 AUTH_REQUIRED）。
  factory SyncRoundResult.skipped({
    required String session,
    required SyncTrigger trigger,
    required String bookId,
    required String reason,
    int durationMs = 0,
  }) {
    return SyncRoundResult(
      session: session,
      trigger: trigger,
      bookId: bookId,
      epoch: 0,
      role: 'UNKNOWN',
      cursorFrom: 0,
      cursorTo: 0,
      pushed: 0,
      accepted: 0,
      conflicts: 0,
      rejected: 0,
      pulled: 0,
      openConflicts: 0,
      durationMs: durationMs,
      skippedReason: reason,
    );
  }

  final String session;
  final SyncTrigger trigger;
  final String bookId;
  final int epoch;
  final String role;
  final int cursorFrom;
  final int cursorTo;
  final int pushed;
  final int accepted;
  final int conflicts;
  final int rejected;
  final int pulled;
  final int openConflicts;
  final int durationMs;
  final String? error;

  /// 跳过原因。
  final String? skippedReason;

  /// 本轮结束后该账本的熔断原因（若有）。
  final String? pausedReason;

  bool get skipped => skippedReason != null;
}

/// 409 后的对齐选择（`06` §6）。
enum EpochAlignmentChoice {
  /// 导出本机未同步记录并对齐云端（推荐）。
  exportAndAlign,

  /// 放弃本机未同步修改并对齐云端。
  discardAndAlign,

  /// 仅将离线**新建**的存活账单带入新纪元。
  keepNewOnly,
}

/// 对齐结果。
class EpochAlignmentResult {
  const EpochAlignmentResult({
    required this.targetEpoch,
    this.rescueExport,
    this.carriedOverIds = const [],
    this.rejectedCarryOver = const {},
  });

  final int targetEpoch;

  /// `exportAndAlign` 时生成的救援导出内容（由调用方落盘）。
  final Map<String, Object?>? rescueExport;

  /// `keepNewOnly` 时以新 UUID 写入新纪元的行 ID。
  final List<String> carriedOverIds;

  /// 引用失效、需要用户重新选择目标账户 / 分类的原始行 ID → 缺失字段。
  final Map<String, List<String>> rejectedCarryOver;
}

/// 冲突消解结果。
class ConflictResolveOutcome {
  const ConflictResolveOutcome({
    required this.resolved,
    this.requiresReconfirmation = false,
    this.recreatedRowId,
    this.detail,
  });

  /// 消解是否已生效。
  final bool resolved;

  /// resolve 返回 `409 CONFLICT_SET_CHANGED`：**不得自动重试**，
  /// 必须刷新后由用户重新确认。
  final bool requiresReconfirmation;

  /// 「两个都保留」时新建的对端版本行 ID。
  final String? recreatedRowId;

  final String? detail;
}

/// 还原预览准备结果（独立只读预览库已落盘，UI 可只读挂载）。
class RestorePreviewResult {
  const RestorePreviewResult({
    required this.snapshotId,
    required this.previewFilePath,
    required this.epoch,
    required this.snapshotSeq,
    required this.formatVersion,
  });

  final String snapshotId;
  final String previewFilePath;
  final int epoch;
  final int snapshotSeq;
  final int formatVersion;
}

/// 确认还原结果（服务端已原子还原，本机已 Hard Reset 到 `newEpoch`）。
class RestoreConfirmResult {
  const RestoreConfirmResult({
    required this.restoreRequestId,
    required this.newEpoch,
    required this.restoredSeq,
    required this.guardSnapshotId,
    required this.discardedRows,
  });

  final String restoreRequestId;
  final int newEpoch;
  final int restoredSeq;
  final String guardSnapshotId;
  final int discardedRows;
}
