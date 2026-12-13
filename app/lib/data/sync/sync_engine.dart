/// 同步引擎：生命周期、单飞、租约、Push / Pull、熔断状态机、退避、
/// Soft / Hard Reset、还原预览与 409 对齐。
///
/// 硬规则（`docs/sync/05`）：
/// - 熔断优先：`syncPaused = true` 时除用户显式发起的重置 / 还原外，
///   该账本任何自动调度都不得发出 Push / Pull；
/// - 下载阶段绝不改动业务表；写入与游标推进同事务；
/// - 403 是**终态**：不退避重试、不开冲突工单、不渲染成冲突；
/// - 纪元变更后绝不 Soft Reset、绝不重放 `base_version > 0` 的修改。
library;

import 'dart:async';
import 'dart:io';
import 'dart:math';

import '../local/app_database.dart';
import '../local/connection/connection_manager.dart';
import '../local/connection/native_connection.dart';
import '../local/daos/sync_dao.dart';
import '../local/registry_database.dart';
import '../../core/logging/structured_log.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/seed/seed_ids.dart';
import '../../domain/sync/pause_reason.dart';
import '../../domain/sync/sync_api.dart';
import '../../domain/sync/sync_backoff.dart';
import '../../domain/sync/sync_entity.dart';
import '../../domain/sync/sync_models.dart';
import '../../domain/sync/sync_trigger.dart';
import 'restore_preview.dart';
import 'row_codec.dart';
import 'sync_catalog.dart';
import 'sync_outcome.dart';
import 'sync_results.dart';

/// 账本库提供者：引擎不直接依赖 `path_provider`，便于测试注入。
abstract interface class SyncDatabaseProvider {
  Future<AppDatabase> open(String userId, String bookId);

  /// 一轮同步结束后释放连接（UI 常驻账本由调用方 pin 住，不关闭）。
  Future<void> release(String userId, String bookId);
}

/// [LocalDatabaseManager] 的适配：未 pin 的账本同步完即关。
class LocalDatabaseProvider implements SyncDatabaseProvider {
  LocalDatabaseProvider(this.manager);

  final LocalDatabaseManager manager;
  final Set<String> _pinned = <String>{};

  /// UI 当前常驻的账本：同步完不关闭连接。
  void pin(String userId, String bookId) => _pinned.add('$userId/$bookId');

  void unpin(String userId, String bookId) => _pinned.remove('$userId/$bookId');

  @override
  Future<AppDatabase> open(String userId, String bookId) =>
      manager.openBook(userId, bookId);

  @override
  Future<void> release(String userId, String bookId) async {
    if (_pinned.contains('$userId/$bookId')) return;
    await manager.closeBook(userId, bookId);
  }
}

/// 同步引擎。
class SyncEngine {
  SyncEngine({
    required this.api,
    required this.databases,
    required this.openRegistry,
    required this.log,
    required this.deviceId,
    String? leaseOwner,
    int Function()? clock,
    this.random,
    this.backoff = const SyncBackoff(),
    this.maxPushRounds = 10,
    this.maxPullPages = 1000,
    Future<File> Function(String userId, String bookId)? previewFileProvider,
    this.snapshotEncryptionKey,
    this.maxSnapshotFormatVersion = RestorePreviewHelper.maxSupportedFormatVersion,
  }) : leaseOwner = leaseOwner ?? 'engine-$deviceId',
       _clock = clock ?? _systemClock,
       _previewFileProvider = previewFileProvider ?? previewDatabaseFile;

  final SyncApi api;
  final SyncDatabaseProvider databases;

  /// 目录库工厂（纯本地，不同步）。
  final Future<RegistryDatabase> Function(String userId) openRegistry;

  final LocalStructuredLog log;

  /// 安装级设备 ID（`X-Device-Id`）。
  final String deviceId;

  /// 同步租约持有者标识。
  final String leaseOwner;

  final SyncBackoff backoff;

  /// 单轮最多 Push 轮数（直到无脏数据）。
  final int maxPushRounds;

  /// 单轮最多 Pull 页数（防死循环）。
  final int maxPullPages;

  final int Function() _clock;

  /// 退避抖动随机源（测试注入固定种子）。
  final Random? random;

  final Future<File> Function(String userId, String bookId) _previewFileProvider;

  /// 快照解密密钥（32 字节 AES-256-GCM；为 null 时按明文 JSON 解析）。
  final List<int>? snapshotEncryptionKey;

  /// 支持的最高快照格式版本。
  final int maxSnapshotFormatVersion;

  static int _systemClock() => DateTime.now().toUtc().millisecondsSinceEpoch;

  int get _now => _clock();

  final Map<String, Future<SyncRoundResult>> _inflight =
      <String, Future<SyncRoundResult>>{};
  final Map<String, Future<void>> _bookLocks = <String, Future<void>>{};
  final Map<String, Timer> _debounce = <String, Timer>{};

  Timer? _periodicTimer;
  int? _lastLogPruneMs;

  /// 账号级 `AUTH_REQUIRED`：按 userId 隔离并落目录库（`05 §2`），停止该账号全部调度。
  final Set<String> _authRequiredUsers = <String>{};
  final Set<String> _authClearedUsers = <String>{};
  final Set<String> _knownUserIds = <String>{};

  bool get authRequired => _authRequiredUsers.isNotEmpty;

  bool isAuthRequiredFor(String userId) => _authRequiredUsers.contains(userId);

  /// 重新登录成功后调用，恢复该账号调度并清除目录库持久化暂停态。
  Future<void> clearAuthRequired({String? userId}) async {
    final targets = <String>{
      ?userId,
      if (userId == null) ?_activeUserId,
      if (userId == null) ..._knownUserIds,
      if (userId == null) ..._authRequiredUsers,
    };
    for (final targetUser in targets) {
      _authRequiredUsers.remove(targetUser);
      _authClearedUsers.add(targetUser);
      final registry = await openRegistry(targetUser);
      await SyncCatalogStore(
        registry,
        clock: _clock,
      ).setAuthRequired(targetUser, required: false);
    }
  }

  Future<bool> _isAuthPaused(String userId) async {
    _knownUserIds.add(userId);
    if (_authRequiredUsers.contains(userId)) return true;
    if (_authClearedUsers.contains(userId)) return false;
    final registry = await openRegistry(userId);
    final persisted = await SyncCatalogStore(
      registry,
      clock: _clock,
    ).isAuthRequired(userId);
    if (persisted) {
      _authRequiredUsers.add(userId);
    }
    return persisted;
  }

  Future<void> _markAuthRequired(String userId) async {
    _knownUserIds.add(userId);
    _authRequiredUsers.add(userId);
    _authClearedUsers.remove(userId);
    final registry = await openRegistry(userId);
    await SyncCatalogStore(
      registry,
      clock: _clock,
    ).setAuthRequired(userId, required: true);
  }

