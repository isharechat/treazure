import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:treazure/core/logging/structured_log.dart';
import 'package:treazure/data/local/app_database.dart';
import 'package:treazure/data/local/daos/ledger_dao.dart';
import 'package:treazure/data/local/daos/sync_dao.dart';
import 'package:treazure/data/local/registry_database.dart';
import 'package:treazure/data/sync/sync_catalog.dart';
import 'package:treazure/data/sync/sync_engine.dart';
import 'package:treazure/data/sync/sync_outcome.dart';
import 'package:treazure/domain/ledger/ledger_rules.dart';
import 'package:treazure/domain/seed/seed_categories.dart';
import 'package:treazure/domain/sync/pause_reason.dart';
import 'package:treazure/domain/sync/sync_api.dart';
import 'package:treazure/domain/sync/sync_entity.dart';
import 'package:treazure/domain/sync/sync_models.dart';

const String _userId = 'u1';
const String _bookId = '0193a0aa-0000-7000-8000-000000000001';
const String _book2Id = '0193a0aa-0000-7000-8000-000000000002';
const String _deviceId = 'dev-1';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory tmp;
  late _MemoryDatabaseProvider dbProvider;
  late RegistryDatabase registry;
  late LocalStructuredLog log;
  late _FakeSyncApi api;
  late SyncEngine engine;
  var now = 1_700_000_000_000;

  setUp(() async {
    now = 1_700_000_000_000;
    tmp = await Directory.systemTemp.createTemp('treazure_engine_test');
    dbProvider = _MemoryDatabaseProvider();
    registry = RegistryDatabase(NativeDatabase.memory());
    log = LocalStructuredLog(
      Directory(p.join(tmp.path, 'logs')),
      clock: () => DateTime.fromMillisecondsSinceEpoch(now, isUtc: true),
    );
    api = _FakeSyncApi();
    engine = SyncEngine(
      api: api,
      databases: dbProvider,
      openRegistry: (_) async => registry,
      log: log,
      deviceId: _deviceId,
      clock: () => now,
      random: Random(0),
      previewFileProvider: (u, b) async =>
          File(p.join(tmp.path, '${u}__b_${b}_preview.sqlite')),
    );
  });

  tearDown(() async {
    engine.stop();
    await engine.drain();
    await dbProvider.disposeAll();
    await registry.close();
    if (await tmp.exists()) {
      await tmp.delete(recursive: true);
    }
  });

  Future<AppDatabase> seedBook({
    String bookId = _bookId,
    String name = '家庭账本',
    bool registered = true,
    int lastSyncSeq = 10,
    int epoch = 1,
    List<SeedCategorySpec> seeds = const [],
  }) async {
    final db = await dbProvider.open(_userId, bookId);
    final ledger = LedgerDao(db, clock: () => now);
    await ledger.bootstrapBook(
      bookId: bookId,
      userId: _userId,
      deviceId: _deviceId,
      name: name,
      seedCategories: seeds,
    );
    await (db.update(db.syncStates)..where((t) => t.bookId.equals(bookId)))
        .write(
          SyncStatesCompanion(
            syncEpoch: Value(epoch),
            lastSyncSeq: Value(lastSyncSeq),
            registeredAtMs: Value(registered ? now : null),
          ),
        );
    await SyncCatalogStore(registry, clock: () => now).refresh(_userId, [
      ...api.books,
      RemoteBook(
        bookId: bookId,
        name: name,
        currency: 'CNY',
        role: BookRole.owner,
        membershipStatus: MembershipStatus.active,
        memberCount: 1,
      ),
    ]);
    return db;
  }

  Future<String> createAccountAndTx(
    AppDatabase db, {
    String bookId = _bookId,
    int amount = 1200,
    bool synced = false,
  }) async {
    final ledger = LedgerDao(db, clock: () => now);
    final accId = await ledger.createAccount(
      name: '现金',
      accountType: 'CASH',
      initialBalance: 10000,
    );
    await ledger.createTransaction(
      accountId: accId,
      txType: TxType.expense,
      amount: amount,
      occurredAtMs: now,
    );
    if (synced) {
      await db.customUpdate("UPDATE books SET sync_status = 0, version = 1");
      await db.customUpdate("UPDATE accounts SET sync_status = 0, version = 1");
      await db.customUpdate(
        "UPDATE transactions SET sync_status = 0, version = 1",
      );
    }
    return accId;
  }

  group('生命周期、单飞与租约', () {
    test('同账本并发 syncBook 单飞合并为一轮', () async {
      final db = await seedBook(registered: false);
      await createAccountAndTx(db);
      api.pushDelay = const Duration(milliseconds: 30);

      final results = await Future.wait([
        engine.syncBook(_userId, _bookId),
        engine.syncBook(_userId, _bookId),
      ]);

      expect(results[0].session, results[1].session);
      expect(api.registerCalls, 1);
      expect(api.pushPayloads, hasLength(1));
    });

    test('跨 isolate 租约被占用时跳过本轮，onForeground 跳过只读副本', () async {
      final db = await seedBook();
      await SyncDao(db, clock: () => now).tryAcquireLease(owner: 'bg-isolate');

      final skipped = await engine.syncBook(_userId, _bookId);
      expect(skipped.skippedReason, 'LEASE_BUSY');
      expect(api.pushPayloads, isEmpty);

      // 释放租约并增加第二本只读账本
      await SyncDao(db, clock: () => now).releaseLease(owner: 'bg-isolate');
      await seedBook(bookId: _book2Id, name: '只读账本');
      await SyncCatalogStore(registry, clock: () => now).markReadOnly(
        bookId: _book2Id,
        membershipStatus: MembershipStatus.removed,
      );

      final fg = await engine.onForeground(_userId);
      expect(fg, hasLength(1));
      expect(fg.single.bookId, _bookId);
    });

    test('本地写入防抖 2s 合并为一次同步', () async {
      final db = await seedBook();
      await createAccountAndTx(db);

      engine.onLocalWrite(
        _userId,
        _bookId,
        debounce: const Duration(milliseconds: 30),
      );
      engine.onLocalWrite(
        _userId,
        _bookId,
        debounce: const Duration(milliseconds: 30),
      );
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await engine.drain();

      expect(api.pushPayloads, hasLength(1));
    });
  });

  group('Push、退避、413 拆半与 422 毒丸', () {
    test('超时保留 outbox 退避计划，到期后按原 batch_id 逐字节重发', () async {
      final db = await seedBook();
      await createAccountAndTx(db);

      api.nextPushError = const SyncApiException(
        code: SyncErrorCode.unavailable,
        message: 'lock timeout',
        statusCode: 503,
        retryAfterMs: 30000,
      );
      final first = await engine.syncBook(_userId, _bookId);
      expect(first.error, contains('UNAVAILABLE'));

      final outbox1 = await SyncDao(db).currentBatch();
      expect(outbox1, isNotNull);
      expect(outbox1!.nextAttemptAtMs, now + 30000);
      expect(api.pushPayloads, hasLength(1));

      // 退避未到期时不再发请求
      now += 10000;
      await engine.syncBook(_userId, _bookId);
      expect(api.pushPayloads, hasLength(1));

      // 到期后逐字节原样重发
      now += 25000;
      api.nextPushError = null;
      await engine.syncBook(_userId, _bookId);
      expect(api.pushPayloads, hasLength(2));
      expect(api.pushPayloads[1], api.pushPayloads[0]);
      expect(await SyncDao(db).currentBatch(), isNull);
    });

    test('413 批次减半重冻结，422 删毒丸重冻结，种子冲突收敛关服务端工单', () async {
      final db = await seedBook(
        seeds: const [
          SeedCategorySpec(
            seedKey: 'expense:food',
            name: '餐饮',
            txType: CategoryTxType.expense,
            icon: 'food',
          ),
        ],
      );
      await createAccountAndTx(db);

      // 第 1 次 413，第 2 次 422，之后正常通过（且对 category 返回种子冲突）
      var call = 0;
      api.pushHandler = (bookId, epoch, payload) async {
        call++;
        if (call == 1) {
          throw const SyncApiException(
            code: SyncErrorCode.payloadTooLarge,
            message: 'too large',
            statusCode: 413,
          );
        }
        if (call == 2) {
          throw const SyncApiException(
            code: SyncErrorCode.batchIdReused,
            message: 'reused',
            statusCode: 422,
          );
        }
        final decoded = jsonDecode(payload) as Map<String, Object?>;
        final changes = (decoded['changes'] as List).cast<Map<String, Object?>>();
        return PushResponse(
          epoch: epoch,
          currentSeq: 20,
          results: [
            for (final c in changes)
              if (c['table'] == 'categories')
                PushRowResult(
                  entity: SyncEntity.categories,
                  id: c['id'] as String,
                  status: PushRowStatus.conflict,
                  reason: PushRowReason.versionMismatch,
                  conflictId: 'seed-c1',
                  baseVersion: 0,
                  serverVersion: 1,
                  serverRow: {...(c['fields'] as Map<String, Object?>), 'version': 1},
                )
              else
                PushRowResult(
                  entity: SyncEntity.fromWire(c['table'] as String),
                  id: c['id'] as String,
                  status: PushRowStatus.accepted,
                  version: 1,
                  syncSeq: 20,
                ),
          ],
        );
      };

      final res = await engine.syncBook(_userId, _bookId);
      expect(res.error, isNull);
      expect(api.resolvedRequests, hasLength(1));
      expect(api.resolvedRequests.single.conflictId, 'seed-c1');
      expect(api.resolvedRequests.single.resolution, ConflictResolution.keepServer);
      final exportedLogs = await log.export();
      expect(exportedLogs, contains('BATCH_ID_REUSED'));
    });
  });

  group('Pull / Snapshot 与自动 Soft Reset', () {
    test('last_sync_seq = 0 跳过 pull 直接走 snapshot（即使 watermark = 0 也不死循环）', () async {
      await seedBook(lastSyncSeq: 0);
      api.nextSnapshot = const SnapshotPage(
        epoch: 1,
        snapshotWatermark: 0,
        rows: [],
        hasMore: false,
      );

      final res = await engine.syncBook(_userId, _bookId);
      expect(res.error, isNull);
      expect(api.snapshotCalls, 1);
      expect(api.pullCalls, 1, reason: '快照完成后从 watermark 追一轮增量 pull');
    });

    test('CURSOR_AHEAD 触发 Soft Reset 并写告警日志，保留本地未同步 base_version', () async {
      final db = await seedBook(lastSyncSeq: 999);
      final accId = await createAccountAndTx(db, synced: true);
      final ledger = LedgerDao(db, clock: () => now);
      final localTx = await ledger.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 321,
        occurredAtMs: now,
      );
      await (db.update(db.transactions)..where((t) => t.id.equals(localTx)))
          .write(const TransactionsCompanion(version: Value(3)));
      // 仅对 pull 测试：把账户/账本标为已同步，localTx 处于 CONFLICT (sync_status=2, version=3)，
      // 从而跳过 push 阶段直接进入 pull 触发 CURSOR_AHEAD，验证 Soft Reset 保留非 SYNCED 行及其 base_version。
      await db.customUpdate("UPDATE books SET sync_status = 0, version = 1");
      await db.customUpdate("UPDATE accounts SET sync_status = 0, version = 1");
      await db.customUpdate(
        "UPDATE transactions SET sync_status = 2 WHERE id = ?",
        variables: [Variable.withString(localTx)],
      );
      var pullCalls = 0;
      api.pullHandler = (_, epoch, cursor) async {
        pullCalls++;
        if (pullCalls == 1) {
          return const PullPage(
            epoch: 1,
            changes: [],
            nextCursor: 50,
            highWatermark: 50,
            hasMore: false,
            forceFullResync: true,
            resyncReason: 'CURSOR_AHEAD',
          );
        }
        return PullPage(
          epoch: epoch,
          changes: const [],
          nextCursor: cursor,
          highWatermark: cursor,
          hasMore: false,
        );
      };
      api.nextSnapshot = SnapshotPage(
        epoch: 1,
        snapshotWatermark: 50,
        hasMore: false,
        rows: [
          RemoteRow(
            entity: SyncEntity.books,
            id: _bookId,
            version: 1,
            fields: {
              'name': '家庭账本',
              'currency': 'CNY',
              'is_deleted': false,
              'created_at': '2023-11-14T22:13:20.000Z',
              'updated_at': '2023-11-14T22:13:20.000Z',
            },
          ),
          RemoteRow(
            entity: SyncEntity.accounts,
            id: accId,
            version: 1,
            fields: {
              'book_id': _bookId,
              'name': '现金',
              'account_type': 'CASH',
              'currency': 'CNY',
              'initial_balance': 10000,
              'is_deleted': false,
              'created_at': '2023-11-14T22:13:20.000Z',
              'updated_at': '2023-11-14T22:13:20.000Z',
            },
          ),
        ],
      );

      await engine.syncBook(_userId, _bookId);
      final state = await SyncDao(db).requireState();
      expect(state.lastSyncSeq, 50);
      final tx = await (db.select(
        db.transactions,
      )..where((t) => t.id.equals(localTx))).getSingle();
      expect(tx.version, 3);
      expect(await log.export(), contains('CURSOR_AHEAD'));
    });

    test('连续 2 次 Apply 失败自动触发 Soft Reset', () async {
      final db = await seedBook(lastSyncSeq: 10);
      await createAccountAndTx(db, synced: true);
      // 注入坏的外键引用导致 Apply 事务失败（第 3 次 pull 为 Soft Reset 后追平，返回空）
      var pullCount = 0;
      api.pullHandler = (_, epoch, cursor) async {
        pullCount++;
        if (pullCount <= 2) {
          return const PullPage(
            epoch: 1,
            nextCursor: 15,
            highWatermark: 15,
            hasMore: false,
            changes: [
              RemoteRow(
                entity: SyncEntity.transactions,
                id: 'bad-tx',
                version: 1,
                fields: {
                  'book_id': _bookId,
                  'account_id': 'non-existent-account',
                  'tx_type': 1,
                  'amount': 100,
                  'occurred_at': '2023-11-14T22:13:20.000Z',
                  'is_deleted': false,
                  'created_at': '2023-11-14T22:13:20.000Z',
                  'updated_at': '2023-11-14T22:13:20.000Z',
                },
              ),
            ],
          );
        }
        return PullPage(
          epoch: epoch,
          changes: const [],
          nextCursor: cursor,
          highWatermark: cursor,
          hasMore: false,
        );
      };

      // 第 1 次失败：applyFailureCount -> 1，游标不动
      await engine.syncBook(_userId, _bookId);
      var state = await SyncDao(db).requireState();
      expect(state.applyFailureCount, 1);
      expect(state.lastSyncSeq, 10);

      // 第 2 次失败：触发 Soft Reset，准备干净快照后恢复
      api.nextSnapshot = SnapshotPage(
        epoch: 1,
        snapshotWatermark: 20,
        hasMore: false,
        rows: [
          RemoteRow(
            entity: SyncEntity.books,
            id: _bookId,
            version: 1,
            fields: {
              'name': '家庭账本',
              'currency': 'CNY',
              'is_deleted': false,
              'created_at': '2023-11-14T22:13:20.000Z',
              'updated_at': '2023-11-14T22:13:20.000Z',
            },
          ),
        ],
      );
      await engine.syncBook(_userId, _bookId);
      state = await SyncDao(db).requireState();
      expect(state.applyFailureCount, 0);
      expect(state.lastSyncSeq, 20);
      expect(api.snapshotCalls, 1);
    });
  });

  group('熔断状态机与 403 终态通道', () {
    test('403 MEMBER_REMOVED 转只读副本、不开冲突工单、不重试', () async {
      final db = await seedBook();
      await createAccountAndTx(db);

      api.nextPushError = const SyncApiException(
        code: SyncErrorCode.memberRemoved,
        message: 'removed',
        statusCode: 403,
        details: {'removed_by': '管理员', 'removed_at': '2026-12-12T10:00:00Z'},
      );

      final res = await engine.syncBook(_userId, _bookId);
      expect(res.pausedReason, PauseReason.memberRemoved);
      expect(await db.select(db.syncConflicts).get(), isEmpty);

      final state = await SyncDao(db).requireState();
      expect(state.membershipStatus, MembershipStatus.removed);
      final reg = await (registry.select(
        registry.bookRegistry,
      )..where((t) => t.bookId.equals(_bookId))).getSingle();
      expect(reg.readOnly, isTrue);
      expect(reg.removedByName, '管理员');

      // 后续不再触发网络请求
      final pushesBefore = api.pushPayloads.length;
      final next = await engine.syncBook(_userId, _bookId);
      expect(next.skippedReason, 'MEMBERSHIP_REMOVED');
      expect(api.pushPayloads, hasLength(pushesBefore));
    });

    test('403 FORBIDDEN_ROLE 仅暂停并刷新目录，不转只读副本', () async {
      final db = await seedBook();
      await createAccountAndTx(db);

      api.nextPushError = const SyncApiException(
        code: SyncErrorCode.forbiddenRole,
        message: 'forbidden',
        statusCode: 403,
      );

      final res = await engine.syncBook(_userId, _bookId);
      expect(res.pausedReason, PauseReason.forbiddenRole);

      final reg = await (registry.select(
        registry.bookRegistry,
      )..where((t) => t.bookId.equals(_bookId))).getSingle();
      expect(reg.readOnly, isFalse);
    });

    test('RESETTING_SOFT 中途被杀后重启自动恢复完成', () async {
      final db = await seedBook();
      await SyncDao(db).pause(PauseReason.resettingSoft);
      api.nextSnapshot = SnapshotPage(
        epoch: 1,
        snapshotWatermark: 88,
        hasMore: false,
        rows: [
          RemoteRow(
            entity: SyncEntity.books,
            id: _bookId,
            version: 1,
            fields: {
              'name': '家庭账本',
              'currency': 'CNY',
              'is_deleted': false,
              'created_at': '2023-11-14T22:13:20.000Z',
              'updated_at': '2023-11-14T22:13:20.000Z',
            },
          ),
        ],
      );

      final res = await engine.syncBook(_userId, _bookId);
      expect(res.pausedReason, isNull);
      expect((await SyncDao(db).requireState()).lastSyncSeq, 88);
    });

    test('426 CLIENT_TOO_OLD 熔断，AUTH_REQUIRED 账号级停止全部调度直到重新登录', () async {
      final db1 = await seedBook();
      await createAccountAndTx(db1);
      await seedBook(bookId: _book2Id, name: '第二本');

      api.nextPushError = const SyncApiException(
        code: SyncErrorCode.clientTooOld,
        message: 'upgrade',
        statusCode: 426,
      );
      final r426 = await engine.syncBook(_userId, _bookId);
      expect(r426.pausedReason, PauseReason.clientTooOld);

      // 恢复第一本，测 AUTH_REQUIRED 账号级熔断
      await SyncDao(db1).resume();
      api.nextPushError = const SyncApiException(
        code: SyncErrorCode.authRequired,
        message: 'expired',
        statusCode: 401,
      );
      await engine.syncBook(_userId, _bookId);
      expect(engine.authRequired, isTrue);

      final skippedAll = await engine.onNetworkRecovered(_userId);
      expect(skippedAll, isEmpty);

      await engine.clearAuthRequired(userId: _userId);
      api.nextPushError = null;
      final bgRes = await engine.runBackgroundSync(_userId);
      expect(bgRes, hasLength(2));
      expect(bgRes.every((r) => r.error == null), isTrue);
    });

    test('Hard Reset 下载中途遇 409 EPOCH_MISMATCH 自动刷新纪元重试（最多 2 次）', () async {
      final db = await seedBook(epoch: 1);
      var fetchCalls = 0;
      api.fetchStateHandler = (_) async {
        fetchCalls++;
        return ServerSyncState(
          bookId: _bookId,
          epoch: 1 + fetchCalls,
          currentSeq: 400,
          minValidSeq: 400,
          role: BookRole.owner,
          memberCount: 1,
        );
      };
      var snapAttempt = 0;
      api.snapshotHandler = (_, epoch, _) async {
        snapAttempt++;
        if (snapAttempt == 1) {
          throw const SyncApiException(
            code: SyncErrorCode.epochMismatch,
            message: 'epoch bumped again',
            statusCode: 409,
          );
        }
        return SnapshotPage(
          epoch: epoch,
          snapshotWatermark: 400,
          hasMore: false,
          rows: [
            RemoteRow(
              entity: SyncEntity.books,
              id: _bookId,
              version: 1,
              fields: {
                'name': '最新纪元',
                'currency': 'CNY',
                'is_deleted': false,
                'created_at': '2023-11-14T22:13:20.000Z',
                'updated_at': '2023-11-14T22:13:20.000Z',
              },
            ),
          ],
        );
      };

      await engine.hardReset(_userId, _bookId);
      final state = await SyncDao(db).requireState();
      expect(state.syncEpoch, 3);
      expect(state.lastSyncSeq, 400);
      expect(snapAttempt, 2);
    });
  });

  group('409 EPOCH_MISMATCH 与三选一对齐（06 §6）', () {
    test('409 硬熔断后支持导出对齐与仅带入 version=0 新建账单', () async {
      final db = await seedBook(epoch: 1);
      final accId = await createAccountAndTx(db, synced: true);
      final ledger = LedgerDao(db, clock: () => now);

      // 1 笔离线新建 (version=0) + 1 笔离线改既有账单 (version=2)
      final newTx = await ledger.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 900,
        occurredAtMs: now,
      );
      final editedTx = await ledger.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 500,
        occurredAtMs: now,
      );
      await (db.update(db.transactions)..where((t) => t.id.equals(editedTx)))
          .write(const TransactionsCompanion(version: Value(2)));

      api.nextPushError = const SyncApiException(
        code: SyncErrorCode.epochMismatch,
        message: 'epoch changed',
        statusCode: 409,
      );
      final paused = await engine.syncBook(_userId, _bookId);
      expect(paused.pausedReason, PauseReason.epochMismatch);

      // 方案 1：仅导出救援文件检查内容
      final rescue = await engine.exportRescue(_userId, _bookId);
      expect(rescue.unsyncedRows, 2);
      expect(rescue.hasOutboxBatch, isTrue);

      // 方案 3：仅将离线新建账单带入新纪元，严禁带入 version > 0
      api.nextPushError = null;
      api.serverState = const ServerSyncState(
        bookId: _bookId,
        epoch: 2,
        currentSeq: 300,
        minValidSeq: 300,
        role: BookRole.owner,
        memberCount: 2,
      );
      api.nextSnapshot = SnapshotPage(
        epoch: 2,
        snapshotWatermark: 300,
        hasMore: false,
        rows: [
          RemoteRow(
            entity: SyncEntity.books,
            id: _bookId,
            version: 1,
            fields: {
              'name': '家庭账本',
              'currency': 'CNY',
              'is_deleted': false,
              'created_at': '2023-11-14T22:13:20.000Z',
              'updated_at': '2023-11-14T22:13:20.000Z',
            },
          ),
          RemoteRow(
            entity: SyncEntity.accounts,
            id: accId,
            version: 1,
            fields: {
              'book_id': _bookId,
              'name': '现金',
              'account_type': 'CASH',
              'currency': 'CNY',
              'initial_balance': 10000,
              'is_deleted': false,
              'created_at': '2023-11-14T22:13:20.000Z',
              'updated_at': '2023-11-14T22:13:20.000Z',
            },
          ),
        ],
      );

      final aligned = await engine.alignAfterEpochMismatch(
        _userId,
        _bookId,
        choice: EpochAlignmentChoice.keepNewOnly,
        carryOverIds: [newTx, editedTx],
      );

      expect(aligned.targetEpoch, 2);
      expect(aligned.carriedOverIds, hasLength(1));
      expect(aligned.carriedOverIds.single, isNot(newTx));

      final allTx = await db.select(db.transactions).get();
      expect(allTx, hasLength(1));
      expect(allTx.single.version, 0);
      expect(allTx.single.amount, 900);
      expect((await SyncDao(db).requireState()).syncEpoch, 2);
    });
  });

  group('冲突消解与还原预览流程', () {
    test('resolveConflict 遇 409 CONFLICT_SET_CHANGED 不自动重试，keepBoth 重建新单', () async {
      final db = await seedBook();
      final accId = await createAccountAndTx(db, synced: true);
      final ledger = LedgerDao(db, clock: () => now);
      final txId = await ledger.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 500,
        occurredAtMs: now,
      );
      await (db.update(db.transactions)..where((t) => t.id.equals(txId))).write(
        const TransactionsCompanion(version: Value(1), syncStatus: Value(2)),
      );
      await db.into(db.syncConflicts).insert(
        SyncConflictsCompanion.insert(
          id: 'local-t1',
          serverConflictId: const Value('srv-t1'),
          entity: 'transactions',
          rowId: txId,
          kind: ConflictKind.versionMismatch,
          state: ConflictState.open,
          baseVersion: 1,
          serverVersion: const Value(2),
          localRowJson: '{}',
          serverRowJson: Value(
            jsonEncode({
              'version': 2,
              'book_id': _bookId,
              'account_id': accId,
              'tx_type': 1,
              'amount': 800,
              'occurred_at': '2023-11-14T22:13:20.000Z',
              'is_deleted': false,
              'created_at': '2023-11-14T22:13:20.000Z',
              'updated_at': '2023-11-14T22:13:20.000Z',
            }),
          ),
          openedAtMs: now,
          serverUpdatedAtMs: now,
        ),
      );
      api.openConflicts = [
        ServerConflict(
          conflictId: 'srv-t1',
          entity: SyncEntity.transactions,
          rowId: txId,
          baseVersion: 1,
          serverVersion: 2,
          status: ConflictState.open,
          createdAtMs: now,
          updatedAtMs: now,
          serverRow: {
            'version': 2,
            'book_id': _bookId,
            'account_id': accId,
            'tx_type': 1,
            'amount': 800,
            'occurred_at': '2023-11-14T22:13:20.000Z',
            'is_deleted': false,
            'created_at': '2023-11-14T22:13:20.000Z',
            'updated_at': '2023-11-14T22:13:20.000Z',
          },
        ),
      ];

      api.nextResolveError = const SyncApiException(
        code: SyncErrorCode.conflictSetChanged,
        message: 'changed',
        statusCode: 409,
      );
      final retryOutcome = await engine.resolveConflict(
        userId: _userId,
        bookId: _bookId,
        localTicketId: 'local-t1',
        resolution: ConflictResolution.keepIncoming,
      );
      expect(retryOutcome.resolved, isFalse);
      expect(retryOutcome.requiresReconfirmation, isTrue);
      expect(api.resolvedRequests, hasLength(1), reason: '不得自动重试');

      api.nextResolveError = null;
      final keepBoth = await engine.resolveConflict(
        userId: _userId,
        bookId: _bookId,
        localTicketId: 'local-t1',
        resolution: ConflictResolution.keepIncoming,
        keepBoth: true,
      );
      expect(keepBoth.resolved, isTrue);
      expect(keepBoth.recreatedRowId, isNotNull);

      final orig = await (db.select(
        db.transactions,
      )..where((t) => t.id.equals(txId))).getSingle();
      expect(orig.syncStatus, SyncStatus.synced);
      expect(orig.amount, 500, reason: 'KEEP_INCOMING 不得被旧 serverRowJson 覆盖');
      final dup = await (db.select(
        db.transactions,
      )..where((t) => t.id.equals(keepBoth.recreatedRowId!))).getSingle();
      expect(dup.version, 0);
      expect(dup.amount, 800);
    });

    test('跨纪元铁律：EPOCH_MISMATCH 硬熔断下拒绝 Soft Reset', () async {
      final db = await seedBook(epoch: 1, lastSyncSeq: 10);
      await SyncDao(db).pause(PauseReason.epochMismatch);

      await engine.softReset(_userId, _bookId);

      final state = await SyncDao(db).requireState();
      expect(state.syncPaused, isTrue);
      expect(state.pauseReason, PauseReason.epochMismatch);
      expect(api.snapshotCalls, 0);
    });

    test('还原预览：取消删除预览库并无损恢复，确认还原切换新纪元', () async {
      final db = await seedBook(epoch: 1, lastSyncSeq: 10);
      await createAccountAndTx(db);

      final snapshotBytes = utf8.encode(
        jsonEncode({
          'format_version': 1,
          'book_id': _bookId,
          'epoch': 1,
          'snapshot_seq': 5,
          'tables': {
            'books': [
              {
                'id': _bookId,
                'version': 1,
                'name': '还原前快照',
                'currency': 'CNY',
                'is_deleted': false,
                'created_at': '2023-11-14T22:13:20.000Z',
                'updated_at': '2023-11-14T22:13:20.000Z',
              },
            ],
            'accounts': [],
            'categories': [],
            'transactions': [],
          },
        }),
      );
      api.downloadHandler = (_, _) async => SnapshotDownload(
        bytes: Stream.value(snapshotBytes),
        checksumSha256: '',
        formatVersion: 1,
      );

      final preview = await engine.startRestorePreview(
        userId: _userId,
        bookId: _bookId,
        snapshotId: 'snap-1',
      );
      expect(File(preview.previewFilePath).existsSync(), isTrue);
      expect((await SyncDao(db).requireState()).pauseReason, PauseReason.restorePreview);

      // 取消还原：删预览库、解除熔断、保留本地未同步记录
      await engine.cancelRestorePreview(userId: _userId, bookId: _bookId);
      expect(File(preview.previewFilePath).existsSync(), isFalse);
      expect((await SyncDao(db).requireState()).syncPaused, isFalse);

      // 确认还原（含 504 超时幂等恢复）
      await engine.startRestorePreview(
        userId: _userId,
        bookId: _bookId,
        snapshotId: 'snap-1',
      );
      api.nextRestoreError = const SyncApiException(
        code: SyncErrorCode.unavailable,
        message: 'timeout',
        statusCode: 504,
      );
      api.serverState = const ServerSyncState(
        bookId: _bookId,
        epoch: 2,
        currentSeq: 200,
        minValidSeq: 200,
        role: BookRole.owner,
        memberCount: 1,
        lastRestore: LastRestoreInfo(restoreRequestId: 'req-fixed', toEpoch: 2),
      );
      api.nextSnapshot = SnapshotPage(
        epoch: 2,
        snapshotWatermark: 200,
        hasMore: false,
        rows: [
          RemoteRow(
            entity: SyncEntity.books,
            id: _bookId,
            version: 1,
            fields: {
              'name': '还原后',
              'currency': 'CNY',
              'is_deleted': false,
              'created_at': '2023-11-14T22:13:20.000Z',
              'updated_at': '2023-11-14T22:13:20.000Z',
            },
          ),
        ],
      );

      final confirmed = await engine.confirmRestore(
        userId: _userId,
        bookId: _bookId,
        snapshotId: 'snap-1',
        restoreRequestId: 'req-fixed',
      );
      expect(confirmed.newEpoch, 2);
      expect(File(preview.previewFilePath).existsSync(), isFalse);
      expect((await SyncDao(db).requireState()).syncEpoch, 2);
      expect((await db.select(db.books).getSingle()).name, '还原后');
    });
  });
}

