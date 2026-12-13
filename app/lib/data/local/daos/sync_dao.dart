import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../domain/ledger/ledger_exceptions.dart';
import '../../../domain/ledger/ledger_rules.dart';
import '../../../domain/seed/seed_ids.dart';
import '../../../domain/sync/sync_entity.dart';
import '../../../domain/sync/sync_models.dart';
import '../../sync/row_codec.dart';
import '../../sync/sync_results.dart';
import '../app_database.dart';
import '../tables/accounts_table.dart';
import '../tables/books_table.dart';
import '../tables/categories_table.dart';
import '../tables/sync_conflicts_table.dart';
import '../tables/sync_inbox_table.dart';
import '../tables/sync_outbox_table.dart';
import '../tables/sync_state_table.dart';
import '../tables/transactions_table.dart';

part 'sync_dao.g.dart';

/// 同步数据访问层：租约、批次冻结、Push 结果单事务回写、Inbox 单事务 Apply、
/// 冲突工单刷新、Soft / Hard Reset、救援导出。
///
/// 硬规则（`docs/sync/03` §5、`02` §4、`07`）：
/// - 表名只来自 [SyncEntity] 白名单，值一律绑定变量；
/// - **下载阶段绝不改动业务表**（先落 `sync_inbox`）；
/// - **本地写入与游标推进同事务**；
/// - 在途批次冻结后原样重发（同一 `batch_id`、同一 `payload_json`）；
/// - 冲突永不自动消解，权限失败与版本冲突走不同通道（本 DAO 永不为 403 开单）。
@DriftAccessor(
  tables: [
    SyncStates,
    SyncOutbox,
    SyncInbox,
    SyncConflicts,
    Books,
    Accounts,
    Categories,
    Transactions,
    LocalAccountBalances,
  ],
)
class SyncDao extends DatabaseAccessor<AppDatabase> with _$SyncDaoMixin {
  SyncDao(super.attachedDatabase, {int Function()? clock})
    : _clock = clock ?? _systemClock;

  final int Function() _clock;

  static int _systemClock() => DateTime.now().toUtc().millisecondsSinceEpoch;

  int get _now => _clock();

  /// 单批次上限：500 行 / 1 MB（`02` §3）。
  static const int maxBatchRows = 500;
  static const int maxBatchBytes = 1024 * 1024;

  /// 同步租约默认时长（`05` §2：持有期间每 20 秒续约）。
  static const int leaseTtlMs = 60000;

  /// `REJECTED / MISSING_PARENT` 连续 5 轮仍失败置 `sync_status = 3`。
  static const int maxMissingParentRounds = 5;

  /// 合并记录保留 90 天（与墓碑清理对齐）；OPEN 工单永不清理。
  static const int ticketRetentionDays = 90;

  // ------------------------------------------------------------------
  // 状态与租约
  // ------------------------------------------------------------------

  Future<SyncState?> readState() =>
      (select(syncStates)..limit(1)).getSingleOrNull();

  Future<SyncState> requireState() async {
    final state = await readState();
    if (state == null) {
      throw const LedgerValidationException('账本文件内没有 sync_states 行');
    }
    return state;
  }

  /// 读取业务行（合并页 / 定向刷新 / 注册用）。
  Future<Map<String, Object?>?> readBusinessRow(String entity, String rowId) =>
      _readRow(SyncEntity.fromWire(entity), rowId);

  /// 账本行（文件 = 账本，只有一行）。
  Future<Map<String, Object?>?> readBookRow() async {
    final rows = await customSelect('SELECT * FROM books LIMIT 1').get();
    return rows.isEmpty ? null : rows.first.data;
  }

  /// 跨 isolate 租约互斥（前台 UI 与后台任务），按账本。
  ///
  /// 影响行数 = 1 视为获取成功；已有租约且未过期时返回 false，调用方放弃本轮。
  Future<bool> tryAcquireLease({
    required String owner,
    int ttlMs = leaseTtlMs,
  }) async {
    final state = await requireState();
    final now = _now;
    final affected = await customUpdate(
      'UPDATE sync_states SET lease_owner = ?, lease_expires_at_ms = ? '
      'WHERE book_id = ? '
      'AND (lease_owner IS NULL OR lease_owner = ? OR lease_expires_at_ms < ?)',
      variables: [
        Variable.withString(owner),
        Variable.withInt(now + ttlMs),
        Variable.withString(state.bookId),
        Variable.withString(owner),
        Variable.withInt(now),
      ],
      updates: {syncStates},
    );
    return affected == 1;
  }

  /// 续约：只有当前持有者能续。
  Future<bool> renewLease({
    required String owner,
    int ttlMs = leaseTtlMs,
  }) async {
    final state = await requireState();
    final affected = await customUpdate(
      'UPDATE sync_states SET lease_expires_at_ms = ? '
      'WHERE book_id = ? AND lease_owner = ?',
      variables: [
        Variable.withInt(_now + ttlMs),
        Variable.withString(state.bookId),
        Variable.withString(owner),
      ],
      updates: {syncStates},
    );
    return affected == 1;
  }

  Future<void> releaseLease({required String owner}) async {
    final state = await requireState();
    await customUpdate(
      'UPDATE sync_states SET lease_owner = NULL, lease_expires_at_ms = NULL '
      'WHERE book_id = ? AND lease_owner = ?',
      variables: [Variable.withString(state.bookId), Variable.withString(owner)],
      updates: {syncStates},
    );
  }

  // ------------------------------------------------------------------
  // 熔断与成员状态
  // ------------------------------------------------------------------

  /// 熔断：阻断该账本一切自动 Push / Pull。
  Future<void> pause(String reason) async {
    final state = await requireState();
    await (update(syncStates)..where((t) => t.bookId.equals(state.bookId)))
        .write(
          SyncStatesCompanion(
            syncPaused: const Value(true),
            pauseReason: Value(reason),
          ),
        );
  }

  Future<void> resume() async {
    final state = await requireState();
    await (update(syncStates)..where((t) => t.bookId.equals(state.bookId)))
        .write(
          const SyncStatesCompanion(
            syncPaused: Value(false),
            pauseReason: Value(null),
          ),
        );
  }

  /// 成员资格失败（403 / 404）：**终态**，不重试、不开冲突工单。
  ///
  /// 在途批次与未上传修改原样保留，供「待处理」列表与导出。
  Future<void> markMembershipTerminal({
    required String reason,
    required String membershipStatus,
  }) async {
    final state = await requireState();
    await (update(syncStates)..where((t) => t.bookId.equals(state.bookId)))
        .write(
          SyncStatesCompanion(
            syncPaused: const Value(true),
            pauseReason: Value(reason),
            membershipStatus: Value(membershipStatus),
          ),
        );
  }

  /// 目录刷新后回写角色缓存（服务端仍是权威）。
  Future<void> updateMembershipCache({
    required String role,
    required String membershipStatus,
  }) async {
    final state = await requireState();
    await (update(syncStates)..where((t) => t.bookId.equals(state.bookId)))
        .write(
          SyncStatesCompanion(
            role: Value(role),
            membershipStatus: Value(membershipStatus),
          ),
        );
  }

  /// 账本注册成功（`POST /api/v1/books`）：记录注册时刻与权威纪元。
  Future<void> markRegistered({required int epoch}) async {
    final state = await requireState();
    await (update(syncStates)..where((t) => t.bookId.equals(state.bookId)))
        .write(
          SyncStatesCompanion(
            registeredAtMs: Value(_now),
            syncEpoch: Value(epoch),
          ),
        );
  }

  /// Apply 失败计数 +1，返回新值（达到 2 触发 Soft Reset）。
  Future<int> recordApplyFailure() async {
    final state = await requireState();
    final next = state.applyFailureCount + 1;
    await (update(syncStates)..where((t) => t.bookId.equals(state.bookId)))
        .write(SyncStatesCompanion(applyFailureCount: Value(next)));
    return next;
  }

  /// 加入已有账本的成员建立本地文件状态：**不写任何种子**，`last_sync_seq = 0`
  /// 直接走 Snapshot，且账本已在服务端注册。
  Future<void> initJoinedBookState({
    required String bookId,
    required String userId,
    required String deviceId,
    required String role,
    int epoch = 1,
  }) {
    return transaction(() async {
      final existing = await readState();
      if (existing != null) {
        throw LedgerValidationException(
          '账本文件已初始化（bookId=${existing.bookId}）',
        );
      }
      await into(syncStates).insert(
        SyncStatesCompanion.insert(
          bookId: bookId,
          userId: userId,
          deviceId: deviceId,
          syncEpoch: Value(epoch),
          role: Value(role),
          membershipStatus: const Value(MembershipStatus.active),
          registeredAtMs: Value(_now),
        ),
      );
    });
  }

