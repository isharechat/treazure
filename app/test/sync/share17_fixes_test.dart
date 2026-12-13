import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treazure/core/logging/structured_log.dart';
import 'package:treazure/data/local/app_database.dart';
import 'package:treazure/data/local/daos/ledger_dao.dart';
import 'package:treazure/data/local/daos/sync_dao.dart';
import 'package:treazure/data/local/registry_database.dart';
import 'package:treazure/data/sync/sync_catalog.dart';
import 'package:treazure/data/sync/sync_engine.dart';
import 'package:treazure/domain/ledger/ledger_rules.dart';
import 'package:treazure/domain/seed/seed_categories.dart';
import 'package:treazure/domain/sync/pause_reason.dart';
import 'package:treazure/domain/sync/sync_api.dart';
import 'package:treazure/domain/sync/sync_entity.dart';
import 'package:treazure/domain/sync/sync_models.dart';

const String _userId = '0193a0aa-0000-7000-8000-0000000000aa';
const String _bookId = '0193a0aa-0000-7000-8000-000000000001';
const String _deviceId = 'device-a';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test(
    'AUTH_REQUIRED 账号级暂停状态持久化到 RegistryDatabase，重启新 SyncEngine 不丢失',
    () async {
      final tempDir = await Directory.systemTemp.createTemp('treazure_auth_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final registryDb = RegistryDatabase(NativeDatabase.memory());
      final bookDb = AppDatabase(NativeDatabase.memory());
      addTearDown(() async {
        await bookDb.close();
        await registryDb.close();
      });

      await LedgerDao(bookDb).bootstrapBook(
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
        ],
      );
      await SyncCatalogStore(registryDb).refresh(_userId, const [
        RemoteBook(
          bookId: _bookId,
          name: '家庭账本',
          currency: 'CNY',
          role: BookRole.owner,
          membershipStatus: MembershipStatus.active,
          memberCount: 1,
        ),
      ]);

      final api = _AuthFailSyncApi();
      final databases = _InMemorySyncDatabaseProvider({_bookId: bookDb});

      SyncEngine buildEngine() => SyncEngine(
        api: api,
        databases: databases,
        openRegistry: (_) async => registryDb,
        log: LocalStructuredLog(tempDir),
        deviceId: _deviceId,
        previewFileProvider: (_, bookId) async =>
            File('${tempDir.path}/preview_$bookId.sqlite'),
      );

      // 1. 首次运行触发 AUTH_REQUIRED
      final engine1 = buildEngine();
      await engine1.syncBook(_userId, _bookId);
      expect(engine1.authRequired, isTrue);

      // 2. 模拟 App 重启：全新 SyncEngine 实例，共享同一个持久化的 RegistryDatabase
      api.throwAuthRequired = false;
      api.pushOrPullCalls = 0;
      final engine2 = buildEngine();
      final skippedAll = await engine2.syncAll(_userId);
      expect(
        skippedAll,
        isEmpty,
        reason: '重启后仍应处于 AUTH_REQUIRED 暂停态，不发起同步',
      );
      final skippedSingle = await engine2.syncBook(_userId, _bookId);
      expect(skippedSingle.skippedReason, PauseReason.authRequired);
      expect(api.pushOrPullCalls, 0);

      // 3. 重新登录清除状态后恢复正常同步
      await engine2.clearAuthRequired(userId: _userId);
      final resumed = await engine2.syncBook(_userId, _bookId);
      expect(resumed.skippedReason, isNull);
      expect(resumed.error, isNull);
      expect(api.pushOrPullCalls, greaterThan(0));
    },
  );

  test(
    'SyncDao.applyInboxSession 遇到 sync_status=2 冲突行时不覆盖业务行但刷新 OPEN 工单的 serverRowJson/serverVersion/对端 actor',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      var now = 1_700_000_000_000;
      final ledgerDao = LedgerDao(db, clock: () => now);
      final syncDao = SyncDao(db, clock: () => now);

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
        ],
      );
      final accId = await ledgerDao.createAccount(
        name: '现金',
        accountType: 'CASH',
        initialBalance: 10000,
      );
      final txId = await ledgerDao.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 500,
        occurredAtMs: now,
        note: '我的离线修改',
      );

      // 先模拟本地 Push 遇到 VERSION_MISMATCH，行被冻结为 sync_status = 2，并开出 OPEN 工单（serverVersion=2）
      await syncDao.applyPushResponse(
        batchId: 'batch-1',
        revMap: {'transactions:$txId': 1},
        response: PushResponse(
          epoch: 1,
          currentSeq: 2,
          results: [
            PushRowResult(
              entity: SyncEntity.transactions,
              id: txId,
              status: PushRowStatus.conflict,
              reason: PushRowReason.versionMismatch,
              conflictId: 'srv-conf-1',
              baseVersion: 0,
              serverVersion: 2,
              serverRow: {
                'id': txId,
                'book_id': _bookId,
                'account_id': accId,
                'tx_type': 1,
                'amount': 600,
                'currency': 'CNY',
                'occurred_at': '2023-11-14T22:13:20.000Z',
                'note': 'B 端旧版本',
                'is_deleted': false,
                'created_at': '2023-11-14T22:13:20.000Z',
                'updated_at': '2023-11-14T22:13:20.000Z',
                'version': 2,
                'updated_by': 'user-b',
                'updated_by_display_name': 'Bob',
                'last_device_id': 'dev-b',
              },
            ),
          ],
        ),
      );

      // Pull 拉到对端第 3 位成员 Charlie 对同一行的新版本（version=3, amount=777）
      now += 5000;
      const sessionId = 'pull-session-1';
      await syncDao.writeInbox(
        sessionId: sessionId,
        kind: 'PULL',
        watermark: 10,
        rows: [
          RemoteRow(
            syncSeq: 10,
            entity: SyncEntity.transactions,
            id: txId,
            version: 3,
            fields: {
              'id': txId,
              'book_id': _bookId,
              'account_id': accId,
              'tx_type': 1,
              'amount': 777,
              'currency': 'CNY',
              'occurred_at': '2023-11-14T22:13:20.000Z',
              'note': 'Charlie 最新修改',
              'is_deleted': false,
              'created_at': '2023-11-14T22:13:20.000Z',
              'updated_at': '2023-11-14T22:13:25.000Z',
            },
            createdBy: 'user-b',
            createdByName: 'Bob',
            updatedBy: 'user-c',
            updatedByName: 'Charlie',
            lastDeviceId: 'dev-c',
          ),
        ],
      );

      final summary = await syncDao.applyInboxSession(
        sessionId: sessionId,
        nextCursor: 10,
      );
      expect(summary.skipped, 1);

      // 1. 本地业务行不得被覆盖，仍保留 sync_status = 2 与本地金额 500
      final tx = await (db.select(
        db.transactions,
      )..where((t) => t.id.equals(txId))).getSingle();
      expect(tx.syncStatus, SyncStatus.conflict);
      expect(tx.amount, 500);
      expect(tx.note, '我的离线修改');

      // 2. 本地 OPEN 工单的 serverVersion / serverRowJson / 对端 actor 必须同步刷新到 v3 / Charlie
      final ticket = await (db.select(
        db.syncConflicts,
      )..where((t) => t.serverConflictId.equals('srv-conf-1'))).getSingle();
      expect(ticket.serverVersion, 3);
      expect(ticket.remoteActorUserId, 'user-c');
      expect(ticket.remoteActorName, 'Charlie');
      expect(ticket.remoteDeviceId, 'dev-c');
      final srvJson = jsonDecode(ticket.serverRowJson!) as Map<String, Object?>;
      expect(srvJson['amount'], 777);
      expect(srvJson['note'], 'Charlie 最新修改');
    },
  );
}