class _MemoryDatabaseProvider implements SyncDatabaseProvider {
  final Map<String, AppDatabase> _dbs = {};

  @override
  Future<AppDatabase> open(String userId, String bookId) async {
    return _dbs.putIfAbsent(
      '$userId/$bookId',
      () => AppDatabase(NativeDatabase.memory()),
    );
  }

  @override
  Future<void> release(String userId, String bookId) async {
    // 内存库关闭会丢失数据，测试期间保持打开并在 tearDown 统一关闭。
  }

  Future<void> disposeAll() async {
    for (final db in _dbs.values) {
      await db.close();
    }
    _dbs.clear();
  }
}

class _FakeSyncApi implements SyncApi {
  int registerCalls = 0;
  int pullCalls = 0;
  int snapshotCalls = 0;
  Duration pushDelay = Duration.zero;
  final List<String> pushPayloads = [];
  final List<ResolveConflictRequest> resolvedRequests = [];
  final List<RemoteBook> books = [];

  SyncApiException? nextPushError;
  SyncApiException? nextResolveError;
  SyncApiException? nextRestoreError;
  Future<PushResponse> Function(String bookId, int epoch, String payload)?
  pushHandler;
  Future<PullPage> Function(String bookId, int epoch, int cursor)? pullHandler;
  Future<ServerSyncState> Function(String bookId)? fetchStateHandler;
  Future<SnapshotPage> Function(String bookId, int epoch, String? cursor)?
  snapshotHandler;
  Future<SnapshotDownload> Function(String bookId, String snapshotId)?
  downloadHandler;