  // ------------------------------------------------------------------
  // 在途批次（sync_outbox）
  // ------------------------------------------------------------------

  Future<SyncOutboxBatch?> currentBatch() =>
      (select(syncOutbox)..limit(1)).getSingleOrNull();

  /// 冻结下一批：已有在途批次则**原样返回**（重试必须逐字节相同）。
  ///
  /// 拓扑顺序 `books → accounts → categories(父→子) → transactions`，
  /// 至多 [maxRows] 行 / [maxBytes] 字节；冲突冻结行（`sync_status = 2`）
  /// 与 `REJECTED` 行不进批次。
  Future<SyncOutboxBatch?> freezeBatch({
    int maxRows = maxBatchRows,
    int maxBytes = maxBatchBytes,
  }) {
    return transaction(() async {
      final state = await requireState();
      if (state.membershipStatus != MembershipStatus.active) {
        throw InsufficientRoleException(
          operation: 'sync.freezeBatch',
          requiredRole: '${BookRole.owner} / ${BookRole.editor}（ACTIVE 成员）',
          actualRole: state.role,
          membershipStatus: state.membershipStatus,
        );
      }
      if (state.syncPaused) {
        throw LedgerValidationException(
          '账本处于熔断状态（${state.pauseReason}），不得冻结 Push 批次',
        );
      }

      final existing = await currentBatch();
      if (existing != null) return existing;

      final changes = <Map<String, Object?>>[];
      final revMap = <String, int>{};
      // 预留外层 {"batch_id":...,"epoch":...,"changes":[]} 字节开销。
      var bytes = 128;

      outer:
      for (final entity in SyncEntity.topological) {
        for (final row in await _pendingRows(entity)) {
          if (changes.length >= maxRows) break outer;
          final change = <String, Object?>{
            'table': entity.wireName,
            'id': row['id'],
            'base_version': row['version'],
            'fields': SyncRowCodec.toWireFields(entity, row),
          };
          final size = utf8.encode(jsonEncode(change)).length + 1;
          if (bytes + size > maxBytes && changes.isNotEmpty) break outer;
          changes.add(change);
          revMap[revMapKeyOf(entity, row['id'] as String)] =
              row['local_rev'] as int;
          bytes += size;
        }
      }

      if (changes.isEmpty) return null;

      final batchId = newUuidV7();
      final payload = jsonEncode(<String, Object?>{
        'batch_id': batchId,
        'epoch': state.syncEpoch,
        'changes': changes,
      });

      await into(syncOutbox).insert(
        SyncOutboxCompanion.insert(
          batchId: batchId,
          syncEpoch: state.syncEpoch,
          payloadJson: payload,
          revMapJson: jsonEncode(revMap),
          createdAtMs: _now,
        ),
      );
      return (select(syncOutbox)..where((t) => t.batchId.equals(batchId)))
          .getSingle();
    });
  }

  /// 退避计划写入 `sync_outbox.next_attempt_at_ms`，重启后延续。
  Future<void> scheduleBatchRetry({
    required String batchId,
    required int nextAttemptAtMs,
    required int attemptCount,
  }) async {
    await (update(syncOutbox)..where((t) => t.batchId.equals(batchId))).write(
      SyncOutboxCompanion(
        nextAttemptAtMs: Value(nextAttemptAtMs),
        attemptCount: Value(attemptCount),
      ),
    );
  }

  /// 删除在途批次（收到确定性响应后、或 413 / 422 需要重新冻结时）。
  Future<void> deleteBatch(String batchId) async {
    await (delete(syncOutbox)..where((t) => t.batchId.equals(batchId))).go();
  }

  /// 解析冻结批次里的 `revMap`。
  static Map<String, int> decodeRevMap(String revMapJson) {
    final decoded = jsonDecode(revMapJson) as Map<String, Object?>;
    return {
      for (final entry in decoded.entries)
        if (entry.value is int) entry.key: entry.value! as int,
    };
  }

  // ------------------------------------------------------------------
  // Push 结果回写（单事务）
  // ------------------------------------------------------------------

  /// 整个响应在**一个事务**内处理，最后删除 `sync_outbox` 中的该批次。
  Future<PushApplySummary> applyPushResponse({
    required String batchId,
    required PushResponse response,
    required Map<String, int> revMap,
  }) {
    return transaction(() async {
      var accepted = 0;
      var conflicts = 0;
      var rejected = 0;
      var converged = 0;
      var gone = 0;
      var forbiddenEntity = false;
      final toResolve = <SeedConflictToResolve>[];
      final crossBook = <String>[];
      final now = _now;

      for (final result in response.results) {
        final local = await _readRow(result.entity, result.id);
        if (local == null) {
          // 重放幂等缓存响应时本地行可能已被处理；跳过，不产生脏写。
          continue;
        }
        final pushedRev = revMap[revMapKeyOf(result.entity, result.id)];

        if (result.isAccepted) {
          final newVersion = result.version;
          if (newVersion == null) continue;
          // version 无条件推进；sync_status 仅在 local_rev 匹配时置 0。
          await customUpdate(
            'UPDATE ${result.entity.wireName} '
            'SET version = ?, '
            '    sync_status = CASE WHEN local_rev = ? THEN 0 ELSE sync_status END, '
            '    missing_parent_attempts = 0 '
            'WHERE id = ?',
            variables: [
              Variable.withInt(newVersion),
              if (pushedRev == null)
                Variable.withInt(-1)
              else
                Variable.withInt(pushedRev),
              Variable.withString(result.id),
            ],
            updates: {_tableOf(result.entity)},
          );
          accepted++;
          continue;
        }

        if (result.isConflict) {
          if (result.reason == PushRowReason.gone) {
            await _openGoneTicket(
              entity: result.entity,
              rowId: result.id,
              local: local,
              baseVersion: result.baseVersion ?? local['version'] as int,
              now: now,
            );
            await _updateRow(result.entity, result.id, {
              'sync_status': SyncStatus.conflict,
              'missing_parent_attempts': 0,
            });
            gone++;
            continue;
          }

          final serverRow = result.serverRow;
          final localVersion = local['version'] as int;
          // 种子冲突自动收敛：内容完全一致时采用服务端版本、不开本地工单，
          // 但仍须调 resolve(KEEP_SERVER) 关掉服务端工单。
          if (localVersion == 0 &&
              serverRow != null &&
              SyncRowCodec.sameSyncFields(result.entity, local, serverRow)) {
            final serverVersion =
                result.serverVersion ?? _asIntOrNull(serverRow['version']);
            if (serverVersion != null) {
              await _updateRow(result.entity, result.id, {
                'version': serverVersion,
                'sync_status': SyncStatus.synced,
                'missing_parent_attempts': 0,
              });
              if (result.conflictId != null) {
                toResolve.add(
                  SeedConflictToResolve(
                    conflictId: result.conflictId!,
                    entity: result.entity,
                    rowId: result.id,
                    serverVersion: serverVersion,
                  ),
                );
              }
              converged++;
              continue;
            }
          }

          await _openVersionMismatchTicket(
            result: result,
            local: local,
            now: now,
          );
          // 业务字段一个都不覆盖，version 保持原 base version。
          await _updateRow(result.entity, result.id, {
            'sync_status': SyncStatus.conflict,
            'missing_parent_attempts': 0,
          });
          conflicts++;
          continue;
        }

        // REJECTED
        switch (result.reason) {
          case PushRowReason.missingParent:
            final attempts = (local['missing_parent_attempts'] as int? ?? 0) + 1;
            if (attempts >= maxMissingParentRounds) {
              await _updateRow(result.entity, result.id, {
                'sync_status': SyncStatus.rejected,
                'missing_parent_attempts': attempts,
              });
              rejected++;
            } else {
              // 保持 PENDING，父记录同步后重试。
              await _updateRow(result.entity, result.id, {
                'missing_parent_attempts': attempts,
              });
            }
          case PushRowReason.forbiddenEntity:
            forbiddenEntity = true;
            await _updateRow(result.entity, result.id, {
              'sync_status': SyncStatus.rejected,
              'missing_parent_attempts': 0,
            });
            rejected++;
          case PushRowReason.crossBookReference:
            crossBook.add('${result.entity.wireName}/${result.id}');
            await _updateRow(result.entity, result.id, {
              'sync_status': SyncStatus.rejected,
              'missing_parent_attempts': 0,
            });
            rejected++;
          default:
            // VALIDATION_FAILED 与未知原因：毒丸，置 REJECTED，不阻塞队列。
            await _updateRow(result.entity, result.id, {
              'sync_status': SyncStatus.rejected,
              'missing_parent_attempts': 0,
            });
            rejected++;
        }
      }

      await (delete(syncOutbox)..where((t) => t.batchId.equals(batchId))).go();

      return PushApplySummary(
        pushed: response.results.length,
        accepted: accepted,
        conflicts: conflicts,
        rejected: rejected,
        convergedSeeds: converged,
        goneTickets: gone,
        serverConflictsToResolve: toResolve,
        forbiddenEntity: forbiddenEntity,
        crossBookDefects: crossBook,
      );
    });
  }