class _InMemorySyncDatabaseProvider implements SyncDatabaseProvider {
  _InMemorySyncDatabaseProvider(this.dbs);

  final Map<String, AppDatabase> dbs;

  @override
  Future<AppDatabase> open(String userId, String bookId) async => dbs[bookId]!;

  @override
  Future<void> release(String userId, String bookId) async {}
}

class _AuthFailSyncApi implements SyncApi {
  bool throwAuthRequired = true;
  int pushOrPullCalls = 0;

  @override
  Future<ServerSyncState> fetchState(String bookId) async => ServerSyncState(
    bookId: bookId,
    epoch: 1,
    currentSeq: 0,
    minValidSeq: 0,
    role: BookRole.owner,
    memberCount: 1,
  );

  @override
  Future<PushResponse> push({
    required String bookId,
    required int epoch,
    required String frozenPayloadJson,
  }) async {
    pushOrPullCalls++;
    if (throwAuthRequired) {
      throw const SyncApiException(
        code: SyncErrorCode.authRequired,
        message: 'refresh failed',
        statusCode: 401,
      );
    }
    return const PushResponse(epoch: 1, currentSeq: 0, results: []);
  }

  @override
  Future<PullPage> pull({
    required String bookId,
    required int epoch,
    required int cursor,
    int limit = 500,
  }) async {
    pushOrPullCalls++;
    if (throwAuthRequired) {
      throw const SyncApiException(
        code: SyncErrorCode.authRequired,
        message: 'refresh failed',
        statusCode: 401,
      );
    }
    return PullPage(
      epoch: epoch,
      changes: const [],
      nextCursor: cursor,
      highWatermark: cursor,
      hasMore: false,
    );
  }