  // ------------------------------------------------------------------
  // 生命周期
  // ------------------------------------------------------------------

  /// 启动前台定时同步（每 5 分钟）。
  void start({Duration interval = const Duration(minutes: 5)}) {
    _periodicTimer?.cancel();
    _periodicTimer = Timer.periodic(interval, (_) {
      final userId = _activeUserId;
      if (userId == null) return;
      unawaited(syncAll(userId, trigger: SyncTrigger.periodic));
    });
  }

  void stop() {
    _periodicTimer?.cancel();
    _periodicTimer = null;
    for (final timer in _debounce.values) {
      timer.cancel();
    }
    _debounce.clear();
  }

  /// 等待全部在途同步 / 重置 / 还原操作完成（生命周期退出或测试清理用）。
  Future<void> drain() async {
    while (_bookLocks.isNotEmpty) {
      await Future.wait(_bookLocks.values.toList());
    }
  }

  String? _activeUserId;

  /// 记录当前登录用户（定时触发用）。
  void setActiveUser(String? userId) => _activeUserId = userId;

  /// App 回到前台：立即一轮，遍历全部 ACTIVE 账本。
  Future<List<SyncRoundResult>> onForeground(String userId) =>
      syncAll(userId, trigger: SyncTrigger.foreground);

  /// 网络恢复：立即一轮。
  Future<List<SyncRoundResult>> onNetworkRecovered(String userId) =>
      syncAll(userId, trigger: SyncTrigger.networkRecovered);

  /// 本地写入：防抖 2 秒后一轮（仅该账本）。
  void onLocalWrite(
    String userId,
    String bookId, {
    Duration debounce = const Duration(seconds: 2),
  }) {
    final key = '$userId/$bookId';
    _debounce[key]?.cancel();
    _debounce[key] = Timer(debounce, () {
      _debounce.remove(key);
      unawaited(syncBook(userId, bookId, trigger: SyncTrigger.localWrite));
    });
  }

  /// 后台任务入口：逐账本获取租约，**不并发**。
  Future<List<SyncRoundResult>> runBackgroundSync(String userId) =>
      syncAll(userId, trigger: SyncTrigger.background);

  // ------------------------------------------------------------------
  // 入口
  // ------------------------------------------------------------------

  /// 串行轮转各 ACTIVE 账本（一次只开一个连接）。
  Future<List<SyncRoundResult>> syncAll(
    String userId, {
    SyncTrigger trigger = SyncTrigger.manual,
  }) async {
    if (await _isAuthPaused(userId)) return const [];
    final registry = await openRegistry(userId);
    final catalog = SyncCatalogStore(registry);
    final books = await catalog.syncableBooks();

    final results = <SyncRoundResult>[];
    for (final book in books) {
      results.add(
        await syncBook(userId, book.bookId, trigger: trigger),
      );
    }
    return results;
  }