  // ------------------------------------------------------------------
  // Inbox：下载阶段只写这里，绝不碰业务表
  // ------------------------------------------------------------------

  /// 清理崩溃残留：游标从未推进，重新拉取即可。
  Future<void> clearInboxExcept(String sessionId) async {
    await (delete(syncInbox)..where((t) => t.sessionId.isNotValue(sessionId)))
        .go();
  }

  Future<void> clearInboxSession(String sessionId) async {
    await (delete(syncInbox)..where((t) => t.sessionId.equals(sessionId))).go();
  }

  /// 写入一页下载结果。
  Future<void> writeInbox({
    required String sessionId,
    required String kind,
    required List<RemoteRow> rows,
    required int watermark,
  }) async {
    if (rows.isEmpty) return;
    await batch((b) {
      for (final row in rows) {
        b.insert(
          syncInbox,
          SyncInboxCompanion.insert(
            sessionId: sessionId,
            kind: kind,
            entity: row.entity.wireName,
            rowId: row.id,
            payloadJson: jsonEncode(<String, Object?>{
              'version': row.version,
              'sync_seq': row.syncSeq,
              'fields': row.fields,
              'created_by': row.createdBy,
              'created_by_display_name': row.createdByName,
              'updated_by': row.updatedBy,
              'updated_by_display_name': row.updatedByName,
              'last_device_id': row.lastDeviceId,
            }),
            watermark: watermark,
          ),
        );
      }
    });
  }

  /// Inbox 到齐后**单事务** Apply：`defer_foreign_keys` → 拓扑序 → 版本号幂等
  /// → 不覆盖非 SYNCED 行 → 余额重算 → 推进游标 → 清空 inbox。
  Future<InboxApplySummary> applyInboxSession({
    required String sessionId,
    required int nextCursor,
  }) {
    return transaction(() async {
      await customStatement('PRAGMA defer_foreign_keys = ON;');

      final entries = await (select(syncInbox)
            ..where((t) => t.sessionId.equals(sessionId))
            ..orderBy([(t) => OrderingTerm.asc(t.seqNo)]))
          .get();

      final byEntity = <SyncEntity, List<_InboxRow>>{};
      for (final entry in entries) {
        final entity = SyncEntity.fromWire(entry.entity);
        (byEntity[entity] ??= <_InboxRow>[]).add(_InboxRow.fromEntry(entry));
      }

      var inserted = 0;
      var updated = 0;
      var skipped = 0;
      final affectedAccounts = <String>{};

      for (final entity in SyncEntity.topological) {
        final rows = byEntity[entity] ?? const <_InboxRow>[];
        final ordered = entity == SyncEntity.categories
            ? _parentsFirst(rows)
            : rows;
        for (final row in ordered) {
          final local = await _readRow(entity, row.id);
          if (local == null) {
            if (entity == SyncEntity.transactions && row.isDeleted) {
              // 本地从未拥有过它：直接忽略。
              skipped++;
              continue;
            }
            await _insertRow(entity, {
              'id': row.id,
              'version': row.version,
              'sync_status': SyncStatus.synced,
              'local_rev': 1,
              'missing_parent_attempts': 0,
              'created_by': row.createdBy,
              'created_by_name': row.createdByName,
              'updated_by': row.updatedBy,
              'updated_by_name': row.updatedByName,
              'last_device_id': row.lastDeviceId,
              ...row.localValues,
            });
            _collectAccounts(
              entity,
              {...row.localValues, 'id': row.id},
              affectedAccounts,
            );
            inserted++;
            continue;
          }

          final localVersion = local['version'] as int;
          if (row.version <= localVersion) {
            // 自身写入的回声或旧数据。
            skipped++;
            continue;
          }
          if ((local['sync_status'] as int) != SyncStatus.synced) {
            if ((local['sync_status'] as int) == SyncStatus.conflict) {
              await _refreshOpenTicketsFromPull(entity, local, row);
            }
            // 本地有未决修改（含冲突冻结行）：不覆盖，交给下一轮 Push 冲突判定。
            skipped++;
            continue;
          }

          await _updateRow(entity, row.id, {
            'version': row.version,
            'created_by': row.createdBy,
            'created_by_name': row.createdByName,
            'updated_by': row.updatedBy,
            'updated_by_name': row.updatedByName,
            'last_device_id': row.lastDeviceId,
            ...row.localValues,
          });
          _collectAccounts(entity, local, affectedAccounts);
          _collectAccounts(
            entity,
            {...row.localValues, 'id': row.id},
            affectedAccounts,
          );
          updated++;
        }
      }

      await _recalculateBalances(affectedAccounts);

      final state = await requireState();
      await (update(syncStates)..where((t) => t.bookId.equals(state.bookId)))
          .write(
            SyncStatesCompanion(
              lastSyncSeq: Value(nextCursor),
              lastSyncAtMs: Value(_now),
              applyFailureCount: const Value(0),
            ),
          );
      await clearInboxSession(sessionId);

      return InboxApplySummary(
        inserted: inserted,
        updated: updated,
        skipped: skipped,
        nextCursor: nextCursor,
      );
    });
  }

  // ------------------------------------------------------------------
  // 冲突工单
  // ------------------------------------------------------------------

  /// 冲突与事件的增量刷新（每轮同步后）。
  ///
  /// - [openConflicts]：服务端当前 OPEN 工单，补齐 / 更新；
  /// - [changedConflicts]：`changed_since` 的全部状态变化，处理「工单在服务端已消失」。
  Future<ConflictRefreshSummary> refreshConflicts({
    required List<ServerConflict> openConflicts,
    required List<ServerConflict> changedConflicts,
    required int syncedAtMs,
  }) {
    return transaction(() async {
      final now = _now;
      final openIds = {for (final c in openConflicts) c.conflictId};
      final byId = <String, ServerConflict>{
        for (final c in changedConflicts) c.conflictId: c,
        for (final c in openConflicts) c.conflictId: c,
      };

      var upserted = 0;
      // 先取本机 OPEN 工单快照：upsert 会把其中一部分改成终态，
      // 之后再查就看不到它们，也就不会解冻业务行。
      final localOpenBefore = await (select(syncConflicts)
            ..where((t) => t.state.equals(ConflictState.open)))
          .get();

      for (final conflict in byId.values) {
        await _upsertServerConflict(conflict, now);
        upserted++;
      }

      var vanished = 0;
      var unfrozen = 0;

      for (final ticket in localOpenBefore) {
        final serverId = ticket.serverConflictId;
        if (serverId == null) continue; // GONE / ORPHANED：纯本地工单
        if (openIds.contains(serverId)) continue;

        // 工单在服务端已不是 OPEN：置终态、保留 localRowJson、解除业务行冻结。
        final server = byId[serverId];
        if (server == null) {
          await (update(syncConflicts)..where((t) => t.id.equals(ticket.id)))
              .write(
                SyncConflictsCompanion(
                  state: const Value(ConflictState.resolved),
                  serverUpdatedAtMs: Value(now),
                  note: const Value('服务端已无该工单（状态未知）'),
                ),
              );
        }
        vanished++;

        final entity = SyncEntity.fromWire(ticket.entity);
        if (await _unfreezeRowIfNoOpenTickets(entity, ticket.rowId)) {
          unfrozen++;
        }
      }

      final state = await requireState();
      await (update(syncStates)..where((t) => t.bookId.equals(state.bookId)))
          .write(SyncStatesCompanion(conflictsSyncedAtMs: Value(syncedAtMs)));

      final openCount = await (select(syncConflicts)
            ..where((t) => t.state.equals(ConflictState.open)))
          .get();

      return ConflictRefreshSummary(
        upserted: upserted,
        vanished: vanished,
        unfrozenRows: unfrozen,
        openTickets: openCount.length,
      );
    });
  }