  PullPage? nextPull;
  SnapshotPage? nextSnapshot;
  List<ServerConflict> openConflicts = [];
  ServerSyncState serverState = const ServerSyncState(
    bookId: _bookId,
    epoch: 1,
    currentSeq: 10,
    minValidSeq: 1,
    role: BookRole.owner,
    memberCount: 1,
  );
  SnapshotDownload? nextDownload;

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
    registerCalls++;
    return BookRegistrationResult(
      bookId: bookId,
      epoch: serverState.epoch,
      currentSeq: serverState.currentSeq,
      role: BookRole.owner,
    );
  }

  @override
  Future<PushResponse> push({
    required String bookId,
    required int epoch,
    required String frozenPayloadJson,
  }) async {
    pushPayloads.add(frozenPayloadJson);
    if (pushDelay > Duration.zero) {
      await Future<void>.delayed(pushDelay);
    }
    if (nextPushError != null) {
      throw nextPushError!;
    }
    if (pushHandler != null) {
      return pushHandler!(bookId, epoch, frozenPayloadJson);
    }
    final decoded = jsonDecode(frozenPayloadJson) as Map<String, Object?>;
    final changes = (decoded['changes'] as List).cast<Map<String, Object?>>();
    return PushResponse(
      epoch: epoch,
      currentSeq: 10 + changes.length,
      results: [
        for (var i = 0; i < changes.length; i++)
          PushRowResult(
            entity: SyncEntity.fromWire(changes[i]['table'] as String),
            id: changes[i]['id'] as String,
            status: PushRowStatus.accepted,
            version: (changes[i]['base_version'] as int) + 1,
            syncSeq: 11 + i,
          ),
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
    pullCalls++;
    if (pullHandler != null) {
      return pullHandler!(bookId, epoch, cursor);
    }
    return nextPull ??
        PullPage(
          epoch: epoch,
          changes: const [],
          nextCursor: cursor,
          highWatermark: cursor,
          hasMore: false,
        );
  }

  @override
  Future<SnapshotPage> snapshot({
    required String bookId,
    required int epoch,
    String? cursor,
    int limit = 1000,
  }) async {
    snapshotCalls++;
    if (snapshotHandler != null) {
      return snapshotHandler!(bookId, epoch, cursor);
    }
    return nextSnapshot ??
        SnapshotPage(
          epoch: epoch,
          snapshotWatermark: 0,
          rows: const [],
          hasMore: false,
        );
  }

  @override
  Future<List<ServerConflict>> listConflicts({
    required String bookId,
    required int epoch,
    String? status,
    int? changedSinceMs,
  }) async => status == 'OPEN' ? openConflicts : const [];

  @override
  Future<BookEventPage> listEvents({
    required String bookId,
    required int afterId,
    int limit = 100,
  }) async => BookEventPage(events: const [], nextId: afterId, hasMore: false);

  @override
  Future<List<RemoteBook>> listBooks() async => books;

  @override
  Future<ResolveConflictResult> resolveConflict({
    required String bookId,
    required int epoch,
    required ResolveConflictRequest request,
  }) async {
    resolvedRequests.add(request);
    if (nextResolveError != null) {
      throw nextResolveError!;
    }
    return ResolveConflictResult(
      conflictId: request.conflictId,
      status: ConflictState.resolved,
      resolution: request.resolution,
    );
  }

  @override
  Future<ServerSyncState> fetchState(String bookId) async =>
      fetchStateHandler != null ? fetchStateHandler!(bookId) : serverState;

  @override
  Future<RestoreImpact> restoreImpact({
    required String bookId,
    required int epoch,
    required String snapshotId,
  }) async => RestoreImpact(
    snapshotId: snapshotId,
    snapshotSeq: 0,
    currentSeq: 0,
    willDisappearCount: 0,
    willRevertCount: 0,
    willResurrectCount: 0,
  );

  @override
  Future<RestoreResult> restore({
    required String bookId,
    required String restoreRequestId,
    required String snapshotId,
    required int expectedEpoch,
  }) async {
    if (nextRestoreError != null) {
      throw nextRestoreError!;
    }
    return RestoreResult(
      newEpoch: expectedEpoch + 1,
      restoredSeq: 200,
      guardSnapshotId: 'guard-1',
      discardedRows: 0,
    );
  }

  @override
  Future<List<RemoteSnapshot>> listSnapshots({
    required String bookId,
    required int epoch,
  }) async => const [];

  @override
  Future<SnapshotDownload> downloadSnapshot({
    required String bookId,
    required int epoch,
    required String snapshotId,
  }) async {
    if (downloadHandler != null) {
      return downloadHandler!(bookId, snapshotId);
    }
    return nextDownload ??
        SnapshotDownload(
          bytes: const Stream.empty(),
          checksumSha256: '',
          formatVersion: 1,
        );
  }
}
