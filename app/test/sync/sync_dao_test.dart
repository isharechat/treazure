import 'dart:convert';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treazure/data/local/app_database.dart';
import 'package:treazure/data/local/daos/ledger_dao.dart';
import 'package:treazure/data/local/daos/sync_dao.dart';
import 'package:treazure/domain/ledger/ledger_rules.dart';
import 'package:treazure/domain/seed/seed_categories.dart';
import 'package:treazure/domain/sync/sync_entity.dart';
import 'package:treazure/domain/sync/sync_models.dart';

const String _bookId = '0193a0aa-0000-7000-8000-000000000001';
const String _userId = '0193a0aa-0000-7000-8000-0000000000aa';
const String _deviceId = 'device-1';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late LedgerDao ledgerDao;
  late SyncDao syncDao;
  var now = 1_700_000_000_000;

  setUp(() async {
    now = 1_700_000_000_000;
    db = AppDatabase(NativeDatabase.memory());
    ledgerDao = LedgerDao(db, clock: () => now);
    syncDao = SyncDao(db, clock: () => now);
    await ledgerDao.bootstrapBook(
      bookId: _bookId,
      userId: _userId,
      deviceId: _deviceId,
      name: '家庭账本',
      seedCategories: const [
        SeedCategorySpec(
          seedKey: 'expense:food',
          name: '餐饮',
          txType: CategoryTxType.expense,
          icon: 'food',
        ),
        SeedCategorySpec(
          seedKey: 'expense:food:lunch',
          name: '午餐',
          txType: CategoryTxType.expense,
          icon: 'lunch',
          parentSeedKey: 'expense:food',
        ),
      ],
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<String> createAccount({String name = '现金', int initial = 10000}) {
    return ledgerDao.createAccount(
      name: name,
      accountType: 'CASH',
      initialBalance: initial,
    );
  }

  Future<String> markAllSynced({int bookVersion = 1}) async {
    final accId = await createAccount();
    final batch = await syncDao.freezeBatch();
    final decoded = jsonDecode(batch!.payloadJson) as Map<String, Object?>;
    final changes = (decoded['changes'] as List).cast<Map<String, Object?>>();
    await syncDao.applyPushResponse(
      batchId: batch.batchId,
      revMap: SyncDao.decodeRevMap(batch.revMapJson),
      response: PushResponse(
        epoch: 1,
        currentSeq: changes.length,
        results: [
          for (var i = 0; i < changes.length; i++)
            PushRowResult(
              entity: SyncEntity.fromWire(changes[i]['table'] as String),
              id: changes[i]['id'] as String,
              status: PushRowStatus.accepted,
              version: changes[i]['table'] == 'books' ? bookVersion : 1,
              syncSeq: i + 1,
            ),
        ],
      ),
    );
    return accId;
  }

  group('租约互斥', () {
    test('同一租约仅一端获取，到期后可接管，释放后置空', () async {
      expect(await syncDao.tryAcquireLease(owner: 'fg', ttlMs: 60000), isTrue);
      expect(await syncDao.tryAcquireLease(owner: 'bg', ttlMs: 60000), isFalse);
      // 同一持有者幂等续租
      expect(await syncDao.tryAcquireLease(owner: 'fg', ttlMs: 60000), isTrue);

      now += 61000;
      expect(await syncDao.tryAcquireLease(owner: 'bg', ttlMs: 60000), isTrue);

      await syncDao.releaseLease(owner: 'bg');
      final state = await syncDao.requireState();
      expect(state.leaseOwner, isNull);
      expect(state.leaseExpiresAtMs, isNull);
    });
  });

  group('Outbox 冻结与重发', () {
    test('按拓扑序冻结且已有在途批次时原样重发（逐字节相同）', () async {
      final accId = await createAccount();
      final cats = await db.select(db.categories).get();
      final childCat = cats.firstWhere((c) => c.parentId != null);
      await ledgerDao.createTransaction(
        accountId: accId,
        categoryId: childCat.id,
        txType: TxType.expense,
        amount: 500,
        occurredAtMs: now,
      );

      final first = await syncDao.freezeBatch();
      expect(first, isNotNull);

      final decoded = jsonDecode(first!.payloadJson) as Map<String, Object?>;
      final changes = (decoded['changes'] as List).cast<Map<String, Object?>>();
      final tables = [for (final c in changes) c['table']];
      expect(tables, [
        'books',
        'accounts',
        'categories',
        'categories',
        'transactions',
      ]);
      // 父分类必须先于子分类
      final parentIdx = changes.indexWhere(
        (c) =>
            c['table'] == 'categories' &&
            (c['fields'] as Map)['parent_id'] == null,
      );
      final childIdx = changes.indexWhere(
        (c) =>
            c['table'] == 'categories' &&
            (c['fields'] as Map)['parent_id'] != null,
      );
      expect(parentIdx, lessThan(childIdx));

      // 冻结期间发生新本地修改，再调用 freezeBatch 仍返回原批次
      await ledgerDao.updateAccount(accId, name: '新现金');
      final second = await syncDao.freezeBatch();
      expect(second!.batchId, first.batchId);
      expect(second.payloadJson, first.payloadJson);
    });

    test('冲突冻结行（sync_status=2）不进批次，UTF-8 字节上限生效', () async {
      final accId = await markAllSynced();
      final txId = await ledgerDao.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 300,
        occurredAtMs: now,
        note: '中文测试字符串用于检查UTF8字节长度' * 4,
      );
      await (db.update(db.transactions)..where((t) => t.id.equals(txId))).write(
        const TransactionsCompanion(syncStatus: Value(SyncStatus.conflict)),
      );
      final tx2 = await ledgerDao.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 400,
        occurredAtMs: now,
      );

      final batch = await syncDao.freezeBatch();
      final revMap = SyncDao.decodeRevMap(batch!.revMapJson);
      expect(revMap.containsKey('transactions:$txId'), isFalse);
      expect(revMap.containsKey('transactions:$tx2'), isTrue);

      // maxBytes 触发分批：创建一条含多字节中文的大账单 + 一条普通账单
      await syncDao.deleteBatch(batch.batchId);
      await ledgerDao.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 600,
        occurredAtMs: now,
        note: '中' * 200,
      );
      final smallBatch = await syncDao.freezeBatch(maxBytes: 400);
      final smallChanges =
          (jsonDecode(smallBatch!.payloadJson) as Map)['changes'] as List;
      expect(smallChanges, hasLength(1));
    });
  });

  group('Push 结果条件回写', () {
    test('ACCEPTED 时 version 无条件推进，local_rev 不匹配时保持 PENDING', () async {
      final accId = await markAllSynced();
      final txId = await ledgerDao.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 1000,
        occurredAtMs: now,
      );

      final batch = await syncDao.freezeBatch();
      final revMap = SyncDao.decodeRevMap(batch!.revMapJson);
      expect(revMap['transactions:$txId'], 1);

      // 推送中途本地二次编辑 → local_rev 变为 2
      await ledgerDao.updateTransaction(txId, amount: 2000);

      await syncDao.applyPushResponse(
        batchId: batch.batchId,
        revMap: revMap,
        response: PushResponse(
          epoch: 1,
          currentSeq: 10,
          results: [
            PushRowResult(
              entity: SyncEntity.transactions,
              id: txId,
              status: PushRowStatus.accepted,
              version: 1,
              syncSeq: 10,
            ),
          ],
        ),
      );

      final row = await (db.select(
        db.transactions,
      )..where((t) => t.id.equals(txId))).getSingle();
      expect(row.version, 1, reason: 'version 必须无条件推进');
      expect(row.syncStatus, SyncStatus.pending, reason: '期间有二次编辑，不能置 0');
      expect(row.localRev, 2);
      expect(row.amount, 2000);
      expect(await syncDao.currentBatch(), isNull);
    });

    test('CONFLICT / VERSION_MISMATCH 不静默覆盖，开 OPEN 工单并冻结行', () async {
      final accId = await markAllSynced();
      final txId = await ledgerDao.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 1000,
        occurredAtMs: now,
        note: '我的版本',
      );
      await (db.update(db.transactions)..where((t) => t.id.equals(txId))).write(
        const TransactionsCompanion(version: Value(2), localRev: Value(3)),
      );
      final batch = await syncDao.freezeBatch();

      final summary = await syncDao.applyPushResponse(
        batchId: batch!.batchId,
        revMap: SyncDao.decodeRevMap(batch.revMapJson),
        response: PushResponse(
          epoch: 1,
          currentSeq: 20,
          results: [
            PushRowResult(
              entity: SyncEntity.transactions,
              id: txId,
              status: PushRowStatus.conflict,
              reason: PushRowReason.versionMismatch,
              conflictId: 'srv-conf-1',
              baseVersion: 2,
              serverVersion: 4,
              serverRow: {
                'version': 4,
                'book_id': _bookId,
                'account_id': accId,
                'tx_type': 1,
                'amount': 8888,
                'occurred_at': '2023-11-14T22:13:20.000Z',
                'note': '他人版本',
                'is_deleted': false,
                'created_at': '2023-11-14T22:13:20.000Z',
                'updated_at': '2023-11-14T22:14:00.000Z',
                'updated_by': 'u2',
                'updated_by_display_name': '小红',
                'last_device_id': 'dev-2',
              },
            ),
          ],
        ),
      );

      expect(summary.conflicts, 1);
      final row = await (db.select(
        db.transactions,
      )..where((t) => t.id.equals(txId))).getSingle();
      expect(row.syncStatus, SyncStatus.conflict);
      expect(row.version, 2, reason: 'version 必须保持原 base_version');
      expect(row.amount, 1000, reason: '本地业务字段一个都不覆盖');
      expect(row.note, '我的版本');

      final tickets = await syncDao.openTicketsForRow('transactions', txId);
      expect(tickets, hasLength(1));
      expect(tickets.single.serverConflictId, 'srv-conf-1');
      expect(tickets.single.remoteActorName, '小红');
      expect(jsonDecode(tickets.single.diffFieldsJson), containsAll(['amount', 'note']));
    });

    test('种子冲突内容完全一致时自动收敛，不开本地工单但返回待关工单', () async {
      final cats = await db.select(db.categories).get();
      final food = cats.firstWhere((c) => c.parentId == null);
      final batch = await syncDao.freezeBatch();

      final serverRow = {
        'book_id': _bookId,
        'parent_id': null,
        'name': food.name,
        'tx_type': food.txType,
        'icon': food.icon,
        'color_hex': food.colorHex,
        'sort_order': food.sortOrder,
        'is_deleted': false,
        'deleted_at': null,
        'created_at': DateTime.fromMillisecondsSinceEpoch(
          food.createdAtMs,
          isUtc: true,
        ).toIso8601String(),
        'updated_at': DateTime.fromMillisecondsSinceEpoch(
          food.updatedAtMs,
          isUtc: true,
        ).toIso8601String(),
        'version': 1,
      };

      final summary = await syncDao.applyPushResponse(
        batchId: batch!.batchId,
        revMap: SyncDao.decodeRevMap(batch.revMapJson),
        response: PushResponse(
          epoch: 1,
          currentSeq: 5,
          results: [
            PushRowResult(
              entity: SyncEntity.categories,
              id: food.id,
              status: PushRowStatus.conflict,
              reason: PushRowReason.versionMismatch,
              conflictId: 'seed-conf-1',
              baseVersion: 0,
              serverVersion: 1,
              serverRow: serverRow,
            ),
          ],
        ),
      );

      expect(summary.convergedSeeds, 1);
      expect(summary.conflicts, 0);
      expect(summary.serverConflictsToResolve, hasLength(1));
      expect(summary.serverConflictsToResolve.single.conflictId, 'seed-conf-1');
      expect(await syncDao.openTicketsForRow('categories', food.id), isEmpty);

      final updated = await (db.select(
        db.categories,
      )..where((t) => t.id.equals(food.id))).getSingle();
      expect(updated.version, 1);
      expect(updated.syncStatus, SyncStatus.synced);
    });

    test('CONFLICT / GONE 保留推送方版本并支持重建或放弃', () async {
      final accId = await markAllSynced();
      final txId = await ledgerDao.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 600,
        occurredAtMs: now,
      );
      await (db.update(db.transactions)..where((t) => t.id.equals(txId))).write(
        const TransactionsCompanion(version: Value(3)),
      );
      final batch = await syncDao.freezeBatch();

      final summary = await syncDao.applyPushResponse(
        batchId: batch!.batchId,
        revMap: SyncDao.decodeRevMap(batch.revMapJson),
        response: PushResponse(
          epoch: 1,
          currentSeq: 30,
          results: [
            PushRowResult(
              entity: SyncEntity.transactions,
              id: txId,
              status: PushRowStatus.conflict,
              reason: PushRowReason.gone,
              baseVersion: 3,
            ),
          ],
        ),
      );

      expect(summary.goneTickets, 1);
      final tickets = await syncDao.openTicketsForRow('transactions', txId);
      expect(tickets, hasLength(1));
      expect(tickets.single.kind, ConflictKind.gone);
      expect(tickets.single.serverConflictId, isNull);

      final newId = await syncDao.recreateGoneRow(
        entity: 'transactions',
        rowId: txId,
        ticketId: tickets.single.id,
      );
      expect(newId, isNot(txId));
      final recreated = await (db.select(
        db.transactions,
      )..where((t) => t.id.equals(newId))).getSingle();
      expect(recreated.version, 0);
      expect(recreated.syncStatus, SyncStatus.pending);
      expect(
        await (db.select(
          db.transactions,
        )..where((t) => t.id.equals(txId))).getSingleOrNull(),
        isNull,
      );
    });

    test('REJECTED: MISSING_PARENT 连续 5 轮置 3，其余立即置 3', () async {
      final accId = await markAllSynced();
      final txMissing = await ledgerDao.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 100,
        occurredAtMs: now,
      );
      final txInvalid = await ledgerDao.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 200,
        occurredAtMs: now,
      );

      for (var round = 1; round <= 5; round++) {
        final batch = await syncDao.freezeBatch();
        await syncDao.applyPushResponse(
          batchId: batch!.batchId,
          revMap: SyncDao.decodeRevMap(batch.revMapJson),
          response: PushResponse(
            epoch: 1,
            currentSeq: round,
            results: [
              PushRowResult(
                entity: SyncEntity.transactions,
                id: txMissing,
                status: PushRowStatus.rejected,
                reason: PushRowReason.missingParent,
              ),
              if (round == 1)
                PushRowResult(
                  entity: SyncEntity.transactions,
                  id: txInvalid,
                  status: PushRowStatus.rejected,
                  reason: PushRowReason.validationFailed,
                ),
            ],
          ),
        );

        final row = await (db.select(
          db.transactions,
        )..where((t) => t.id.equals(txMissing))).getSingle();
        expect(row.missingParentAttempts, round);
        expect(
          row.syncStatus,
          round < 5 ? SyncStatus.pending : SyncStatus.rejected,
        );
      }

      final bad = await (db.select(
        db.transactions,
      )..where((t) => t.id.equals(txInvalid))).getSingle();
      expect(bad.syncStatus, SyncStatus.rejected);
    });
  });

  group('Inbox 单事务 Apply', () {
    test('乱序到达、版本号幂等、不覆盖非 SYNCED 行、忽略未拥有账单墓碑、重算余额与游标同事务', () async {
      final accId = await markAllSynced();
      // 本地有一笔待上传编辑，不得被远端高版本覆盖
      final dirtyTx = await ledgerDao.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 1500,
        occurredAtMs: now,
      );
      // 本地已有一笔 version=5 的记录，拉到 version=4 的旧数据应跳过
      final syncedTx = await ledgerDao.createTransaction(
        accountId: accId,
        txType: TxType.income,
        amount: 5000,
        occurredAtMs: now,
      );
      final batch = await syncDao.freezeBatch();
      await syncDao.applyPushResponse(
        batchId: batch!.batchId,
        revMap: SyncDao.decodeRevMap(batch.revMapJson),
        response: PushResponse(
          epoch: 1,
          currentSeq: 50,
          results: [
            PushRowResult(
              entity: SyncEntity.transactions,
              id: syncedTx,
              status: PushRowStatus.accepted,
              version: 5,
            ),
          ],
        ),
      );
      // 把 dirtyTx 重新保持为 pending（模拟本地另有一条未上传修改）
      await ledgerDao.updateTransaction(dirtyTx, amount: 1500);

      // 乱序写入 inbox：transactions 先于新 account 到达！
      const session = 'sess-pull-1';
      await syncDao.writeInbox(
        sessionId: session,
        kind: 'PULL',
        watermark: 120,
        rows: [
          RemoteRow(
            entity: SyncEntity.transactions,
            id: 'tx-remote-new',
            version: 1,
            createdBy: 'u2',
            createdByName: '小红',
            updatedBy: 'u2',
            updatedByName: '小红',
            fields: {
              'book_id': _bookId,
              'account_id': 'acc-remote-new',
              'tx_type': 2,
              'amount': 3000,
              'occurred_at': '2023-11-14T22:13:20.000Z',
              'is_deleted': false,
              'created_at': '2023-11-14T22:13:20.000Z',
              'updated_at': '2023-11-14T22:13:20.000Z',
            },
          ),
          // 本地从未拥有过的账单墓碑 → 跳过
          RemoteRow(
            entity: SyncEntity.transactions,
            id: 'tx-remote-tombstone',
            version: 2,
            fields: {
              'book_id': _bookId,
              'account_id': accId,
              'tx_type': 1,
              'amount': 100,
              'occurred_at': '2023-11-14T22:13:20.000Z',
              'is_deleted': true,
              'deleted_at': '2023-11-14T22:15:00.000Z',
              'created_at': '2023-11-14T22:13:20.000Z',
              'updated_at': '2023-11-14T22:15:00.000Z',
            },
          ),
          // 试图覆盖 dirtyTx → 跳过
          RemoteRow(
            entity: SyncEntity.transactions,
            id: dirtyTx,
            version: 9,
            fields: {
              'book_id': _bookId,
              'account_id': accId,
              'tx_type': 1,
              'amount': 99999,
              'occurred_at': '2023-11-14T22:13:20.000Z',
              'is_deleted': false,
              'created_at': '2023-11-14T22:13:20.000Z',
              'updated_at': '2023-11-14T22:15:00.000Z',
            },
          ),
          // 旧版本回声 → 跳过
          RemoteRow(
            entity: SyncEntity.transactions,
            id: syncedTx,
            version: 4,
            fields: {
              'book_id': _bookId,
              'account_id': accId,
              'tx_type': 2,
              'amount': 1,
              'occurred_at': '2023-11-14T22:13:20.000Z',
              'is_deleted': false,
              'created_at': '2023-11-14T22:13:20.000Z',
              'updated_at': '2023-11-14T22:15:00.000Z',
            },
          ),
          // 迟到的新账户（依赖字段存在性：省略 sort_order / include_in_net）
          RemoteRow(
            entity: SyncEntity.accounts,
            id: 'acc-remote-new',
            version: 1,
            fields: {
              'book_id': _bookId,
              'name': '招行',
              'account_type': 'DEBIT',
              'currency': 'CNY',
              'initial_balance': 2000,
              'is_deleted': false,
              'created_at': '2023-11-14T22:13:20.000Z',
              'updated_at': '2023-11-14T22:13:20.000Z',
            },
          ),
        ],
      );

      final summary = await syncDao.applyInboxSession(
        sessionId: session,
        nextCursor: 120,
      );

      expect(summary.inserted, 2);
      expect(summary.skipped, 3);
      expect((await syncDao.requireState()).lastSyncSeq, 120);
      expect(await db.select(db.syncInbox).get(), isEmpty);

      final remoteTx = await (db.select(
        db.transactions,
      )..where((t) => t.id.equals('tx-remote-new'))).getSingle();
      expect(remoteTx.createdByName, '小红');

      final dirtyRow = await (db.select(
        db.transactions,
      )..where((t) => t.id.equals(dirtyTx))).getSingle();
      expect(dirtyRow.amount, 1500, reason: '本地非 SYNCED 行不得被覆盖');

      final bal = await (db.select(
        db.localAccountBalances,
      )..where((t) => t.accountId.equals('acc-remote-new'))).getSingle();
      expect(bal.computedBalance, 5000);
    });
  });

  group('Soft Reset / Hard Reset / 冲突刷新', () {
    test('Soft Reset 保留暂存记录的原始 base_version，且游标取 snapshot_watermark', () async {
      final accId = await markAllSynced();
      final pendingTx = await ledgerDao.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 777,
        occurredAtMs: now,
      );
      // 模拟离线编辑了一笔原本 version = 2 的记录
      await (db.update(db.transactions)..where((t) => t.id.equals(pendingTx)))
          .write(const TransactionsCompanion(version: Value(2), localRev: Value(4)));

      const session = 'soft-1';
      await syncDao.writeInbox(
        sessionId: session,
        kind: 'SNAPSHOT',
        watermark: 500, // 快照起始水位
        rows: [
          RemoteRow(
            entity: SyncEntity.books,
            id: _bookId,
            version: 3,
            syncSeq: 10,
            fields: {
              'name': '家庭账本(云端)',
              'currency': 'CNY',
              'is_deleted': false,
              'created_at': '2023-11-14T22:13:20.000Z',
              'updated_at': '2023-11-14T22:13:20.000Z',
            },
          ),
          RemoteRow(
            entity: SyncEntity.accounts,
            id: accId,
            version: 2,
            syncSeq: 20,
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
          // 云端同一笔记录已经被别人改成了 version = 9（seq = 300）
          RemoteRow(
            entity: SyncEntity.transactions,
            id: pendingTx,
            version: 9,
            syncSeq: 300,
            fields: {
              'book_id': _bookId,
              'account_id': accId,
              'tx_type': 1,
              'amount': 9999,
              'occurred_at': '2023-11-14T22:13:20.000Z',
              'is_deleted': false,
              'created_at': '2023-11-14T22:13:20.000Z',
              'updated_at': '2023-11-14T22:13:20.000Z',
            },
          ),
        ],
      );

      await syncDao.softResetApply(sessionId: session, watermark: 500);

      final stashed = await (db.select(
        db.transactions,
      )..where((t) => t.id.equals(pendingTx))).getSingle();
      expect(stashed.version, 2, reason: '严禁改成云端 version=9，必须保留 base_version=2');
      expect(stashed.amount, 777);
      expect(stashed.syncStatus, SyncStatus.pending);
      expect(stashed.localRev, 4);

      final state = await syncDao.requireState();
      expect(state.lastSyncSeq, 500, reason: '游标必须取 snapshot_watermark 而非最大 sync_seq 300');
      expect(state.syncPaused, isFalse);
      expect(state.pauseReason, isNull);
    });

    test('Soft Reset 遇父记录在云端已硬清理时生成 ORPHANED 工单且不破坏事务', () async {
      final accId = await markAllSynced();
      final orphanTx = await ledgerDao.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 555,
        occurredAtMs: now,
      );

      const session = 'soft-orphan';
      await syncDao.writeInbox(
        sessionId: session,
        kind: 'SNAPSHOT',
        watermark: 600,
        rows: [
          RemoteRow(
            entity: SyncEntity.books,
            id: _bookId,
            version: 2,
            fields: {
              'name': '家庭账本',
              'currency': 'CNY',
              'is_deleted': false,
              'created_at': '2023-11-14T22:13:20.000Z',
              'updated_at': '2023-11-14T22:13:20.000Z',
            },
          ),
          // 注意：accId 不在快照中（云端已硬清理）
        ],
      );

      await syncDao.softResetApply(sessionId: session, watermark: 600);

      expect(
        await (db.select(
          db.transactions,
        )..where((t) => t.id.equals(orphanTx))).getSingleOrNull(),
        isNull,
      );
      final tickets = await syncDao.openTicketsForRow('transactions', orphanTx);
      expect(tickets, hasLength(1));
      expect(tickets.single.kind, ConflictKind.orphaned);
    });

    test('changed_since 返回已消失工单时解冻业务行并保留 localRowJson；90 天清理不删 OPEN', () async {
      final accId = await markAllSynced();
      final txId = await ledgerDao.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 333,
        occurredAtMs: now,
      );
      await (db.update(db.transactions)..where((t) => t.id.equals(txId))).write(
        const TransactionsCompanion(version: Value(1)),
      );
      final batch = await syncDao.freezeBatch();
      await syncDao.applyPushResponse(
        batchId: batch!.batchId,
        revMap: SyncDao.decodeRevMap(batch.revMapJson),
        response: PushResponse(
          epoch: 1,
          currentSeq: 10,
          results: [
            PushRowResult(
              entity: SyncEntity.transactions,
              id: txId,
              status: PushRowStatus.conflict,
              reason: PushRowReason.versionMismatch,
              conflictId: 'srv-c1',
              baseVersion: 1,
              serverVersion: 2,
              serverRow: {
                'version': 2,
                'book_id': _bookId,
                'account_id': accId,
                'tx_type': 1,
                'amount': 444,
                'occurred_at': '2023-11-14T22:13:20.000Z',
                'is_deleted': false,
                'created_at': '2023-11-14T22:13:20.000Z',
                'updated_at': '2023-11-14T22:13:20.000Z',
              },
            ),
          ],
        ),
      );

      // 工单已被他人消解（changed_since 返回 RESOLVED）
      final refresh = await syncDao.refreshConflicts(
        openConflicts: const [],
        changedConflicts: [
          ServerConflict(
            conflictId: 'srv-c1',
            entity: SyncEntity.transactions,
            rowId: txId,
            baseVersion: 1,
            serverVersion: 3,
            status: ConflictState.resolved,
            resolution: ConflictResolution.keepServer,
            resolvedBy: '小明',
            resolvedAtMs: now,
            createdAtMs: now - 1000,
            updatedAtMs: now,
            serverRow: {
              'version': 3,
              'book_id': _bookId,
              'account_id': accId,
              'tx_type': 1,
              'amount': 888,
              'occurred_at': '2023-11-14T22:13:20.000Z',
              'is_deleted': false,
              'created_at': '2023-11-14T22:13:20.000Z',
              'updated_at': '2023-11-14T22:13:20.000Z',
            },
          ),
        ],
        syncedAtMs: now,
      );

      expect(refresh.vanished, 1);
      expect(refresh.unfrozenRows, 1);
      final tx = await (db.select(
        db.transactions,
      )..where((t) => t.id.equals(txId))).getSingle();
      expect(tx.syncStatus, SyncStatus.synced);
      expect(tx.version, 3);
      expect(tx.amount, 888);

      // 超过 90 天清理掉 RESOLVED，但 OPEN 工单（若新建）永不清理
      now += 91 * 24 * 3600 * 1000;
      await db.into(db.syncConflicts).insert(
        SyncConflictsCompanion.insert(
          id: 'still-open',
          entity: 'transactions',
          rowId: 'tx-open',
          kind: ConflictKind.gone,
          state: ConflictState.open,
          baseVersion: 1,
          localRowJson: '{}',
          openedAtMs: 1_700_000_000_000,
          serverUpdatedAtMs: 1_700_000_000_000,
        ),
      );
      final pruned = await syncDao.pruneResolvedTickets();
      expect(pruned, 1);
      final remaining = await db.select(db.syncConflicts).get();
      expect(remaining.map((c) => c.id), ['still-open']);
    });
  });
}