  /// 推进事件游标。
  Future<void> advanceEventCursor(int nextId) async {
    final state = await requireState();
    await (update(syncStates)..where((t) => t.bookId.equals(state.bookId)))
        .write(SyncStatesCompanion(lastEventId: Value(nextId)));
  }

  /// 消解成功后落盘：工单置 RESOLVED、业务行 `sync_status = 0` 解冻，**不再 Push**。
  Future<void> applyResolveSuccess({
    required String entity,
    required String rowId,
    required List<String> localTicketIds,
    required String resolution,
    String? resolvedByName,
    int? resolvedAtMs,
  }) {
    return transaction(() async {
      final now = _now;
      for (final id in localTicketIds) {
        await (update(syncConflicts)..where((t) => t.id.equals(id))).write(
          SyncConflictsCompanion(
            state: const Value(ConflictState.resolved),
            resolution: Value(resolution),
            resolvedAtMs: Value(resolvedAtMs ?? now),
            resolvedByName: Value(resolvedByName),
            serverUpdatedAtMs: Value(now),
          ),
        );
      }
      await _unfreezeRowIfNoOpenTickets(
        SyncEntity.fromWire(entity),
        rowId,
        applyServerRow: resolution == ConflictResolution.keepServer,
      );
    });
  }

  /// 该行全部 OPEN 工单（resolve 必须一并处理）。
  Future<List<SyncConflict>> openTicketsForRow(String entity, String rowId) {
    return (select(syncConflicts)
          ..where(
            (t) =>
                t.entity.equals(entity) &
                t.rowId.equals(rowId) &
                t.state.equals(ConflictState.open),
          ))
        .get();
  }

  /// GONE + 以新 UUID 重建：原 id 在服务端已不存在，`base_version > 0` 永远 GONE。
  ///
  /// 只支持 `transactions`（没有子记录引用它）；骨架行仍被本地引用时拒绝，
  /// 避免静默制造悬空引用。
  Future<String> recreateGoneRow({
    required String entity,
    required String rowId,
    required String ticketId,
  }) {
    return transaction(() async {
      final syncEntity = SyncEntity.fromWire(entity);
      if (syncEntity != SyncEntity.transactions) {
        throw ConflictActionException(
          'GONE 重建仅支持账单行；$entity 行请改用「放弃」或先迁移引用它的记录',
        );
      }
      final local = await _readRow(syncEntity, rowId);
      if (local == null) {
        throw ConflictActionException('本地已不存在该行：$entity/$rowId');
      }

      final newId = newUuidV7();
      final values = <String, Object?>{
        for (final column in SyncEntitySchema.metaColumns)
          column: switch (column) {
            'id' => newId,
            'version' => 0,
            'sync_status' => SyncStatus.pending,
            'local_rev' => 1,
            'missing_parent_attempts' => 0,
            _ => null,
          },
        for (final column in SyncEntitySchema.ownershipColumns) column: null,
        for (final column in SyncRowCodec.schemaOf(syncEntity).syncLocalColumns)
          column: local[column],
      };
      await _insertRow(syncEntity, values);
      await customUpdate(
        'DELETE FROM ${syncEntity.wireName} WHERE id = ?',
        variables: [Variable.withString(rowId)],
        updates: {_tableOf(syncEntity)},
      );

      await (update(syncConflicts)..where((t) => t.id.equals(ticketId))).write(
        SyncConflictsCompanion(
          state: const Value(ConflictState.resolved),
          resolution: const Value(ConflictResolution.recreated),
          resolvedAtMs: Value(_now),
          serverUpdatedAtMs: Value(_now),
        ),
      );
      return newId;
    });
  }

  /// GONE + 放弃：本地硬删除，工单置 `RESOLVED / DISCARDED`，
  /// `localRowJson` 保留 90 天。
  Future<void> discardGoneRow({
    required String entity,
    required String rowId,
    required String ticketId,
  }) {
    return transaction(() async {
      final syncEntity = SyncEntity.fromWire(entity);
      final references = await _referenceCount(syncEntity, rowId);
      if (references > 0) {
        throw ConflictActionException(
          '$entity/$rowId 仍被本机 $references 条记录引用，不能直接放弃',
        );
      }
      await customUpdate(
        'DELETE FROM ${syncEntity.wireName} WHERE id = ?',
        variables: [Variable.withString(rowId)],
        updates: {_tableOf(syncEntity)},
      );
      await (update(syncConflicts)..where((t) => t.id.equals(ticketId))).write(
        SyncConflictsCompanion(
          state: const Value(ConflictState.resolved),
          resolution: const Value(ConflictResolution.discarded),
          resolvedAtMs: Value(_now),
          serverUpdatedAtMs: Value(_now),
        ),
      );
    });
  }

  /// 「两个都保留」：对冲突行 resolve(KEEP_INCOMING) 的同时，以**全新 UUIDv7**、
  /// `version = 0` 重建对端版本作为一笔新账单并正常 Push。
  Future<String> recreateFromServerRow({
    required String entity,
    required String rowId,
    required String serverRowJson,
  }) {
    return transaction(() async {
      final syncEntity = SyncEntity.fromWire(entity);
      if (syncEntity != SyncEntity.transactions) {
        throw ConflictActionException('「两个都保留」仅支持账单行');
      }
      final serverRow = jsonDecode(serverRowJson) as Map<String, Object?>;
      final localValues = SyncRowCodec.toLocalValues(syncEntity, serverRow);
      localValues['book_id'] ??= (await readState())?.bookId;
      const requiredColumns = [
        'book_id',
        'account_id',
        'tx_type',
        'amount',
        'occurred_at_ms',
        'created_at_ms',
        'updated_at_ms',
      ];
      for (final column in requiredColumns) {
        if (!localValues.containsKey(column) || localValues[column] == null) {
          throw ConflictActionException('服务端行缺少必填字段 $column，无法重建');
        }
      }

      final newId = newUuidV7();
      await _insertRow(syncEntity, {
        'id': newId,
        'version': 0,
        'sync_status': SyncStatus.pending,
        'local_rev': 1,
        'missing_parent_attempts': 0,
        for (final column in SyncEntitySchema.ownershipColumns) column: null,
        ...localValues,
      });
      return newId;
    });
  }

  /// 每日首次同步后清理：非 OPEN 且超过 90 天的工单。OPEN 工单**永不**清理。
  Future<int> pruneResolvedTickets({int retentionDays = ticketRetentionDays}) {
    return transaction(() async {
      final cutoff = _now - retentionDays * 24 * 3600 * 1000;
      return customUpdate(
        "DELETE FROM sync_conflicts WHERE state <> 'OPEN' "
        'AND COALESCE(resolved_at_ms, opened_at_ms) < ?',
        variables: [Variable.withInt(cutoff)],
        updates: {syncConflicts},
      );
    });
  }

  // ------------------------------------------------------------------
  // 重置
  // ------------------------------------------------------------------