  /// 同步单本账本。进程内用 `Completer` 语义做单飞：同一账本并发触发只跑一轮。
  Future<SyncRoundResult> syncBook(
    String userId,
    String bookId, {
    SyncTrigger trigger = SyncTrigger.manual,
  }) {
    final key = '$userId/$bookId';
    final existing = _inflight[key];
    if (existing != null) return existing;

    final completer = Completer<SyncRoundResult>();
    _inflight[key] = completer.future;
    _runExclusive(key, () async {
      try {
        final result = await _runBook(userId, bookId, trigger);
        completer.complete(result);
      } on Object catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      } finally {
        if (identical(_inflight[key], completer.future)) {
          _inflight.remove(key);
        }
      }
    });
    return completer.future;
  }

  /// 进程内按账本串行互斥：保证 `syncBook` / Reset / 还原 / 冲突消解不会同进程互抢 SQLite 租约。
  Future<T> _runExclusive<T>(String key, Future<T> Function() action) {
    final previous = _bookLocks[key] ?? Future<void>.value();
    final done = Completer<void>();
    _bookLocks[key] = done.future;

    return previous.then((_) => action()).whenComplete(() {
      if (identical(_bookLocks[key], done.future)) {
        _bookLocks.remove(key);
      }
      done.complete();
    });
  }

  // ------------------------------------------------------------------
  // 单本账本的一轮
  // ------------------------------------------------------------------

  Future<SyncRoundResult> _runBook(
    String userId,
    String bookId,
    SyncTrigger trigger,
  ) async {
    final session = newUuidV7();
    final startedAt = _now;
    final counters = _Counters();

    if (await _isAuthPaused(userId)) {
      return SyncRoundResult.skipped(
        session: session,
        trigger: trigger,
        bookId: bookId,
        reason: PauseReason.authRequired,
      );
    }

    AppDatabase? db;
    SyncDao? dao;
    Timer? renewTimer;
    var leaseHeld = false;
    String? error;
    String? pausedReason;
    String? skipped;

    try {
      db = await databases.open(userId, bookId);
      dao = SyncDao(db, clock: _clock);

      final state = await dao.readState();
      if (state == null) {
        skipped = 'NO_SYNC_STATE';
      } else if (state.membershipStatus != MembershipStatus.active) {
        skipped = 'MEMBERSHIP_${state.membershipStatus}';
      } else if (!await dao.tryAcquireLease(owner: leaseOwner)) {
        // 前后台并发同步：未获取租约的一方直接放弃本轮。
        skipped = 'LEASE_BUSY';
      } else {
        leaseHeld = true;
        renewTimer = Timer.periodic(const Duration(seconds: 20), (_) {
          unawaited(dao!.renewLease(owner: leaseOwner));
        });

        counters.epoch = state.syncEpoch;
        counters.role = state.role;
        counters.cursorFrom = state.lastSyncSeq;

        // 获取租约后第一件事：清理崩溃残留的 inbox 会话。
        await dao.clearInboxExcept(session);

        if (state.syncPaused) {
          final reason = state.pauseReason;
          if (reason != null && PauseReason.resetting.contains(reason)) {
            // 上次重置中途被杀：按对应模式重跑（流程幂等）。
            final ok = reason == PauseReason.resettingSoft
                ? await _softResetInternal(userId, bookId, dao, counters)
                : await _hardResetInternal(userId, bookId, dao, counters);
            if (ok && await _canContinue(dao)) {
              await _refreshTail(userId, bookId, dao, counters);
            }
          } else {
            skipped = 'PAUSED_$reason';
            pausedReason = reason;
          }
        } else {
          await _ensureRegistered(bookId, dao, state);
          if (await _canContinue(dao)) {
            await _pushLoop(userId, bookId, dao, counters);
          }
          if (await _canContinue(dao)) {
            await _pullLoop(userId, bookId, dao, session, counters);
          }
          if (await _canContinue(dao)) {
            await _refreshTail(userId, bookId, dao, counters);
          }
        }

        final after = await dao.requireState();
        counters.cursorTo = after.lastSyncSeq;
        counters.epoch = after.syncEpoch;
        counters.role = after.role;
        pausedReason = after.syncPaused ? after.pauseReason : null;
        error ??= counters.error;
      }
    } on SyncApiException catch (e) {
      error = '${e.code}: ${e.message}';
      if (e.code == SyncErrorCode.authRequired) {
        await _markAuthRequired(userId);
      }
      await _handleApiFailure(userId, bookId, dao, e, counters);
      pausedReason = dao == null ? null : (await dao.readState())?.pauseReason;
    } on Object catch (e) {
      error = e.toString();
      await log.appendDefect(
        kind: 'SYNC_ROUND_FAILED',
        detail: {'book_id': bookId, 'error': error},
      );
      if (dao != null && _isStorageFailure(e)) {
        await dao.pause(PauseReason.storageFull);
        await dao.clearInboxSession(session);
        pausedReason = PauseReason.storageFull;
      }
    } finally {
      renewTimer?.cancel();
      if (leaseHeld && dao != null) {
        try {
          await dao.releaseLease(owner: leaseOwner);
        } on Object {
          // 租约会在 TTL 后自动失效，释放失败不阻断本轮收尾。
        }
      }
      if (db != null) {
        await databases.release(userId, bookId);
      }
    }

    final duration = _now - startedAt;
    final result = SyncRoundResult(
      session: session,
      trigger: trigger,
      bookId: bookId,
      epoch: counters.epoch,
      role: counters.role,
      cursorFrom: counters.cursorFrom,
      cursorTo: counters.cursorTo,
      pushed: counters.pushed,
      accepted: counters.accepted,
      conflicts: counters.conflicts,
      rejected: counters.rejected,
      pulled: counters.pulled,
      openConflicts: counters.openConflicts,
      durationMs: duration,
      error: error,
      skippedReason: skipped,
      pausedReason: pausedReason,
    );

    await log.appendSync(
      SyncLogRecord(
        session: session,
        trigger: trigger.wireName,
        bookId: bookId,
        epoch: result.epoch,
        role: result.role,
        cursorFrom: result.cursorFrom,
        cursorTo: result.cursorTo,
        pushed: result.pushed,
        accepted: result.accepted,
        conflicts: result.conflicts,
        rejected: result.rejected,
        pulled: result.pulled,
        openConflicts: result.openConflicts,
        durationMs: result.durationMs,
        error: error ?? skipped,
      ),
    );
    if (_lastLogPruneMs == null ||
        _now - _lastLogPruneMs! >= const Duration(days: 1).inMilliseconds) {
      _lastLogPruneMs = _now;
      await log.prune();
    }
    return result;
  }

  Future<bool> _canContinue(SyncDao dao) async {
    final state = await dao.readState();
    if (state == null) return false;
    if (_authRequiredUsers.contains(state.userId)) return false;
    return !state.syncPaused &&
        state.membershipStatus == MembershipStatus.active;
  }

  // ------------------------------------------------------------------
  // 注册（不允许 Push 隐式建账）
  // ------------------------------------------------------------------

  Future<void> _ensureRegistered(
    String bookId,
    SyncDao dao,
    SyncState state,
  ) async {
    if (state.registeredAtMs != null) return;
    final book = await dao.readBookRow();
    if (book == null) return;

    final result = await api.registerBook(
      bookId: bookId,
      name: book['name'] as String,
      currency: book['currency'] as String? ?? 'CNY',
      icon: book['icon'] as String?,
      sortOrder: book['sort_order'] as int?,
      createdAtMs: book['created_at_ms'] as int?,
      updatedAtMs: book['updated_at_ms'] as int?,
    );
    await dao.markRegistered(epoch: result.epoch);
  }

  // ------------------------------------------------------------------
  // Push
  // ------------------------------------------------------------------

  Future<void> _pushLoop(
    String userId,
    String bookId,
    SyncDao dao,
    _Counters counters,
  ) async {
    var maxRows = SyncDao.maxBatchRows;
    var maxBytes = SyncDao.maxBatchBytes;

    for (var round = 0; round < maxPushRounds; round++) {
      final batch = await dao.freezeBatch(
        maxRows: maxRows,
        maxBytes: maxBytes,
      );
      if (batch == null) return;

      final state = await dao.requireState();
      if (batch.syncEpoch != state.syncEpoch) {
        // 纪元已变：绝不重放旧纪元批次。
        await dao.pause(PauseReason.epochMismatch);
        return;
      }

      final nextAttempt = batch.nextAttemptAtMs;
      if (nextAttempt != null && nextAttempt > _now) {
        // 退避计划未到期。
        return;
      }

      final revMap = SyncDao.decodeRevMap(batch.revMapJson);
      try {
        final response = await api.push(
          bookId: bookId,
          epoch: state.syncEpoch,
          frozenPayloadJson: batch.payloadJson,
        );
        final summary = await dao.applyPushResponse(
          batchId: batch.batchId,
          response: response,
          revMap: revMap,
        );
        counters.pushed += summary.pushed;
        counters.accepted += summary.accepted;
        counters.conflicts += summary.conflicts + summary.goneTickets;
        counters.rejected += summary.rejected;

        for (final defect in summary.crossBookDefects) {
          await log.appendDefect(
            kind: 'CROSS_BOOK_REFERENCE',
            detail: {'book_id': bookId, 'row': defect},
          );
        }

        // 种子冲突收敛后仍须关掉服务端工单，否则噪音工单永久堆在 OPEN 集合里。
        for (final item in summary.serverConflictsToResolve) {
          await _resolveKeepServer(bookId, state.syncEpoch, item);
        }

        if (summary.forbiddenEntity) {
          await _refreshCatalog(userId, bookId, dao);
        }
      } on SyncApiException catch (e) {
        switch (_classify(e)) {
          case _Failure.hardPauseEpoch:
            counters.error ??= '${e.code}: ${e.message}';
            await dao.pause(PauseReason.epochMismatch);
            return;
          case _Failure.terminalReadOnly:
            counters.error ??= '${e.code}: ${e.message}';
            await _markTerminal(userId, bookId, dao, e);
            return;
          case _Failure.pauseClientTooOld:
            counters.error ??= '${e.code}: ${e.message}';
            await dao.pause(PauseReason.clientTooOld);
            return;
          case _Failure.pauseBookIdTaken:
            counters.error ??= '${e.code}: ${e.message}';
            await dao.pause(PauseReason.bookIdTaken);
            return;
          case _Failure.authRequired:
            counters.error ??= '${e.code}: ${e.message}';
            await _markAuthRequired(userId);
            return;
          case _Failure.halveBatch:
            // 413：删除未被处理的批次，上限减半重新冻结。
            await dao.deleteBatch(batch.batchId);
            final currentCount = revMap.length;
            if (currentCount <= 1) {
              counters.error ??= '${e.code}: ${e.message}';
              await log.appendDefect(
                kind: 'SINGLE_ROW_PAYLOAD_TOO_LARGE',
                detail: {'book_id': bookId, 'batch_id': batch.batchId},
              );
              return;
            }
            maxRows = max(1, min(maxRows, currentCount) ~/ 2);
            maxBytes = max(4096, maxBytes ~/ 2);
            continue;
          case _Failure.poisonBatch:
            // 422 BATCH_ID_REUSED：视为毒丸，停止重试并重新冻结新批次。
            await dao.deleteBatch(batch.batchId);
            await log.appendDefect(
              kind: 'BATCH_ID_REUSED',
              detail: {'book_id': bookId, 'batch_id': batch.batchId},
            );
            continue;
          case _Failure.retryLater:
            counters.error ??= '${e.code}: ${e.message}';
            await _scheduleRetry(dao, batch, e);
            return;
          case _Failure.stop:
            counters.error ??= '${e.code}: ${e.message}';
            await log.appendDefect(
              kind: 'PUSH_FAILED',
              detail: {'book_id': bookId, 'code': e.code, 'message': e.message},
            );
            return;
        }
      }
    }
  }

  Future<void> _scheduleRetry(
    SyncDao dao,
    SyncOutboxBatch batch,
    SyncApiException error,
  ) async {
    final attempt = batch.attemptCount + 1;
    await dao.scheduleBatchRetry(
      batchId: batch.batchId,
      nextAttemptAtMs: backoff.nextAttemptAtMs(
        nowMs: _now,
        attempt: attempt,
        retryAfterMs: error.retryAfterMs,
        random: random,
      ),
      attemptCount: attempt,
    );
  }

  // ------------------------------------------------------------------
  // Pull
  // ------------------------------------------------------------------

  Future<void> _pullLoop(
    String userId,
    String bookId,
    SyncDao dao,
    String session,
    _Counters counters, {
    bool allowSnapshotFallback = true,
  }) async {
    final state = await dao.requireState();
    if (allowSnapshotFallback && state.lastSyncSeq == 0) {
      // 新设备 / 刚加入账本：不调 pull，直接走 Snapshot。
      await _softResetInternal(userId, bookId, dao, counters);
      return;
    }

    var cursor = state.lastSyncSeq;
    var hasMore = true;
    var pages = 0;

    try {
      while (hasMore) {
        if (pages++ >= maxPullPages) {
          await dao.clearInboxSession(session);
          await log.appendDefect(
            kind: 'PULL_PAGE_LIMIT',
            detail: {'book_id': bookId, 'cursor': cursor},
          );
          return;
        }
        final page = await api.pull(
          bookId: bookId,
          epoch: state.syncEpoch,
          cursor: cursor,
        );
        if (page.forceFullResync) {
          // 游标过期 / 超前：自动 Soft Reset（CURSOR_AHEAD 需写告警日志）。
          if (page.resyncReason == 'CURSOR_AHEAD') {
            await log.appendDefect(
              kind: 'CURSOR_AHEAD',
              detail: {'book_id': bookId, 'cursor': cursor},
            );
          }
          await dao.clearInboxSession(session);
          if (!allowSnapshotFallback) {
            await log.appendDefect(
              kind: 'FORCE_RESYNC_LOOP',
              detail: {'book_id': bookId, 'cursor': cursor},
            );
            return;
          }
          await _softResetInternal(
            userId,
            bookId,
            dao,
            counters,
            resyncReason: page.resyncReason,
          );
          return;
        }
        await dao.writeInbox(
          sessionId: session,
          kind: 'PULL',
          rows: page.changes,
          watermark: page.nextCursor,
        );
        cursor = page.nextCursor;
        hasMore = page.hasMore;
      }
    } on SyncApiException catch (e) {
      // 下载中断：丢弃当前 inbox 会话，游标未推进，下轮重新拉取。
      await dao.clearInboxSession(session);
      if (_classify(e) == _Failure.hardPauseEpoch) {
        await dao.pause(PauseReason.epochMismatch);
      } else if (_classify(e) == _Failure.terminalReadOnly) {
        await _markTerminal(userId, bookId, dao, e);
      } else if (_classify(e) == _Failure.authRequired) {
        await _markAuthRequired(userId);
      } else if (_classify(e) == _Failure.pauseClientTooOld) {
        await dao.pause(PauseReason.clientTooOld);
      } else if (_classify(e) == _Failure.pauseBookIdTaken) {
        await dao.pause(PauseReason.bookIdTaken);
      }
      rethrow;
    }

    await _applyInbox(userId, bookId, dao, session, cursor, counters);
  }

  Future<void> _applyInbox(
    String userId,
    String bookId,
    SyncDao dao,
    String session,
    int nextCursor,
    _Counters counters,
  ) async {
    try {
      final summary = await dao.applyInboxSession(
        sessionId: session,
        nextCursor: nextCursor,
      );
      counters.pulled += summary.pulled;
    } on SyncApiException {
      rethrow;
    } on Object catch (e) {
      // Apply 失败：事务已回滚、游标不动；连续 2 次自动 Soft Reset。
      final failures = await dao.recordApplyFailure();
      await log.appendDefect(
        kind: 'APPLY_FAILED',
        detail: {
          'book_id': bookId,
          'failures': failures,
          'error': e.toString(),
        },
      );
      if (failures >= 2) {
        await dao.clearInboxSession(session);
        await _softResetInternal(
          userId,
          bookId,
          dao,
          counters,
          resyncReason: 'APPLY_FAILED',
        );
      }
    }
  }

  // ------------------------------------------------------------------
  // 每轮同步后的固定收尾
  // ------------------------------------------------------------------

  Future<void> _refreshTail(
    String userId,
    String bookId,
    SyncDao dao,
    _Counters counters,
  ) async {
    final state = await dao.requireState();

    final open = await api.listConflicts(
      bookId: bookId,
      epoch: state.syncEpoch,
      status: 'OPEN',
    );
    final changed = await api.listConflicts(
      bookId: bookId,
      epoch: state.syncEpoch,
      changedSinceMs: state.conflictsSyncedAtMs ?? 0,
    );
    final summary = await dao.refreshConflicts(
      openConflicts: open,
      changedConflicts: changed,
      syncedAtMs: _now,
    );
    counters.openConflicts = summary.openTickets;

    final events = await api.listEvents(
      bookId: bookId,
      afterId: state.lastEventId,
    );
    for (final event in events.events) {
      switch (event.type) {
        case BookEventType.memberRemoved:
          // 仅当被移除的是当前登录用户自己时才把本机置为终态只读副本。
          if (event.payload['user_id'] == userId) {
            await dao.markMembershipTerminal(
              reason: PauseReason.memberRemoved,
              membershipStatus: MembershipStatus.removed,
            );
          }
          break;
        case BookEventType.bookDeleted:
          await dao.markMembershipTerminal(
            reason: PauseReason.notAMember,
            membershipStatus: MembershipStatus.removed,
          );
          break;
        case BookEventType.epochChanged:
          final server = await api.fetchState(bookId);
          if (server.epoch != state.syncEpoch) {
            await dao.pause(PauseReason.epochMismatch);
          }
          break;
        default:
          break;
      }
    }
    if (events.nextId > state.lastEventId) {
      await dao.advanceEventCursor(events.nextId);
    }

    await _refreshCatalog(userId, bookId, dao);

    // 每日首次同步后清理超过 90 天的非 OPEN 工单（OPEN 永不清理）。
    await dao.pruneResolvedTickets();
  }

  Future<void> _refreshCatalog(
    String userId,
    String bookId,
    SyncDao dao,
  ) async {
    final books = await api.listBooks();
    final registry = await openRegistry(userId);
    final catalog = SyncCatalogStore(registry);
    await catalog.refresh(userId, books);

    final remote = _firstOrNull(books.where((b) => b.bookId == bookId));
    if (remote == null) return;
    await dao.updateMembershipCache(
      role: remote.role,
      membershipStatus: remote.membershipStatus,
    );
    if (remote.isReadOnly) {
      await dao.markMembershipTerminal(
        reason: remote.isDeleted
            ? PauseReason.notAMember
            : PauseReason.memberRemoved,
        membershipStatus: remote.membershipStatus,
      );
    }
  }

  // ------------------------------------------------------------------
  // 重置
  // ------------------------------------------------------------------

  /// 用户手动校准（Soft Reset）：保留全部未同步记录与原始 base version。
  Future<void> softReset(String userId, String bookId) {
    return _runExclusive('$userId/$bookId', () async {
      final db = await databases.open(userId, bookId);
      final dao = SyncDao(db, clock: _clock);
      final counters = _Counters();
      try {
        if (!await dao.tryAcquireLease(owner: leaseOwner)) return;
        try {
          final ok = await _softResetInternal(userId, bookId, dao, counters);
          if (ok && await _canContinue(dao)) {
            await _refreshTail(userId, bookId, dao, counters);
          }
        } finally {
          await dao.releaseLease(owner: leaseOwner);
        }
      } finally {
        await databases.release(userId, bookId);
      }
    });
  }

  /// 强制对齐云端（Hard Reset）：丢弃本地脏数据。
  Future<void> hardReset(
    String userId,
    String bookId, {
    int? targetEpoch,
  }) {
    return _runExclusive('$userId/$bookId', () async {
      final db = await databases.open(userId, bookId);
      final dao = SyncDao(db, clock: _clock);
      final counters = _Counters();
      try {
        if (!await dao.tryAcquireLease(owner: leaseOwner)) return;
        try {
          final ok = await _hardResetInternal(
            userId,
            bookId,
            dao,
            counters,
            targetEpoch: targetEpoch,
          );
          if (ok && await _canContinue(dao)) {
            await _refreshTail(userId, bookId, dao, counters);
          }
        } finally {
          await dao.releaseLease(owner: leaseOwner);
        }
      } finally {
        await databases.release(userId, bookId);
      }
    });
  }

  Future<bool> _softResetInternal(
    String userId,
    String bookId,
    SyncDao dao,
    _Counters counters, {
    String? resyncReason,
  }) async {
    final state = await dao.requireState();
    if (state.membershipStatus != MembershipStatus.active) return false;
    // 跨纪元铁律：EPOCH_MISMATCH 硬熔断下绝不允许 Soft Reset，必须走 Hard Reset。
    if (state.pauseReason == PauseReason.epochMismatch) return false;

    final resetSession = newUuidV7();
    await dao.pause(PauseReason.resettingSoft);
    await dao.clearInboxExcept(resetSession);

    // 排空在途批次：必须以原 batch_id 重试一次。
    final batch = await dao.currentBatch();
    if (batch != null) {
      try {
        final response = await api.push(
          bookId: bookId,
          epoch: state.syncEpoch,
          frozenPayloadJson: batch.payloadJson,
        );
        await dao.applyPushResponse(
          batchId: batch.batchId,
          response: response,
          revMap: SyncDao.decodeRevMap(batch.revMapJson),
        );
      } on SyncApiException catch (e) {
        counters.error ??= '${e.code}: ${e.message}';
        switch (_classify(e)) {
          case _Failure.hardPauseEpoch:
            // 绝不跨纪元合并。
            await dao.pause(PauseReason.epochMismatch);
            return false;
          case _Failure.terminalReadOnly:
            await _markTerminal(userId, bookId, dao, e);
            return false;
          case _Failure.authRequired:
            await _markAuthRequired(userId);
            return false;
          case _Failure.retryLater:
            // 交退避队列继续重试，本地业务表未动。
            await _scheduleRetry(dao, batch, e);
            await dao.resume();
            return false;
          case _Failure.pauseClientTooOld:
            await dao.pause(PauseReason.clientTooOld);
            return false;
          case _Failure.pauseBookIdTaken:
            await dao.pause(PauseReason.bookIdTaken);
            return false;
          case _Failure.stop:
          case _Failure.halveBatch:
          case _Failure.poisonBatch:
            await dao.resume();
            return false;
        }
      }
    }

    final watermark = await _downloadSnapshot(
      userId: userId,
      bookId: bookId,
      epoch: state.syncEpoch,
      dao: dao,
      session: resetSession,
      counters: counters,
    );
    if (watermark == null) return false;

    await dao.softResetApply(sessionId: resetSession, watermark: watermark);

    // 补齐快照分页窗口增量 + 推送暂存脏数据（不递归快照）。
    final pullSession = newUuidV7();
    await _pullLoop(
      userId,
      bookId,
      dao,
      pullSession,
      counters,
      allowSnapshotFallback: false,
    );
    if (await _canContinue(dao)) {
      await _pushLoop(userId, bookId, dao, counters);
    }
    return true;
  }

  Future<bool> _hardResetInternal(
    String userId,
    String bookId,
    SyncDao dao,
    _Counters counters, {
    int? targetEpoch,
  }) async {
    final state = await dao.requireState();
    if (state.membershipStatus != MembershipStatus.active) return false;

    var target = targetEpoch ?? (await api.fetchState(bookId)).epoch;

    await dao.pause(PauseReason.resettingHard);

    // 07 §3.3：下载中途收到 409 EPOCH_MISMATCH 时丢弃当前 inbox，
    // 重新查询 /sync/state 更新 targetEpoch 并重跑下载（最多重试 2 次）。
    String? activeSession;
    int? watermark;
    for (var attempt = 0; attempt <= 2; attempt++) {
      final resetSession = newUuidV7();
      await dao.clearInboxExcept(resetSession);
      final outcome = await _downloadSnapshotWithEpochRetry(
        userId: userId,
        bookId: bookId,
        epoch: target,
        dao: dao,
        session: resetSession,
        counters: counters,
        retryOnEpochMismatch: attempt < 2,
      );
      if (outcome.retryEpoch) {
        target = (await api.fetchState(bookId)).epoch;
        continue;
      }
      activeSession = resetSession;
      watermark = outcome.watermark;
      break;
    }

    if (watermark == null || activeSession == null) return false;

    await dao.hardResetApply(
      sessionId: activeSession,
      watermark: watermark,
      targetEpoch: target,
    );

    final pullSession = newUuidV7();
    await _pullLoop(
      userId,
      bookId,
      dao,
      pullSession,
      counters,
      allowSnapshotFallback: false,
    );
    return true;
  }

  /// 下载全量快照到 `sync_inbox`（**绝不改动业务表**）。
  ///
  /// 返回 `snapshot_watermark`；失败时返回 null（本地业务表毫发无损）。
  Future<int?> _downloadSnapshot({
    required String userId,
    required String bookId,
    required int epoch,
    required SyncDao dao,
    required String session,
    required _Counters counters,
  }) async {
    final result = await _downloadSnapshotWithEpochRetry(
      userId: userId,
      bookId: bookId,
      epoch: epoch,
      dao: dao,
      session: session,
      counters: counters,
      retryOnEpochMismatch: false,
    );
    return result.watermark;
  }

  Future<({int? watermark, bool retryEpoch})> _downloadSnapshotWithEpochRetry({
    required String userId,
    required String bookId,
    required int epoch,
    required SyncDao dao,
    required String session,
    required _Counters counters,
    required bool retryOnEpochMismatch,
  }) async {
    String? cursor;
    int? watermark;
    try {
      while (true) {
        final page = await api.snapshot(
          bookId: bookId,
          epoch: epoch,
          cursor: cursor,
        );
        watermark ??= page.snapshotWatermark;
        await dao.writeInbox(
          sessionId: session,
          kind: 'SNAPSHOT',
          rows: page.rows,
          watermark: page.snapshotWatermark,
        );
        if (!page.hasMore) break;
        final next = page.nextCursor;
        if (next == null) break;
        cursor = next;
      }
    } on SyncApiException catch (e) {
      await dao.clearInboxSession(session);
      final failure = _classify(e);
      if (failure == _Failure.hardPauseEpoch && retryOnEpochMismatch) {
        return (watermark: null, retryEpoch: true);
      }
      counters.error ??= '${e.code}: ${e.message}';
      switch (failure) {
        case _Failure.hardPauseEpoch:
          await dao.pause(PauseReason.epochMismatch);
        case _Failure.terminalReadOnly:
          await _markTerminal(userId, bookId, dao, e);
        case _Failure.authRequired:
          await _markAuthRequired(userId);
        case _Failure.pauseClientTooOld:
          await dao.pause(PauseReason.clientTooOld);
        case _Failure.pauseBookIdTaken:
          await dao.pause(PauseReason.bookIdTaken);
        case _Failure.retryLater:
        case _Failure.stop:
        case _Failure.halveBatch:
        case _Failure.poisonBatch:
          break;
      }
      return (watermark: null, retryEpoch: false);
    }
    return (watermark: watermark, retryEpoch: false);
  }

  // ------------------------------------------------------------------
  // 还原预览与确认（06 §3–§4）
  // ------------------------------------------------------------------

  /// 第 1–2 步：暂停账本同步、下载快照到独立只读预览库（零破坏预览）。
  Future<RestorePreviewResult> startRestorePreview({
    required String userId,
    required String bookId,
    required String snapshotId,
  }) {
    return _runExclusive('$userId/$bookId', () async {
      final db = await databases.open(userId, bookId);
      final dao = SyncDao(db, clock: _clock);
      try {
        if (!await dao.tryAcquireLease(owner: leaseOwner)) {
          throw const RestorePreviewException('LEASE_BUSY', '同步正在进行，请稍后重试');
        }
        try {
          final state = await dao.requireState();
          await dao.pause(PauseReason.restorePreview);

          final download = await api.downloadSnapshot(
            bookId: bookId,
            epoch: state.syncEpoch,
            snapshotId: snapshotId,
          );
          final previewFile = await _previewFileProvider(userId, bookId);
          final materialized = await RestorePreviewHelper.materializePreview(
            download: download,
            previewFile: previewFile,
            bookId: bookId,
            userId: userId,
            deviceId: state.deviceId,
            encryptionKey: snapshotEncryptionKey,
            maxFormatVersion: maxSnapshotFormatVersion,
            clock: _clock,
          );

          return RestorePreviewResult(
            snapshotId: snapshotId,
            previewFilePath: previewFile.path,
            epoch: materialized.epoch,
            snapshotSeq: materialized.snapshotSeq,
            formatVersion: materialized.formatVersion,
          );
        } finally {
          await dao.releaseLease(owner: leaseOwner);
        }
      } finally {
        await databases.release(userId, bookId);
      }
    });
  }

  /// 无损取消预览（06 §4）：删除预览库文件 + 解除熔断 + 触发一轮常规同步。
  Future<SyncRoundResult> cancelRestorePreview({
    required String userId,
    required String bookId,
  }) async {
    await _runExclusive('$userId/$bookId', () async {
      final previewFile = await _previewFileProvider(userId, bookId);
      await RestorePreviewHelper.deletePreviewFiles(previewFile);

      final db = await databases.open(userId, bookId);
      final dao = SyncDao(db, clock: _clock);
      try {
        final state = await dao.readState();
        if (state != null && state.pauseReason == PauseReason.restorePreview) {
          await dao.resume();
        }
      } finally {
        await databases.release(userId, bookId);
      }
    });
    return syncBook(userId, bookId, trigger: SyncTrigger.manual);
  }

  /// 第 3–5 步：确认还原 → 删预览库 → Hard Reset 到 `new_epoch`。
  ///
  /// [restoreRequestId] 由调用方固化后传入，超时重放时传同一 ID 幂等恢复。
  Future<RestoreConfirmResult> confirmRestore({
    required String userId,
    required String bookId,
    required String snapshotId,
    String? restoreRequestId,
  }) {
    final requestId = restoreRequestId ?? newUuidV7();
    return _runExclusive('$userId/$bookId', () async {
      final db = await databases.open(userId, bookId);
      final dao = SyncDao(db, clock: _clock);
      try {
        if (!await dao.tryAcquireLease(owner: leaseOwner)) {
          throw const RestorePreviewException('LEASE_BUSY', '同步正在进行，请稍后重试');
        }
        try {
          final state = await dao.requireState();
          RestoreResult restored;
          try {
            restored = await api.restore(
              bookId: bookId,
              restoreRequestId: requestId,
              snapshotId: snapshotId,
              expectedEpoch: state.syncEpoch,
            );
          } on SyncApiException catch (e) {
            if (!e.isNetwork && e.statusCode != 504 && e.statusCode != 503) {
              rethrow;
            }
            // 超时恢复：查 /sync/state 确认是否已在服务端提交。
            final remoteState = await api.fetchState(bookId);
            if (remoteState.lastRestore?.restoreRequestId == requestId) {
              restored = RestoreResult(
                newEpoch: remoteState.lastRestore!.toEpoch,
                restoredSeq: remoteState.currentSeq,
                guardSnapshotId: '',
                discardedRows: 0,
              );
            } else {
              rethrow;
            }
          }

          final previewFile = await _previewFileProvider(userId, bookId);
          await RestorePreviewHelper.deletePreviewFiles(previewFile);

          final counters = _Counters();
          final ok = await _hardResetInternal(
            userId,
            bookId,
            dao,
            counters,
            targetEpoch: restored.newEpoch,
          );
          if (ok && await _canContinue(dao)) {
            await _refreshTail(userId, bookId, dao, counters);
          }

          return RestoreConfirmResult(
            restoreRequestId: requestId,
            newEpoch: restored.newEpoch,
            restoredSeq: restored.restoredSeq,
            guardSnapshotId: restored.guardSnapshotId,
            discardedRows: restored.discardedRows,
          );
        } finally {
          await dao.releaseLease(owner: leaseOwner);
        }
      } finally {
        await databases.release(userId, bookId);
      }
    });
  }

  // ------------------------------------------------------------------
  // 409 对齐（06 §6 三选一）
  // ------------------------------------------------------------------

  /// 409 硬熔断后的对齐路径。
  ///
  /// - [EpochAlignmentChoice.exportAndAlign]：先导出救援文件再 Hard Reset；
  /// - [EpochAlignmentChoice.discardAndAlign]：直接 Hard Reset；
  /// - [EpochAlignmentChoice.keepNewOnly]：只带入 `version == 0` 的离线新建账单，
  ///   **严禁**跨纪元重放 `version > 0` 的旧更新。
  Future<EpochAlignmentResult> alignAfterEpochMismatch(
    String userId,
    String bookId, {
    required EpochAlignmentChoice choice,
    List<String> carryOverIds = const [],
    Future<void> Function(RescueExport export)? onRescueExport,
  }) {
    return _runExclusive('$userId/$bookId', () async {
      final db = await databases.open(userId, bookId);
      final dao = SyncDao(db, clock: _clock);
      try {
        final server = await api.fetchState(bookId);
        var carryOver = const <Map<String, Object?>>[];

        if (choice == EpochAlignmentChoice.keepNewOnly) {
          carryOver = await dao.captureCarryOverCandidates(carryOverIds);
        }

        RescueExport? export;
        if (choice == EpochAlignmentChoice.exportAndAlign) {
          export = await dao.buildRescueExport();
          if (onRescueExport != null) await onRescueExport(export);
        }

        if (await dao.tryAcquireLease(owner: leaseOwner)) {
          try {
            final counters = _Counters();
            final ok = await _hardResetInternal(
              userId,
              bookId,
              dao,
              counters,
              targetEpoch: server.epoch,
            );
            if (ok && await _canContinue(dao)) {
              await _refreshTail(userId, bookId, dao, counters);
            }
          } finally {
            await dao.releaseLease(owner: leaseOwner);
          }
        }

        var carried = const <String>[];
        var rejected = const <String, List<String>>{};
        if (choice == EpochAlignmentChoice.keepNewOnly && carryOver.isNotEmpty) {
          final result = await dao.reinsertCarryOverRows(carryOver);
          carried = result.inserted;
          rejected = result.rejected;
        }

        return EpochAlignmentResult(
          targetEpoch: server.epoch,
          rescueExport: export?.document,
          carriedOverIds: carried,
          rejectedCarryOver: rejected,
        );
      } finally {
        await databases.release(userId, bookId);
      }
    });
  }

  /// 导出救援文件内容（未同步行 + 在途批次 + OPEN 工单）。
  Future<RescueExport> exportRescue(String userId, String bookId) async {
    final db = await databases.open(userId, bookId);
    try {
      return await SyncDao(db, clock: _clock).buildRescueExport();
    } finally {
      await databases.release(userId, bookId);
    }
  }

  // ------------------------------------------------------------------
  // 冲突消解（显式合并，消解后不再 Push）
  // ------------------------------------------------------------------

  /// 显式合并。
  ///
  /// 提交前必须对该行做一次定向刷新；`409 CONFLICT_SET_CHANGED` **不得自动重试**。
  Future<ConflictResolveOutcome> resolveConflict({
    required String userId,
    required String bookId,
    required String localTicketId,
    required String resolution,
    bool keepBoth = false,
    Map<String, Object?>? fields,
  }) {
    return _runExclusive('$userId/$bookId', () async {
      final db = await databases.open(userId, bookId);
      final dao = SyncDao(db, clock: _clock);
      try {
        final ticket = await (db.select(db.syncConflicts)
              ..where((t) => t.id.equals(localTicketId)))
            .getSingleOrNull();
        if (ticket == null) {
          return const ConflictResolveOutcome(
            resolved: false,
            detail: '本地工单不存在',
          );
        }

        final entity = SyncEntity.fromWire(ticket.entity);
        final serverId = ticket.serverConflictId;
        if (serverId == null) {
          // GONE 工单没有服务端记录：由 recreate / discard 处理。
          return const ConflictResolveOutcome(
            resolved: false,
            detail: 'GONE 工单请选择「以新 UUID 重建」或「放弃」',
          );
        }

        final state = await dao.requireState();
        // 定向刷新：服务端版本可能已前进。
        final open = await api.listConflicts(
          bookId: bookId,
          epoch: state.syncEpoch,
          status: 'OPEN',
        );
        await dao.refreshConflicts(
          openConflicts: open,
          changedConflicts: const [],
          syncedAtMs: _now,
        );

        final tickets = await dao.openTicketsForRow(ticket.entity, ticket.rowId);
        final refreshed = _firstOrNull(
          tickets.where((t) => t.id == localTicketId),
        );
        if (refreshed == null) {
          return const ConflictResolveOutcome(
            resolved: false,
            detail: '工单在服务端已消失',
          );
        }

        final localRow = await dao.readBusinessRow(ticket.entity, ticket.rowId);
        final resolvedFields =
            fields ??
            (localRow == null
                ? null
                : SyncRowCodec.toWireFields(entity, localRow));

        final request = ResolveConflictRequest(
          conflictId: serverId,
          resolution: resolution,
          fields: resolution == ConflictResolution.keepServer
              ? null
              : resolvedFields,
          expectedServerVersion: refreshed.serverVersion ?? 0,
          expectedOpenConflictIds: [
            for (final t in tickets)
              if (t.serverConflictId != null) t.serverConflictId!,
          ],
        );

        try {
          final result = await api.resolveConflict(
            bookId: bookId,
            epoch: state.syncEpoch,
            request: request,
          );
          await dao.applyResolveSuccess(
            entity: ticket.entity,
            rowId: ticket.rowId,
            localTicketIds: [for (final t in tickets) t.id],
            resolution: result.resolution ?? resolution,
            resolvedByName: result.resolvedByName,
            resolvedAtMs: result.resolvedAtMs,
          );

          String? recreated;
          if (keepBoth && refreshed.serverRowJson != null) {
            recreated = await dao.recreateFromServerRow(
              entity: ticket.entity,
              rowId: ticket.rowId,
              serverRowJson: refreshed.serverRowJson!,
            );
          }

          return ConflictResolveOutcome(
            resolved: true,
            recreatedRowId: recreated,
          );
        } on SyncApiException catch (e) {
          if (e.code == SyncErrorCode.conflictSetChanged) {
            // 不得自动重试：刷新后由用户重新确认。
            return const ConflictResolveOutcome(
              resolved: false,
              requiresReconfirmation: true,
              detail: '这笔账单刚刚又被修改了，请重新确认',
            );
          }
          rethrow;
        }
      } finally {
        await databases.release(userId, bookId);
      }
    });
  }

  // ------------------------------------------------------------------
  // 失败分类与终态处理
  // ------------------------------------------------------------------

  Future<void> _resolveKeepServer(
    String bookId,
    int epoch,
    SeedConflictToResolve item,
  ) async {
    try {
      await api.resolveConflict(
        bookId: bookId,
        epoch: epoch,
        request: ResolveConflictRequest(
          conflictId: item.conflictId,
          resolution: ConflictResolution.keepServer,
          expectedServerVersion: item.serverVersion,
          expectedOpenConflictIds: [item.conflictId],
        ),
      );
    } on SyncApiException catch (e) {
      await log.appendDefect(
        kind: 'SEED_CONFLICT_RESOLVE_FAILED',
        detail: {
          'book_id': bookId,
          'conflict_id': item.conflictId,
          'code': e.code,
        },
      );
    }
  }

  Future<void> _markTerminal(
    String userId,
    String bookId,
    SyncDao dao,
    SyncApiException error,
  ) async {
    if (error.code == SyncErrorCode.forbiddenRole) {
      await dao.pause(PauseReason.forbiddenRole);
      await _refreshCatalog(userId, bookId, dao);
      return;
    }

    final reason = switch (error.code) {
      SyncErrorCode.notAMember => PauseReason.notAMember,
      SyncErrorCode.inviteNotAccepted => PauseReason.inviteNotAccepted,
      _ => PauseReason.memberRemoved,
    };
    final status = switch (error.code) {
      SyncErrorCode.inviteNotAccepted => MembershipStatus.invited,
      _ => MembershipStatus.removed,
    };

    await dao.markMembershipTerminal(reason: reason, membershipStatus: status);

    final registry = await openRegistry(userId);
    final catalog = SyncCatalogStore(registry, clock: _clock);
    if (status == MembershipStatus.removed) {
      await catalog.markReadOnly(
        bookId: bookId,
        membershipStatus: status,
        removedAtMs: _asInt(error.details['removed_at']),
        removedByName: error.details['removed_by'] as String?,
      );
    }
  }

  Future<void> _handleApiFailure(
    String userId,
    String bookId,
    SyncDao? dao,
    SyncApiException error,
    _Counters counters,
  ) async {
    if (dao == null) return;
    switch (_classify(error)) {
      case _Failure.hardPauseEpoch:
        await dao.pause(PauseReason.epochMismatch);
      case _Failure.terminalReadOnly:
        await _markTerminal(userId, bookId, dao, error);
      case _Failure.pauseClientTooOld:
        await dao.pause(PauseReason.clientTooOld);
      case _Failure.pauseBookIdTaken:
        await dao.pause(PauseReason.bookIdTaken);
      case _Failure.authRequired:
        await _markAuthRequired(userId);
      case _Failure.retryLater:
      case _Failure.stop:
      case _Failure.halveBatch:
      case _Failure.poisonBatch:
        break;
    }
  }

  _Failure _classify(SyncApiException error) {
    if (error.code == SyncErrorCode.authRequired) return _Failure.authRequired;
    if (error.code == SyncErrorCode.epochMismatch) {
      return _Failure.hardPauseEpoch;
    }
    if (error.code == SyncErrorCode.clientTooOld) {
      return _Failure.pauseClientTooOld;
    }
    if (error.code == SyncErrorCode.payloadTooLarge) {
      return _Failure.halveBatch;
    }
    if (error.code == SyncErrorCode.batchIdReused) return _Failure.poisonBatch;
    if (error.code == SyncErrorCode.bookIdTaken) {
      return _Failure.pauseBookIdTaken;
    }
    if (error.code == SyncErrorCode.quotaExceeded) {
      // 超出上限：不重试、提示上限，但不转只读副本。
      return _Failure.stop;
    }
    if (error.isForbidden ||
        error.code == SyncErrorCode.bookNotFound ||
        error.isNotFound) {
      return _Failure.terminalReadOnly;
    }
    if (error.isRetryable) return _Failure.retryLater;
    return _Failure.stop;
  }

  static int? _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) {
      return int.tryParse(value) ??
          DateTime.tryParse(value)?.toUtc().millisecondsSinceEpoch;
    }
    return null;
  }

  static T? _firstOrNull<T>(Iterable<T> items) =>
      items.isEmpty ? null : items.first;

  static bool _isStorageFailure(Object error) {
    final text = error.toString().toUpperCase();
    return text.contains('SQLITE_FULL') ||
        text.contains('SQLITE_READONLY') ||
        text.contains('SQLITE_IOERR') ||
        text.contains('DATABASE OR DISK IS FULL');
  }
}

/// 失败动作分类。
enum _Failure {
  /// 409 EPOCH_MISMATCH：硬熔断。
  hardPauseEpoch,

  /// 403 / 404：终态，转只读副本。
  terminalReadOnly,

  /// 426：提示升级。
  pauseClientTooOld,

  /// 409 BOOK_ID_TAKEN：注册时 ID 已被占用，不可重试。
  pauseBookIdTaken,

  /// 账号级：停止全部调度。
  authRequired,

  /// 413：批次减半重新冻结。
  halveBatch,

  /// 422：毒丸批次，重新冻结。
  poisonBatch,

  /// 429 / 5xx / 网络：退避重试。
  retryLater,

  /// 其他：停止本轮并写缺陷日志。
  stop,
}

/// 一轮同步的计数器。
class _Counters {
  int epoch = 0;
  String role = 'UNKNOWN';
  int cursorFrom = 0;
  int cursorTo = 0;
  int pushed = 0;
  int accepted = 0;
  int conflicts = 0;
  int rejected = 0;
  int pulled = 0;
  int openConflicts = 0;
  String? error;
}