  @override
  Future<List<ServerConflict>> listConflicts({
    required String bookId,
    required int epoch,
    String? status,
    int? changedSinceMs,
  }) async => const [];

  @override
  Future<BookEventPage> listEvents({
    required String bookId,
    required int afterId,
    int limit = 100,
  }) async =>
      const BookEventPage(events: [], nextId: 0, hasMore: false);

  @override
  Future<List<RemoteBook>> listBooks() async => const [
    RemoteBook(
      bookId: _bookId,
      name: '家庭账本',
      currency: 'CNY',
      role: BookRole.owner,
      membershipStatus: MembershipStatus.active,
      memberCount: 1,
    ),
  ];

  @override
  Future<BookRegistrationResult> registerBook({
    required String bookId,
    required String name,
    required String currency,
    String? icon,
    int? sortOrder,
    int? createdAtMs,
    int? updatedAtMs,
  }) async => const BookRegistrationResult(
    bookId: _bookId,
    epoch: 1,
    currentSeq: 0,
    role: BookRole.owner,
  );

  @override
  Future<SnapshotPage> snapshot({
    required String bookId,
    required int epoch,
    String? cursor,
    int limit = 1000,
  }) async => const SnapshotPage(
    epoch: 1,
    snapshotWatermark: 0,
    rows: [],
    hasMore: false,
  );

  @override
  Future<ResolveConflictResult> resolveConflict({
    required String bookId,
    required int epoch,
    required ResolveConflictRequest request,
  }) async => const ResolveConflictResult(
    conflictId: 'c1',
    status: 'RESOLVED',
    resolution: 'KEEP_SERVER',
    newVersion: 1,
  );

  @override
  Future<RestoreImpact> restoreImpact({
    required String bookId,
    required int epoch,
    required String snapshotId,
  }) async => const RestoreImpact(
    snapshotId: 's1',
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
  }) async => const RestoreResult(
    newEpoch: 2,
    restoredSeq: 0,
    guardSnapshotId: 'pre',
    discardedRows: 0,
  );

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
  }) async => SnapshotDownload(
    bytes: const Stream.empty(),
    checksumSha256: '',
    formatVersion: 1,
  );
}