  /// Soft Reset 的单事务原子替换：**快照全部落 inbox 后才替换**，
  /// 暂存记录保留**原始 base version**（P0 #2）。
  Future<void> softResetApply({
    required String sessionId,
    required int watermark,
  }) {
    return transaction(() async {
      await customStatement('PRAGMA defer_foreign_keys = ON;');

      // 1. 暂存全部非 SYNCED 记录（含 PENDING / CONFLICT / REJECTED）
      final stash = <SyncEntity, List<Map<String, Object?>>>{};
      for (final entity in SyncEntity.topological) {
        final rows = await customSelect(
          'SELECT * FROM ${entity.wireName} WHERE sync_status <> 0',
        ).get();
        stash[entity] = rows.map((r) => r.data).toList();
      }

      final inbox = await _readInbox(sessionId);

      // 2. 清空本地业务数据（子表优先）；sync_conflicts 不清空
      for (final entity in SyncEntity.topological.reversed) {
        await customUpdate(
          'DELETE FROM ${entity.wireName}',
          updates: {_tableOf(entity)},
        );
      }
      await customUpdate(
        'DELETE FROM local_account_balances',
        updates: {localAccountBalances},
      );

      // 3. 写入快照基线
      final baselineIds = <SyncEntity, Set<String>>{};
      for (final entity in SyncEntity.topological) {
        final ids = baselineIds[entity] = <String>{};
        final rows = entity == SyncEntity.categories
            ? _parentsFirst(inbox[entity] ?? const <_InboxRow>[])
            : (inbox[entity] ?? const <_InboxRow>[]);
        for (final row in rows) {
          await _insertRow(entity, {
            'id': row.id,
            'version': row.version,
            'sync_status': SyncStatus.synced,
            'local_rev': 1,
            'missing_parent_attempts': 0,
            'created_by': row.createdBy,
            'created_by_name': row.createdByName,
            'updated_by': row.updatedBy,
            'updated_by_name': row.updatedByName,
            'last_device_id': row.lastDeviceId,
            ...row.localValues,
          });
          ids.add(row.id);
        }
      }

      // 4. 按拓扑顺序合并暂存记录（严禁覆盖 base version）
      for (final entity in SyncEntity.topological) {
        for (final row in stash[entity]!) {
          final id = row['id'] as String;
          if (baselineIds[entity]!.contains(id)) {
            // 情况 1：基线已存在 → 用暂存行覆盖业务字段，但**保留原始 version**。
            final values = <String, Object?>{
              for (final column in SyncEntitySchema.metaColumns)
                column: row[column],
              for (final column in SyncEntitySchema.ownershipColumns)
                column: row[column],
              for (final column in SyncRowCodec.schemaOf(entity).syncLocalColumns)
                column: row[column],
            }..remove('id');
            await _updateRow(entity, id, values);
            continue;
          }

          // 情况 2：基线中不存在
          final missing = await _missingParents(entity, row);
          if (missing.isEmpty) {
            await _insertRow(entity, row);
            continue;
          }

          final onlyCategoryMissing =
              entity == SyncEntity.transactions &&
              missing.length == 1 &&
              missing.single == 'category_id';
          if (onlyCategoryMissing) {
            await _insertRow(entity, {...row, 'category_id': null});
          }
          await _openOrphanTicket(
            entity: entity,
            row: row,
            missingParents: missing,
            insertedWithoutCategory: onlyCategoryMissing,
          );
        }
      }

      // 5. 全量重算余额
      final allAccounts = await customSelect('SELECT id FROM accounts').get();
      await _recalculateBalances(
        allAccounts.map((r) => r.read<String>('id')),
      );

      // 6. 状态与清理：游标取快照**起始水位**
      final state = await requireState();
      await (update(syncStates)..where((t) => t.bookId.equals(state.bookId)))
          .write(
            SyncStatesCompanion(
              lastSyncSeq: Value(watermark),
              lastSyncAtMs: Value(_now),
              applyFailureCount: const Value(0),
              syncPaused: const Value(false),
              pauseReason: const Value(null),
            ),
          );
      await clearInboxSession(sessionId);
    });
  }

  /// Hard Reset 的单事务原子替换：丢弃本地脏数据，对齐目标纪元。
  Future<void> hardResetApply({
    required String sessionId,
    required int watermark,
    required int targetEpoch,
  }) {
    return transaction(() async {
      await customStatement('PRAGMA defer_foreign_keys = ON;');

      final inbox = await _readInbox(sessionId);

      await customUpdate('DELETE FROM sync_outbox', updates: {syncOutbox});
      for (final entity in SyncEntity.topological.reversed) {
        await customUpdate(
          'DELETE FROM ${entity.wireName}',
          updates: {_tableOf(entity)},
        );
      }
      await customUpdate(
        'DELETE FROM local_account_balances',
        updates: {localAccountBalances},
      );
      // 本地工单已按流程导出；服务端工单不受影响，下一轮 changed_since 会拉回。
      await customUpdate(
        'DELETE FROM sync_conflicts',
        updates: {syncConflicts},
      );

      for (final entity in SyncEntity.topological) {
        final rows = entity == SyncEntity.categories
            ? _parentsFirst(inbox[entity] ?? const <_InboxRow>[])
            : (inbox[entity] ?? const <_InboxRow>[]);
        for (final row in rows) {
          await _insertRow(entity, {
            'id': row.id,
            'version': row.version,
            'sync_status': SyncStatus.synced,
            'local_rev': 1,
            'missing_parent_attempts': 0,
            'created_by': row.createdBy,
            'created_by_name': row.createdByName,
            'updated_by': row.updatedBy,
            'updated_by_name': row.updatedByName,
            'last_device_id': row.lastDeviceId,
            ...row.localValues,
          });
        }
      }

      final allAccounts = await customSelect('SELECT id FROM accounts').get();
      await _recalculateBalances(
        allAccounts.map((r) => r.read<String>('id')),
      );

      final state = await requireState();
      await (update(syncStates)..where((t) => t.bookId.equals(state.bookId)))
          .write(
            SyncStatesCompanion(
              syncEpoch: Value(targetEpoch),
              lastSyncSeq: Value(watermark),
              lastSyncAtMs: Value(_now),
              applyFailureCount: const Value(0),
              syncPaused: const Value(false),
              pauseReason: const Value(null),
            ),
          );
      await clearInboxSession(sessionId);
    });
  }

  // ------------------------------------------------------------------
  // 统计与导出
  // ------------------------------------------------------------------

  Future<UnsyncedSummary> countUnsynced() async {
    final byEntity = <SyncEntity, int>{};
    for (final entity in SyncEntity.topological) {
      final row = await customSelect(
        'SELECT COUNT(*) AS c FROM ${entity.wireName} WHERE sync_status <> 0',
      ).getSingle();
      byEntity[entity] = row.read<int>('c');
    }
    final open = await (select(syncConflicts)
          ..where((t) => t.state.equals(ConflictState.open)))
        .get();
    return UnsyncedSummary(
      byEntity: byEntity,
      hasOutboxBatch: await currentBatch() != null,
      openTickets: open.length,
    );
  }

  /// 救援导出：未同步行 + 在途批次 + OPEN 工单（`localRowJson` / `serverRowJson`
  /// 是本机那份未上传版本在服务端之外的唯一副本）。
  Future<RescueExport> buildRescueExport() async {
    final state = await requireState();
    final unsynced = <String, Object?>{};
    var unsyncedRows = 0;
    for (final entity in SyncEntity.topological) {
      final rows = await customSelect(
        'SELECT * FROM ${entity.wireName} WHERE sync_status <> 0',
      ).get();
      unsynced[entity.wireName] = rows.map((r) => r.data).toList();
      unsyncedRows += rows.length;
    }

    final batches = await select(syncOutbox).get();
    final openTickets = await (select(syncConflicts)
          ..where((t) => t.state.equals(ConflictState.open)))
        .get();

    final document = <String, Object?>{
      'exported_at_ms': _now,
      'book_id': state.bookId,
      'epoch': state.syncEpoch,
      'cursor': state.lastSyncSeq,
      'unsynced_rows': unsynced,
      'outbox_batches': [
        for (final batch in batches)
          {
            'batch_id': batch.batchId,
            'sync_epoch': batch.syncEpoch,
            'payload_json': batch.payloadJson,
            'rev_map_json': batch.revMapJson,
            'attempt_count': batch.attemptCount,
            'created_at_ms': batch.createdAtMs,
          },
      ],
      'open_conflicts': [
        for (final ticket in openTickets)
          {
            'id': ticket.id,
            'server_conflict_id': ticket.serverConflictId,
            'entity': ticket.entity,
            'row_id': ticket.rowId,
            'kind': ticket.kind,
            'base_version': ticket.baseVersion,
            'server_version': ticket.serverVersion,
            'local_row_json': ticket.localRowJson,
            'server_row_json': ticket.serverRowJson,
            'diff_fields_json': ticket.diffFieldsJson,
            'opened_at_ms': ticket.openedAtMs,
          },
      ],
    };

    return RescueExport(
      document: document,
      unsyncedRows: unsyncedRows,
      openTickets: openTickets.length,
      hasOutboxBatch: batches.isNotEmpty,
    );
  }

