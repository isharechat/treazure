import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:treazure/core/logging/structured_log.dart';
import 'package:treazure/data/local/app_database.dart';
import 'package:treazure/data/local/daos/ledger_dao.dart';
import 'package:treazure/data/local/daos/sync_dao.dart';
import 'package:treazure/data/local/registry_database.dart';
import 'package:treazure/data/remote/dio_sync_api.dart';
import 'package:treazure/data/remote/sync_auth.dart';
import 'package:treazure/data/sync/sync_catalog.dart';
import 'package:treazure/data/sync/sync_engine.dart';
import 'package:treazure/data/sync/sync_outcome.dart';
import 'package:treazure/domain/ledger/ledger_exceptions.dart';
import 'package:treazure/domain/ledger/ledger_rules.dart';
import 'package:treazure/domain/seed/seed_categories.dart';
import 'package:treazure/domain/seed/seed_ids.dart';
import 'package:treazure/domain/sync/pause_reason.dart';
import 'package:treazure/domain/sync/sync_api.dart';
import 'package:treazure/domain/sync/sync_models.dart';

/// 真实多端并发端到端联调测试：
/// 客户端真实 `SyncEngine` + `DioSyncApi` + `AppDatabase` + `RegistryDatabase`
/// 直连真实 Java 服务端 + PostgreSQL 17。
///
/// 运行方式：`TREAZURE_E2E_URL=http://127.0.0.1:18082 flutter test test/e2e/multi_client_e2e_test.dart`
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final baseUrl = Platform.environment['TREAZURE_E2E_URL'];
  if (baseUrl == null || baseUrl.isEmpty) {
    test('跳过 E2E（未设置 TREAZURE_E2E_URL）', () {}, skip: '需要设置 TREAZURE_E2E_URL');
    return;
  }

  late Directory tempDir;
  final clients = <_ClientHarness>[];

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('treazure_e2e_');
  });

  tearDown(() async {
    for (final c in clients) {
      await c.dispose();
    }
    clients.clear();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<_ClientHarness> registerUser({
    required String prefix,
    required String displayName,
    required String deviceId,
  }) async {
    final suffix = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final username = '${prefix}_$suffix';
    final dio = Dio(BaseOptions(baseUrl: baseUrl));
    final resp = await dio.post<Map<String, dynamic>>(
      '/api/v1/auth/register',
      data: {
        'username': username,
        'password': 'Password123!',
        'display_name': displayName,
      },
      options: Options(headers: {'X-Device-Id': deviceId}),
    );
    final data = resp.data!;
    final tokens = InMemoryTokenStore(
      currentAccessToken: data['access_token'] as String,
      currentRefreshToken: data['refresh_token'] as String,
    );
    final refresher = DioAuthRefresher(dio: dio, tokens: tokens);
    dio.interceptors.add(
      SyncAuthInterceptor(tokens: tokens, refresher: refresher, dio: dio),
    );
    final meResp = await dio.get<Map<String, dynamic>>('/api/v1/auth/me');
    final userId = meResp.data!['user_id'] as String;

    final harness = _ClientHarness(
      userId: userId,
      deviceId: deviceId,
      displayName: displayName,
      dio: dio,
      api: DioSyncApi(dio: dio, deviceId: deviceId),
      rootDir: tempDir,
    );
    clients.add(harness);
    return harness;
  }

  test('端到端多人并发：冲突三选一 / 409 CONFLICT_SET_CHANGED / 删账户后记账 / 快照还原 409 / 403 移除与退出', () async {
    final alice = await registerUser(
      prefix: 'alice',
      displayName: 'Alice',
      deviceId: 'dev-alice',
    );
    final bob = await registerUser(
      prefix: 'bob',
      displayName: 'Bob',
      deviceId: 'dev-bob',
    );
    final charlie = await registerUser(
      prefix: 'charlie',
      displayName: 'Charlie',
      deviceId: 'dev-charlie',
    );

    final bookId = newUuidV7();
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;

    // ----------------------------------------------------------------
    // 1. Alice 建账（生成种子分类）、建 2 个账户、记 3 笔账并同步上云
    // ----------------------------------------------------------------
    final aliceDb = await alice.openBook(bookId);
    final aliceLedger = LedgerDao(aliceDb);
    await aliceLedger.bootstrapBook(
      bookId: bookId,
      userId: alice.userId,
      deviceId: alice.deviceId,
      name: '家庭共享账本',
      seedCategories: const [
        SeedCategorySpec(
          seedKey: 'expense:food',
          name: '餐饮',
          txType: CategoryTxType.expense,
          icon: 'food',
        ),
        SeedCategorySpec(
          seedKey: 'expense:transport',
          name: '交通',
          txType: CategoryTxType.expense,
          icon: 'car',
        ),
      ],
    );
    await alice.registerInCatalog(bookId, '家庭共享账本', BookRole.owner);

    final accCash = await aliceLedger.createAccount(
      name: '现金',
      accountType: 'CASH',
      initialBalance: 100000,
    );
    final accExtra = await aliceLedger.createAccount(
      name: '备用卡',
      accountType: 'DEBIT',
      initialBalance: 50000,
    );
    final tx1 = await aliceLedger.createTransaction(
      accountId: accCash,
      txType: TxType.expense,
      amount: 1000,
      occurredAtMs: now,
      note: '初始账单1',
    );
    final tx2 = await aliceLedger.createTransaction(
      accountId: accCash,
      txType: TxType.expense,
      amount: 2000,
      occurredAtMs: now + 100,
      note: '初始账单2',
    );
    final tx3 = await aliceLedger.createTransaction(
      accountId: accCash,
      txType: TxType.expense,
      amount: 3000,
      occurredAtMs: now + 200,
      note: '初始账单3',
    );

    final rAlice1 = await alice.engine.syncBook(alice.userId, bookId);
    expect(rAlice1.error, isNull);
    final aliceCatsBefore = await aliceDb.select(aliceDb.categories).get();
    expect(aliceCatsBefore, hasLength(2));

    // ----------------------------------------------------------------
    // 2. Alice 邀请 Bob 和 Charlie（S8: 加入方不生成种子分类）
    // ----------------------------------------------------------------
    final invBob = await alice.createInvite(bookId);
    await bob.acceptInvite(invBob);
    await bob.joinBook(bookId, '家庭共享账本');
    final rBobJoin = await bob.engine.syncBook(bob.userId, bookId);
    expect(rBobJoin.error, isNull);

    final invCharlie = await alice.createInvite(bookId);
    await charlie.acceptInvite(invCharlie);
    await charlie.joinBook(bookId, '家庭共享账本');
    final rCharlieJoin = await charlie.engine.syncBook(charlie.userId, bookId);
    expect(rCharlieJoin.error, isNull);

    final bobDb = await bob.openBook(bookId);
    final charlieDb = await charlie.openBook(bookId);
    expect(await bobDb.select(bobDb.categories).get(), hasLength(2));
    expect(await charlieDb.select(charlieDb.categories).get(), hasLength(2));

    // ----------------------------------------------------------------
    // 2b. SHARE-32 分类外观：Alice 新增两级分类（自定义图标/颜色）并同步，
    //     Bob 原样回填；EDITOR 成员在自己设备上新增分类被数据层拒绝。
    // ----------------------------------------------------------------
    final catParentId = await aliceLedger.createCategory(
      name: '旅行基金',
      txType: CategoryTxType.expense,
      icon: 'flight',
      colorHex: '#123ABC',
    );
    final catChildId = await aliceLedger.createCategory(
      name: '机票',
      txType: CategoryTxType.expense,
      icon: 'medical_services',
      colorHex: '#0A1B2C',
      parentId: catParentId,
    );
    expect((await alice.engine.syncBook(alice.userId, bookId)).error, isNull);

    final bobCatLedger = LedgerDao(bobDb);
    await expectLater(
      bobCatLedger.createCategory(
        name: '越权分类',
        txType: CategoryTxType.expense,
        icon: 'movie',
      ),
      throwsA(isA<InsufficientRoleException>()),
    );

    expect((await bob.engine.syncBook(bob.userId, bookId)).error, isNull);
    final bobCatParent = await (bobDb.select(bobDb.categories)
          ..where((t) => t.id.equals(catParentId)))
        .getSingle();
    expect(bobCatParent.icon, 'flight');
    expect(bobCatParent.colorHex, '#123ABC');
    final bobCatChild = await (bobDb.select(bobDb.categories)
          ..where((t) => t.id.equals(catChildId)))
        .getSingle();
    expect(bobCatChild.parentId, catParentId);
    expect(bobCatChild.icon, 'medical_services');
    expect(bobCatChild.colorHex, '#0A1B2C');
    // 被拒绝的新增不留脏行：Bob 仍只有 2 个种子 + Alice 同步来的 2 个。
    expect(await bobDb.select(bobDb.categories).get(), hasLength(4));

    // ----------------------------------------------------------------
    // 3. 三机离线并发改同一笔 tx1 → 409 CONFLICT_SET_CHANGED + 三选一合并
    // ----------------------------------------------------------------
    await aliceLedger.updateTransaction(tx1, amount: 1500, note: 'Alice改');
    final bobLedger = LedgerDao(bobDb);
    await bobLedger.updateTransaction(tx1, amount: 1800, note: 'Bob改');
    final charlieLedger = LedgerDao(charlieDb);
    await charlieLedger.updateTransaction(tx1, amount: 1900, note: 'Charlie改');

    // Alice 先推成功（v2）
    expect((await alice.engine.syncBook(alice.userId, bookId)).error, isNull);
    // Bob 后推 → VERSION_MISMATCH（tx1 冻结 sync_status=2，保留 Bob 本地 1800）
    expect((await bob.engine.syncBook(bob.userId, bookId)).error, isNull);
    final bobTx1 = await (bobDb.select(bobDb.transactions)
          ..where((t) => t.id.equals(tx1)))
        .getSingle();
    expect(bobTx1.syncStatus, SyncStatus.conflict);
    expect(bobTx1.amount, 1800);

    final bobTicketsBeforeCharlie = await SyncDao(bobDb).openTicketsForRow(
      'transactions',
      tx1,
    );
    expect(bobTicketsBeforeCharlie, hasLength(1));

    // Charlie 再推 → 服务端为 tx1 再开第 2 张 OPEN 工单
    expect((await charlie.engine.syncBook(charlie.userId, bookId)).error, isNull);

    // Bob 用旧的（仅 1 张）工单集合尝试消解：SyncEngine 内部定向刷新先拉回最新工单，
    // 若直接用旧 expectedOpenConflictIds 调 API 必返回 409 CONFLICT_SET_CHANGED
    await expectLater(
      () => bob.api.resolveConflict(
        bookId: bookId,
        epoch: 1,
        request: ResolveConflictRequest(
          conflictId: bobTicketsBeforeCharlie.single.serverConflictId!,
          resolution: ConflictResolution.keepIncoming,
          expectedServerVersion:
              bobTicketsBeforeCharlie.single.serverVersion!,
          expectedOpenConflictIds: [
            bobTicketsBeforeCharlie.single.serverConflictId!,
          ],
        ),
      ),
      throwsA(
        isA<SyncApiException>().having(
          (e) => e.code,
          'code',
          SyncErrorCode.conflictSetChanged,
        ),
      ),
    );

    // 通过 SyncEngine.resolveConflict(KEEP_INCOMING) 刷新并合并全部 OPEN 工单
    final resolveOutcome1 = await bob.engine.resolveConflict(
      userId: bob.userId,
      bookId: bookId,
      localTicketId: bobTicketsBeforeCharlie.single.id,
      resolution: ConflictResolution.keepIncoming,
    );
    expect(resolveOutcome1.resolved, isTrue);

    // Alice 同步：收到 CONFLICT_RESOLVED 并看到 Bob 的 1800，且不被旧 serverRowJson 回盖
    expect((await alice.engine.syncBook(alice.userId, bookId)).error, isNull);
    final aliceTx1After = await (aliceDb.select(aliceDb.transactions)
          ..where((t) => t.id.equals(tx1)))
        .getSingle();
    expect(aliceTx1After.amount, 1800);
    expect(aliceTx1After.note, 'Bob改');
    expect(aliceTx1After.syncStatus, SyncStatus.synced);

    // tx2: KEEP_SERVER 测试
    await aliceLedger.updateTransaction(tx2, amount: 2222, note: 'Alice-tx2');
    await bobLedger.updateTransaction(tx2, amount: 2999, note: 'Bob-tx2');
    expect((await alice.engine.syncBook(alice.userId, bookId)).error, isNull);
    expect((await bob.engine.syncBook(bob.userId, bookId)).error, isNull);
    final bobTx2Ticket =
        (await SyncDao(bobDb).openTicketsForRow('transactions', tx2)).single;
    final resolveOutcome2 = await bob.engine.resolveConflict(
      userId: bob.userId,
      bookId: bookId,
      localTicketId: bobTx2Ticket.id,
      resolution: ConflictResolution.keepServer,
    );
    expect(resolveOutcome2.resolved, isTrue);
    final bobTx2After = await (bobDb.select(bobDb.transactions)
          ..where((t) => t.id.equals(tx2)))
        .getSingle();
    expect(bobTx2After.amount, 2222);

    // tx3: 「两个都保留」（keepBoth=true）→ 双方账单都不丢
    await aliceLedger.updateTransaction(tx3, amount: 3111, note: 'Alice-tx3');
    await bobLedger.updateTransaction(tx3, amount: 3222, note: 'Bob-tx3');
    expect((await alice.engine.syncBook(alice.userId, bookId)).error, isNull);
    expect((await bob.engine.syncBook(bob.userId, bookId)).error, isNull);
    final bobTx3Ticket =
        (await SyncDao(bobDb).openTicketsForRow('transactions', tx3)).single;
    final resolveOutcome3 = await bob.engine.resolveConflict(
      userId: bob.userId,
      bookId: bookId,
      localTicketId: bobTx3Ticket.id,
      resolution: ConflictResolution.keepIncoming,
      keepBoth: true,
    );
    expect(resolveOutcome3.resolved, isTrue);
    expect(resolveOutcome3.recreatedRowId, isNotNull);
    expect((await bob.engine.syncBook(bob.userId, bookId)).error, isNull);
    expect((await alice.engine.syncBook(alice.userId, bookId)).error, isNull);
    final aliceTxs = await aliceDb.select(aliceDb.transactions).get();
    expect(aliceTxs.any((t) => t.amount == 3111), isTrue);
    expect(aliceTxs.any((t) => t.amount == 3222), isTrue);

    // ----------------------------------------------------------------
    // 4. S9 权限边界 + double 金额严格拒绝
    // ----------------------------------------------------------------
    // Bob (EDITOR) 越权改账户名：客户端 DAO 角色断言拦截
    await expectLater(
      () => bobLedger.updateAccount(accCash, name: 'EDITOR越权改名'),
      throwsA(isA<InsufficientRoleException>()),
    );
    // 直接向服务端 Push 账户行 → REJECTED / FORBIDDEN_ENTITY
    final forbiddenPush = await bob.api.push(
      bookId: bookId,
      epoch: 1,
      frozenPayloadJson: jsonEncode({
        'batch_id': newUuidV7(),
        'epoch': 1,
        'changes': [
          {
            'table': 'accounts',
            'id': accCash,
            'base_version': 1,
            'fields': {'name': '越权改'},
          },
        ],
      }),
    );
    expect(forbiddenPush.results.single.status, PushRowStatus.rejected);
    expect(
      forbiddenPush.results.single.reason,
      PushRowReason.forbiddenEntity,
    );

    // 严格拒绝 double 金额
    final doublePush = await alice.api.push(
      bookId: bookId,
      epoch: 1,
      frozenPayloadJson: jsonEncode({
        'batch_id': newUuidV7(),
        'epoch': 1,
        'changes': [
          {
            'table': 'transactions',
            'id': newUuidV7(),
            'base_version': 0,
            'fields': {
              'book_id': bookId,
              'account_id': accCash,
              'tx_type': 1,
              'amount': 12.5,
              'occurred_at': DateTime.now().toUtc().toIso8601String(),
              'is_deleted': false,
              'created_at': DateTime.now().toUtc().toIso8601String(),
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            },
          },
        ],
      }),
    );
    expect(doublePush.results.single.status, PushRowStatus.rejected);
    expect(
      doublePush.results.single.reason,
      PushRowReason.validationFailed,
    );

    // ----------------------------------------------------------------
    // 5. A 端删账户 + B 端向该账户记账（软删除父账户不阻塞、不丢账）
    // ----------------------------------------------------------------
    await aliceLedger.softDeleteAccount(accExtra);
    expect((await alice.engine.syncBook(alice.userId, bookId)).error, isNull);
    final txOnDeletedAcc = await bobLedger.createTransaction(
      accountId: accExtra,
      txType: TxType.expense,
      amount: 444,
      occurredAtMs: now + 500,
      note: '向已删账户记账',
    );
    expect((await bob.engine.syncBook(bob.userId, bookId)).error, isNull);
    expect((await alice.engine.syncBook(alice.userId, bookId)).error, isNull);
    final aliceOrphanTx = await (aliceDb.select(aliceDb.transactions)
          ..where((t) => t.id.equals(txOnDeletedAcc)))
        .getSingle();
    expect(aliceOrphanTx.amount, 444);

    // ----------------------------------------------------------------
    // 6. A 端快照还原（明文快照流 + 预览库）→ B 端 409 硬熔断 + 三选一对齐
    // ----------------------------------------------------------------
    final snapCreated = await alice.createSnapshot(bookId);
    final snapId =
        (snapCreated['snapshot_id'] ?? snapCreated['id']) as String;

    // 快照之后 Alice 再记一笔（还原后应消失）
    final txAfterSnap = await aliceLedger.createTransaction(
      accountId: accCash,
      txType: TxType.expense,
      amount: 9999,
      occurredAtMs: now + 900,
      note: '快照后新增',
    );
    expect((await alice.engine.syncBook(alice.userId, bookId)).error, isNull);

    // 预览下载明文快照写入独立只读预览库
    final preview = await alice.engine.startRestorePreview(
      userId: alice.userId,
      bookId: bookId,
      snapshotId: snapId,
    );
    expect(File(preview.previewFilePath).existsSync(), isTrue);

    // 确认还原 → epoch 1 -> 2
    final confirmed = await alice.engine.confirmRestore(
      userId: alice.userId,
      bookId: bookId,
      snapshotId: snapId,
    );
    expect(confirmed.newEpoch, 2);
    expect(File(preview.previewFilePath).existsSync(), isFalse);
    expect(
      await (aliceDb.select(aliceDb.transactions)
            ..where((t) => t.id.equals(txAfterSnap)))
          .getSingleOrNull(),
      isNull,
    );

    // Bob 离线新建一笔账单后上线 → 触发 409 EPOCH_MISMATCH 硬熔断
    final bobOfflineTx = await bobLedger.createTransaction(
      accountId: accCash,
      txType: TxType.expense,
      amount: 777,
      occurredAtMs: now + 1000,
      note: 'Bob还原前离线新账单',
    );
    final bob409 = await bob.engine.syncBook(bob.userId, bookId);
    expect(bob409.pausedReason, PauseReason.epochMismatch);

    // 跨纪元铁律：EPOCH_MISMATCH 拒绝 Soft Reset
    await bob.engine.softReset(bob.userId, bookId);
    expect((await SyncDao(bobDb).requireState()).pauseReason, PauseReason.epochMismatch);

    // Bob 选「仅带入离线新建并对齐云端」
    final aligned = await bob.engine.alignAfterEpochMismatch(
      bob.userId,
      bookId,
      choice: EpochAlignmentChoice.keepNewOnly,
      carryOverIds: [bobOfflineTx],
    );
    expect(aligned.targetEpoch, 2);
    expect(aligned.carriedOverIds, hasLength(1));
    expect((await bob.engine.syncBook(bob.userId, bookId)).error, isNull);
    expect((await alice.engine.syncBook(alice.userId, bookId)).error, isNull);
    final aliceSawBobCarry = await aliceDb.select(aliceDb.transactions).get();
    expect(aliceSawBobCarry.any((t) => t.amount == 777), isTrue);

    // ----------------------------------------------------------------
    // 7. 成员被移除 / 主动退出：本地保留只读副本、403 不污染冲突通道
    // ----------------------------------------------------------------
    final bobConflictsBeforeRemove = await bobDb.select(bobDb.syncConflicts).get();
    await alice.removeMember(bookId, bob.userId);
    final bobAfterRemove = await bob.engine.syncBook(bob.userId, bookId);
    expect(bobAfterRemove.pausedReason, PauseReason.memberRemoved);

    final bobReg = await (bob.registry.select(bob.registry.bookRegistry)
          ..where((t) => t.bookId.equals(bookId)))
        .getSingle();
    expect(bobReg.readOnly, isTrue);
    expect(bobReg.membershipStatus, MembershipStatus.removed);
    // 403 不得污染冲突通道
    final bobConflictsAfterRemove = await bobDb.select(bobDb.syncConflicts).get();
    expect(bobConflictsAfterRemove.length, bobConflictsBeforeRemove.length);
    // 本地只读副本仍保留全部历史账单
    expect(
      (await bobDb.select(bobDb.transactions).get()).any((t) => t.amount == 777),
      isTrue,
    );

    // Charlie 主动退出
    await charlie.leaveBook(bookId);
    final charlieBooks = await charlie.api.listBooks();
    final charlieEntry = charlieBooks.firstWhere((b) => b.bookId == bookId);
    expect(charlieEntry.isReadOnly, isTrue);
    expect(charlieEntry.membershipStatus, MembershipStatus.left);
  });
}

class _ClientHarness {
  _ClientHarness({
    required this.userId,
    required this.deviceId,
    required this.displayName,
    required this.dio,
    required this.api,
    required this.rootDir,
  }) : registry = RegistryDatabase(NativeDatabase.memory()) {
    engine = SyncEngine(
      api: api,
      databases: _MapProvider(_dbs),
      openRegistry: (_) async => registry,
      log: LocalStructuredLog(Directory(p.join(rootDir.path, 'logs_$userId'))),
      deviceId: deviceId,
      previewFileProvider: (_, bookId) async =>
          File(p.join(rootDir.path, 'preview_${userId}_$bookId.sqlite')),
    );
  }

  final String userId;
  final String deviceId;
  final String displayName;
  final Dio dio;
  final DioSyncApi api;
  final Directory rootDir;
  final RegistryDatabase registry;
  final Map<String, AppDatabase> _dbs = {};
  late final SyncEngine engine;

  Future<AppDatabase> openBook(String bookId) async {
    return _dbs.putIfAbsent(bookId, () => AppDatabase(NativeDatabase.memory()));
  }

  Future<void> registerInCatalog(String bookId, String name, String role) async {
    await SyncCatalogStore(registry).refresh(userId, [
      RemoteBook(
        bookId: bookId,
        name: name,
        currency: 'CNY',
        role: role,
        membershipStatus: MembershipStatus.active,
        memberCount: 1,
      ),
    ]);
  }

  Future<void> joinBook(String bookId, String name) async {
    final db = await openBook(bookId);
    await SyncDao(db).initJoinedBookState(
      bookId: bookId,
      userId: userId,
      deviceId: deviceId,
      role: BookRole.editor,
    );
    await registerInCatalog(bookId, name, BookRole.editor);
  }

  Future<String> createInvite(String bookId) async {
    final resp = await dio.post<Map<String, dynamic>>(
      '/api/v1/books/$bookId/invites',
    );
    return resp.data!['code'] as String;
  }

  Future<void> acceptInvite(String code) async {
    await dio.post<void>(
      '/api/v1/books/invites/accept',
      data: {'code': code},
    );
  }

  Future<Map<String, dynamic>> createSnapshot(String bookId) async {
    final resp = await dio.post<Map<String, dynamic>>(
      '/api/v1/books/$bookId/sync/snapshots',
      options: Options(
        headers: {
          'X-Sync-Epoch': '1',
          'X-Device-Id': deviceId,
          'X-Sync-Protocol': '$kSyncProtocolVersion',
        },
      ),
    );
    return resp.data!;
  }

  Future<void> removeMember(String bookId, String targetUserId) async {
    await dio.delete<void>('/api/v1/books/$bookId/members/$targetUserId');
  }

  Future<void> leaveBook(String bookId) async {
    await dio.post<void>('/api/v1/books/$bookId/leave');
  }

  Future<void> dispose() async {
    for (final db in _dbs.values) {
      await db.close();
    }
    _dbs.clear();
    await registry.close();
    dio.close();
  }
}

class _MapProvider implements SyncDatabaseProvider {
  _MapProvider(this.dbs);

  final Map<String, AppDatabase> dbs;

  @override
  Future<AppDatabase> open(String userId, String bookId) async =>
      dbs.putIfAbsent(bookId, () => AppDatabase(NativeDatabase.memory()));

  @override
  Future<void> release(String userId, String bookId) async {}
}