  /// 409 对齐「仅带入离线新建账单」：Hard Reset **之前**抓取候选行。
  ///
  /// 只允许 `version == 0 && !isDeleted` 的存活账单；**严禁**跨纪元重放
  /// `version > 0` 的旧更新或软删除（ABA 数据篡改）。
  Future<List<Map<String, Object?>>> captureCarryOverCandidates(
    List<String> rowIds,
  ) async {
    final result = <Map<String, Object?>>[];
    for (final id in rowIds) {
      final row = await _readRow(SyncEntity.transactions, id);
      if (row == null) continue;
      if ((row['version'] as int) != 0) continue;
      if ((row['is_deleted'] as int? ?? 0) != 0) continue;
      result.add(row);
    }
    return result;
  }

  /// 把抓取的离线新建账单以**全新 UUIDv7**、`version = 0` 写入新纪元账本。
  ///
  /// 引用在新纪元中失效的行返回在 [CarryOverResult.rejected] 里，由用户重新选择。
  Future<CarryOverResult> reinsertCarryOverRows(
    List<Map<String, Object?>> rows,
  ) {
    return transaction(() async {
      final inserted = <String>[];
      final rejected = <String, List<String>>{};

      for (final row in rows) {
        final missing = await _missingParents(SyncEntity.transactions, row);
        if (missing.isNotEmpty) {
          rejected[row['id'] as String] = missing;
          continue;
        }
        final newId = newUuidV7();
        await _insertRow(SyncEntity.transactions, {
          ...row,
          'id': newId,
          'version': 0,
          'sync_status': SyncStatus.pending,
          'local_rev': 1,
          'missing_parent_attempts': 0,
          for (final column in SyncEntitySchema.ownershipColumns) column: null,
        });
        inserted.add(newId);
      }

      if (inserted.isNotEmpty) {
        final affected = <String>{};
        for (final row in rows) {
          _collectAccounts(SyncEntity.transactions, row, affected);
        }
        await _recalculateBalances(affected);
      }
      return CarryOverResult(inserted: inserted, rejected: rejected);
    });
  }

  // ------------------------------------------------------------------
  // 内部：行读写
  // ------------------------------------------------------------------

  ResultSetImplementation _tableOf(SyncEntity entity) {
    switch (entity) {
      case SyncEntity.books:
        return attachedDatabase.books;
      case SyncEntity.accounts:
        return attachedDatabase.accounts;
      case SyncEntity.categories:
        return attachedDatabase.categories;
      case SyncEntity.transactions:
        return attachedDatabase.transactions;
    }
  }

  Future<Map<String, Object?>?> _readRow(SyncEntity entity, String id) async {
    final rows = await customSelect(
      'SELECT * FROM ${entity.wireName} WHERE id = ?',
      variables: [Variable.withString(id)],
    ).get();
    return rows.isEmpty ? null : rows.first.data;
  }

  Future<List<Map<String, Object?>>> _pendingRows(SyncEntity entity) async {
    final order = entity == SyncEntity.categories
        ? 'ORDER BY CASE WHEN parent_id IS NULL THEN 0 ELSE 1 END, id'
        : 'ORDER BY id';
    final rows = await customSelect(
      'SELECT * FROM ${entity.wireName} WHERE sync_status = 1 $order',
    ).get();
    return rows.map((r) => r.data).toList();
  }

  /// 写入还原预览库（独立文件，仅包含四张业务表 + 余额缓存）。
  Future<void> writeRestorePreview({
    required String bookId,
    required String userId,
    required String deviceId,
    required int epoch,
    required int snapshotSeq,
    required Map<SyncEntity, List<Map<String, Object?>>> tables,
  }) {
    return transaction(() async {
      await customStatement('PRAGMA defer_foreign_keys = ON;');
      await into(syncStates).insert(
        SyncStatesCompanion.insert(
          bookId: bookId,
          userId: userId,
          deviceId: deviceId,
          syncEpoch: Value(epoch),
          lastSyncSeq: Value(snapshotSeq),
          syncPaused: const Value(true),
          pauseReason: const Value('RESTORE_PREVIEW'),
          registeredAtMs: Value(_now),
        ),
        mode: InsertMode.insertOrReplace,
      );

      for (final entity in SyncEntity.topological) {
        final rawRows = tables[entity] ?? const <Map<String, Object?>>[];
        final rows = entity == SyncEntity.categories
            ? _parentsFirstMaps(rawRows)
            : rawRows;
        for (final wire in rows) {
          final id = wire['id'] as String;
          final version = _asIntOrNull(wire['version']) ?? 1;
          final values = SyncRowCodec.toLocalValues(entity, wire);
          await _insertRow(entity, {
            'id': id,
            'version': version,
            'sync_status': SyncStatus.synced,
            'local_rev': 1,
            'missing_parent_attempts': 0,
            'created_by': wire['created_by'],
            'created_by_name': wire['created_by_display_name'],
            'updated_by': wire['updated_by'],
            'updated_by_name': wire['updated_by_display_name'],
            'last_device_id': wire['last_device_id'],
            ...values,
          });
        }
      }

      final allAccounts = await customSelect('SELECT id FROM accounts').get();
      await _recalculateBalances(
        allAccounts.map((r) => r.read<String>('id')),
      );
    });
  }

  Future<void> _insertRow(
    SyncEntity entity,
    Map<String, Object?> values,
  ) async {
    var effectiveValues = values;
    if (entity != SyncEntity.books && effectiveValues['book_id'] == null) {
      final state = await readState();
      if (state != null) {
        effectiveValues = {...effectiveValues, 'book_id': state.bookId};
      }
    }
    // 插入时省略 null 列：nullable 列默认 NULL，NOT NULL DEFAULT 列沿用表默认值，
    // 避免远端因字段存在性语义省略默认值字段时触发 NOT NULL 失败。
    final columns = [
      for (final column in SyncRowCodec.schemaOf(entity).insertColumns)
        if (effectiveValues[column] != null) column,
    ];
    final placeholders = List.filled(columns.length, '?').join(', ');
    await customUpdate(
      'INSERT INTO ${entity.wireName} (${columns.join(', ')}) '
      'VALUES ($placeholders)',
      variables: [for (final column in columns) _bind(effectiveValues[column])],
      updates: {_tableOf(entity)},
    );
  }

  Future<void> _updateRow(
    SyncEntity entity,
    String id,
    Map<String, Object?> values,
  ) async {
    if (values.isEmpty) return;
    final assignments = values.keys.map((c) => '$c = ?').join(', ');
    await customUpdate(
      'UPDATE ${entity.wireName} SET $assignments WHERE id = ?',
      variables: [
        for (final key in values.keys) _bind(values[key]),
        Variable.withString(id),
      ],
      updates: {_tableOf(entity)},
    );
  }

  Future<void> _setSyncStatus(
    SyncEntity entity,
    String id,
    int syncStatus,
  ) => _updateRow(entity, id, {'sync_status': syncStatus});

  Variable _bind(Object? value) {
    if (value == null) return Variable<int>(null);
    if (value is int) return Variable.withInt(value);
    if (value is bool) return Variable.withBool(value);
    if (value is String) return Variable.withString(value);
    throw LedgerValidationException('不支持的绑定类型（同步表禁止浮点）：${value.runtimeType}');
  }

  /// 父分类先于子分类（层级最多两级）。
  List<_InboxRow> _parentsFirst(List<_InboxRow> rows) {
    final parents = <_InboxRow>[];
    final children = <_InboxRow>[];
    for (final row in rows) {
      if (row.localValues['parent_id'] == null) {
        parents.add(row);
      } else {
        children.add(row);
      }
    }
    return [...parents, ...children];
  }

  List<Map<String, Object?>> _parentsFirstMaps(
    List<Map<String, Object?>> rows,
  ) {
    final parents = <Map<String, Object?>>[];
    final children = <Map<String, Object?>>[];
    for (final row in rows) {
      if (row['parent_id'] == null) {
        parents.add(row);
      } else {
        children.add(row);
      }
    }
    return [...parents, ...children];
  }

  void _collectAccounts(
    SyncEntity entity,
    Map<String, Object?> values,
    Set<String> into,
  ) {
    if (entity == SyncEntity.accounts) {
      final id = values['id'];
      if (id is String) into.add(id);
      return;
    }
    if (entity != SyncEntity.transactions) return;
    for (final key in ['account_id', 'to_account_id']) {
      final value = values[key];
      if (value is String) into.add(value);
    }
  }

  Future<void> _recalculateBalances(Iterable<String> accountIds) async {
    final ids = accountIds.toSet();
    if (ids.isEmpty) return;
    final now = _now;
    for (final id in ids) {
      await customUpdate(
        '''
INSERT INTO local_account_balances (account_id, computed_balance, recalculated_at_ms)
SELECT a.id,
       a.initial_balance
     + COALESCE((SELECT SUM(CASE t.tx_type WHEN 2 THEN t.amount ELSE -t.amount END)
                 FROM transactions t
                 WHERE t.account_id = a.id AND t.is_deleted = 0), 0)
     + COALESCE((SELECT SUM(COALESCE(t.to_amount, t.amount))
                 FROM transactions t
                 WHERE t.to_account_id = a.id AND t.is_deleted = 0 AND t.tx_type = 3), 0),
       ?
FROM accounts a
WHERE a.id = ?
ON CONFLICT (account_id) DO UPDATE
SET computed_balance = excluded.computed_balance,
    recalculated_at_ms = excluded.recalculated_at_ms;
''',
        variables: [Variable.withInt(now), Variable.withString(id)],
        updates: {localAccountBalances},
      );
    }
  }

  Future<Map<SyncEntity, List<_InboxRow>>> _readInbox(String sessionId) async {
    final entries = await (select(syncInbox)
          ..where((t) => t.sessionId.equals(sessionId))
          ..orderBy([(t) => OrderingTerm.asc(t.seqNo)]))
        .get();
    final result = <SyncEntity, List<_InboxRow>>{};
    for (final entry in entries) {
      final entity = SyncEntity.fromWire(entry.entity);
      (result[entity] ??= <_InboxRow>[]).add(_InboxRow.fromEntry(entry));
    }
    return result;
  }

  /// 行引用的父记录在本地是否缺失。
  Future<List<String>> _missingParents(
    SyncEntity entity,
    Map<String, Object?> row,
  ) async {
    final missing = <String>[];
    Future<bool> exists(SyncEntity parent, Object? id) async {
      if (id == null) return true;
      return (await _readRow(parent, id as String)) != null;
    }

    switch (entity) {
      case SyncEntity.books:
        break;
      case SyncEntity.accounts:
      case SyncEntity.categories:
        if (!await exists(SyncEntity.books, row['book_id'])) {
          missing.add('book_id');
        }
      case SyncEntity.transactions:
        if (!await exists(SyncEntity.books, row['book_id'])) {
          missing.add('book_id');
        }
        if (!await exists(SyncEntity.accounts, row['account_id'])) {
          missing.add('account_id');
        }
        if (!await exists(SyncEntity.accounts, row['to_account_id'])) {
          missing.add('to_account_id');
        }
        if (!await exists(SyncEntity.categories, row['category_id'])) {
          missing.add('category_id');
        }
    }
    return missing;
  }

  Future<int> _referenceCount(SyncEntity entity, String rowId) async {
    switch (entity) {
      case SyncEntity.books:
        final accounts = await _count(
          'SELECT COUNT(*) AS c FROM accounts WHERE book_id = ?',
          rowId,
        );
        final categories = await _count(
          'SELECT COUNT(*) AS c FROM categories WHERE book_id = ?',
          rowId,
        );
        final transactions = await _count(
          'SELECT COUNT(*) AS c FROM transactions WHERE book_id = ?',
          rowId,
        );
        return accounts + categories + transactions;
      case SyncEntity.accounts:
        return _count(
          'SELECT COUNT(*) AS c FROM transactions '
          'WHERE account_id = ? OR to_account_id = ?',
          rowId,
          second: rowId,
        );
      case SyncEntity.categories:
        final children = await _count(
          'SELECT COUNT(*) AS c FROM categories WHERE parent_id = ?',
          rowId,
        );
        final transactions = await _count(
          'SELECT COUNT(*) AS c FROM transactions WHERE category_id = ?',
          rowId,
        );
        return children + transactions;
      case SyncEntity.transactions:
        return 0;
    }
  }

  Future<int> _count(String sql, String value, {String? second}) async {
    final row = await customSelect(
      sql,
      variables: [
        Variable.withString(value),
        if (second != null) Variable.withString(second),
      ],
    ).getSingle();
    return row.read<int>('c');
  }

  // ------------------------------------------------------------------
  // 内部：工单
  // ------------------------------------------------------------------

  Future<void> _openVersionMismatchTicket({
    required PushRowResult result,
    required Map<String, Object?> local,
    required int now,
  }) async {
    final serverRow = result.serverRow ?? const <String, Object?>{};
    final diff = SyncRowCodec.diffWireFields(result.entity, local, serverRow);
    final conflictId = result.conflictId;

    final existing = conflictId == null
        ? null
        : await (select(syncConflicts)
                ..where((t) => t.serverConflictId.equals(conflictId)))
              .getSingleOrNull();

    final companion = SyncConflictsCompanion(
      entity: Value(result.entity.wireName),
      rowId: Value(result.id),
      kind: const Value(ConflictKind.versionMismatch),
      state: const Value(ConflictState.open),
      baseVersion: Value(result.baseVersion ?? local['version'] as int),
      serverVersion: Value(
        result.serverVersion ?? _asIntOrNull(serverRow['version']),
      ),
      localRowJson: Value(jsonEncode(local)),
      serverRowJson: Value(jsonEncode(serverRow)),
      diffFieldsJson: Value(jsonEncode(diff)),
      remoteActorUserId: Value(serverRow['updated_by'] as String?),
      remoteActorName: Value(serverRow['updated_by_display_name'] as String?),
      remoteDeviceId: Value(serverRow['last_device_id'] as String?),
      remoteUpdatedAtMs: Value(_asTimeMsOrNull(serverRow['updated_at'])),
      serverUpdatedAtMs: Value(now),
    );

    if (existing != null) {
      await (update(syncConflicts)..where((t) => t.id.equals(existing.id)))
          .write(companion);
      return;
    }

    await into(syncConflicts).insert(
      companion.copyWith(
        id: Value(newUuidV7()),
        serverConflictId: Value(conflictId),
        openedAtMs: Value(now),
      ),
    );
  }

  Future<void> _openGoneTicket({
    required SyncEntity entity,
    required String rowId,
    required Map<String, Object?> local,
    required int baseVersion,
    required int now,
  }) async {
    final existing = await (select(syncConflicts)
          ..where(
            (t) =>
                t.entity.equals(entity.wireName) &
                t.rowId.equals(rowId) &
                t.kind.equals(ConflictKind.gone) &
                t.state.equals(ConflictState.open),
          ))
        .getSingleOrNull();
    if (existing != null) return;

    await into(syncConflicts).insert(
      SyncConflictsCompanion.insert(
        id: newUuidV7(),
        entity: entity.wireName,
        rowId: rowId,
        kind: ConflictKind.gone,
        state: ConflictState.open,
        baseVersion: baseVersion,
        localRowJson: jsonEncode(local),
        openedAtMs: now,
        serverUpdatedAtMs: now,
      ),
    );
  }

  Future<void> _openOrphanTicket({
    required SyncEntity entity,
    required Map<String, Object?> row,
    required List<String> missingParents,
    required bool insertedWithoutCategory,
  }) async {
    final now = _now;
    await into(syncConflicts).insert(
      SyncConflictsCompanion.insert(
        id: newUuidV7(),
        entity: entity.wireName,
        rowId: row['id'] as String,
        kind: ConflictKind.orphaned,
        state: ConflictState.open,
        baseVersion: row['version'] as int? ?? 0,
        localRowJson: jsonEncode(row),
        diffFieldsJson: Value(jsonEncode(missingParents)),
        openedAtMs: now,
        serverUpdatedAtMs: now,
        note: Value(
          insertedWithoutCategory
              ? '父分类已不存在，已按「未分类」插入'
              : '父记录已不存在，未插入业务表：${missingParents.join(', ')}',
        ),
      ),
    );
  }

  Future<void> _upsertServerConflict(ServerConflict conflict, int now) async {
    final existing = await (select(syncConflicts)
          ..where((t) => t.serverConflictId.equals(conflict.conflictId)))
        .getSingleOrNull();

    final serverRow = conflict.serverRow;
    final local = await _readRow(conflict.entity, conflict.rowId);
    final diff = (serverRow == null || local == null)
        ? const <String>[]
        : SyncRowCodec.diffWireFields(conflict.entity, local, serverRow);

    final companion = SyncConflictsCompanion(
      entity: Value(conflict.entity.wireName),
      rowId: Value(conflict.rowId),
      kind: const Value(ConflictKind.versionMismatch),
      state: Value(conflict.status),
      resolution: Value(conflict.resolution),
      invalidatedReason: Value(conflict.invalidatedReason),
      baseVersion: Value(conflict.baseVersion),
      serverVersion: Value(conflict.serverVersion),
      serverRowJson: Value(serverRow == null ? null : jsonEncode(serverRow)),
      diffFieldsJson: Value(jsonEncode(diff)),
      remoteActorUserId: Value(
        serverRow?['updated_by'] as String? ?? conflict.pusherUserId,
      ),
      remoteActorName: Value(
        serverRow?['updated_by_display_name'] as String? ??
            conflict.pusherDisplayName,
      ),
      remoteDeviceId: Value(serverRow?['last_device_id'] as String?),
      remoteUpdatedAtMs: Value(_asTimeMsOrNull(serverRow?['updated_at'])),
      resolvedAtMs: Value(conflict.resolvedAtMs),
      resolvedByName: Value(conflict.resolvedBy),
      serverUpdatedAtMs: Value(conflict.updatedAtMs),
    );

    if (existing != null) {
      // 本机那份未上传版本只存在 localRowJson 里，绝不覆盖。
      await (update(syncConflicts)..where((t) => t.id.equals(existing.id)))
          .write(companion);
      return;
    }

    // 服务端工单在本地没有对应记录：由其他成员推送产生。
    // 本机行会由 Pull 对齐服务端版本，这里只建工单供「待处理」列表可见。
    await into(syncConflicts).insert(
      companion.copyWith(
        id: Value(newUuidV7()),
        serverConflictId: Value(conflict.conflictId),
        localRowJson: Value(jsonEncode(local ?? const <String, Object?>{})),
        openedAtMs: Value(conflict.createdAtMs > 0 ? conflict.createdAtMs : now),
      ),
    );
  }

  /// Pull 遇到 `sync_status = 2` 冲突行时，不覆盖业务行但刷新本地 OPEN 工单的
  /// `serverRowJson` / `serverVersion` / `diffFieldsJson` / 对端 actor（`02 §4` / `03 §5`）。
  Future<void> _refreshOpenTicketsFromPull(
    SyncEntity entity,
    Map<String, Object?> local,
    _InboxRow row,
  ) async {
    final openTickets = await openTicketsForRow(entity.wireName, row.id);
    if (openTickets.isEmpty) return;

    // 服务端 Pull 行默认省略 URL 级作用域字段 book_id；比较 Diff 前补齐避免误报差异。
    final serverRowForDiff =
        entity != SyncEntity.books &&
            !row.serverRow.containsKey('book_id') &&
            local['book_id'] != null
        ? <String, Object?>{'book_id': local['book_id'], ...row.serverRow}
        : row.serverRow;
    final diff = SyncRowCodec.diffWireFields(entity, local, serverRowForDiff);
    final serverRowEncoded = jsonEncode(row.serverRow);
    final diffEncoded = jsonEncode(diff);
    final remoteUpdatedAtMs =
        _asTimeMsOrNull(row.serverRow['updated_at']) ??
        _asIntOrNull(row.localValues['updated_at_ms']);

    for (final ticket in openTickets) {
      if (ticket.serverVersion != null && ticket.serverVersion! >= row.version) {
        continue;
      }
      await (update(syncConflicts)..where((t) => t.id.equals(ticket.id))).write(
        SyncConflictsCompanion(
          serverVersion: Value(row.version),
          serverRowJson: Value(serverRowEncoded),
          diffFieldsJson: Value(diffEncoded),
          remoteActorUserId: Value(row.updatedBy),
          remoteActorName: Value(row.updatedByName),
          remoteDeviceId: row.lastDeviceId != null
              ? Value(row.lastDeviceId)
              : const Value.absent(),
          remoteUpdatedAtMs: Value(remoteUpdatedAtMs),
        ),
      );
    }
  }

  /// 该行已无 OPEN 工单时解除冻结：`sync_status = 0`；
  /// 仅当 [applyServerRow] 为 true（KEEP_SERVER 或服务端已消解）且工单里的
  /// `serverRowJson` 版本更高时才覆盖本地行，避免 KEEP_INCOMING / MERGED 被旧服务端行回盖。
  Future<bool> _unfreezeRowIfNoOpenTickets(
    SyncEntity entity,
    String rowId, {
    bool applyServerRow = true,
  }) async {
    final open = await openTicketsForRow(entity.wireName, rowId);
    if (open.isNotEmpty) return false;

    final local = await _readRow(entity, rowId);
    if (local == null) return false;
    if ((local['sync_status'] as int) != SyncStatus.conflict) return false;

    await _setSyncStatus(entity, rowId, SyncStatus.synced);

    if (applyServerRow) {
      final tickets = await (select(syncConflicts)
            ..where(
              (t) => t.entity.equals(entity.wireName) & t.rowId.equals(rowId),
            ))
          .get();
      for (final ticket in tickets.reversed) {
        final serverRowJson = ticket.serverRowJson;
        if (serverRowJson == null) continue;
        final serverRow = jsonDecode(serverRowJson) as Map<String, Object?>;
        final serverVersion =
            ticket.serverVersion ?? _asIntOrNull(serverRow['version']);
        if (serverVersion == null) continue;
        if (serverVersion <= (local['version'] as int)) continue;

        final values = SyncRowCodec.toLocalValues(entity, serverRow);
        await _updateRow(entity, rowId, {
          'version': serverVersion,
          'created_by': serverRow['created_by'],
          'created_by_name': serverRow['created_by_display_name'],
          'updated_by': serverRow['updated_by'],
          'updated_by_name': serverRow['updated_by_display_name'],
          'last_device_id': serverRow['last_device_id'],
          ...values,
        });
        break;
      }
    }

    final affected = <String>{};
    _collectAccounts(entity, local, affected);
    final current = await _readRow(entity, rowId);
    if (current != null) _collectAccounts(entity, current, affected);
    await _recalculateBalances(affected);
    return true;
  }

  static int? _asIntOrNull(Object? value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static int? _asTimeMsOrNull(Object? value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) {
      return DateTime.tryParse(value)?.toUtc().millisecondsSinceEpoch;
    }
    return null;
  }
}

/// 跨纪元「仅带入离线新建账单」的结果。
class CarryOverResult {
  const CarryOverResult({required this.inserted, required this.rejected});

  /// 新建的行 ID。
  final List<String> inserted;

  /// 引用失效、需要用户重新选择目标账户 / 分类的原始行 ID → 缺失字段。
  final Map<String, List<String>> rejected;
}

/// inbox 一行的解析结果。
class _InboxRow {
  const _InboxRow({
    required this.id,
    required this.version,
    required this.localValues,
    required this.serverRow,
    required this.isDeleted,
    required this.createdBy,
    required this.createdByName,
    required this.updatedBy,
    required this.updatedByName,
    required this.lastDeviceId,
  });

  factory _InboxRow.fromEntry(SyncInboxEntry entry) {
    final payload = jsonDecode(entry.payloadJson) as Map<String, Object?>;
    final fields =
        (payload['fields'] as Map<String, Object?>?) ?? const <String, Object?>{};
    final entity = SyncEntity.fromWire(entry.entity);
    final version = payload['version'] as int;
    final createdBy = payload['created_by'] as String?;
    final createdByName = payload['created_by_display_name'] as String?;
    final updatedBy = payload['updated_by'] as String?;
    final updatedByName = payload['updated_by_display_name'] as String?;
    final lastDeviceId = payload['last_device_id'] as String?;
    final serverRow = <String, Object?>{
      ...fields,
      'id': entry.rowId,
      'version': version,
      'created_by': ?createdBy,
      'created_by_display_name': ?createdByName,
      'updated_by': ?updatedBy,
      'updated_by_display_name': ?updatedByName,
      'last_device_id': ?lastDeviceId,
    };
    return _InboxRow(
      id: entry.rowId,
      version: version,
      localValues: SyncRowCodec.toLocalValues(entity, fields),
      serverRow: serverRow,
      isDeleted: fields['is_deleted'] == true,
      createdBy: createdBy,
      createdByName: createdByName,
      updatedBy: updatedBy,
      updatedByName: updatedByName,
      lastDeviceId: lastDeviceId,
    );
  }

  final String id;
  final int version;
  final Map<String, Object?> localValues;
  final Map<String, Object?> serverRow;
  final bool isDeleted;
  final String? createdBy;
  final String? createdByName;
  final String? updatedBy;
  final String? updatedByName;
  final String? lastDeviceId;
}
