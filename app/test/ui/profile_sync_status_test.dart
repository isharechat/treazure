import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:treazure/app/treazure_controller.dart';
import 'package:treazure/core/logging/structured_log.dart';
import 'package:treazure/data/local/app_database.dart';
import 'package:treazure/data/local/connection/connection_manager.dart';
import 'package:treazure/data/local/registry_database.dart';
import 'package:treazure/data/local/session_storage.dart';
import 'package:treazure/data/sync/sync_engine.dart';
import 'package:treazure/domain/ledger/ledger_rules.dart';
import 'package:treazure/domain/sync/auth_models.dart';
import 'package:treazure/domain/sync/pause_reason.dart';
import 'package:treazure/domain/sync/sync_api.dart';
import 'package:treazure/domain/sync/sync_entity.dart';
import 'package:treazure/domain/sync/sync_models.dart';
import 'package:treazure/ui/pages/auth_page.dart';
import 'package:treazure/ui/pages/conflicts_page.dart';
import 'package:treazure/ui/pages/profile_mine_page.dart';
import 'package:treazure/ui/pages/rejected_rows_page.dart';
import 'package:treazure/ui/pages/sync_center_page.dart';
import 'package:treazure/ui/theme/treazure_theme.dart';
import 'package:treazure/ui/widgets/tactile_components.dart';

class _MemDbManager extends LocalDatabaseManager {
  final Map<String, AppDatabase> _books = {};
  final Map<String, RegistryDatabase> _regs = {};

  @override
  Future<AppDatabase> openBook(
    String userId,
    String bookId, {
    bool readOnly = false,
  }) async {
    return _books.putIfAbsent(
      '$userId/$bookId',
      () => AppDatabase(NativeDatabase.memory()),
    );
  }

  @override
  Future<RegistryDatabase> openRegistry(String userId) async {
    return _regs.putIfAbsent(
      userId,
      () => RegistryDatabase(NativeDatabase.memory()),
    );
  }

  @override
  Future<void> closeBook(String userId, String bookId) async {}

  @override
  Future<void> closeAll() async {
    for (final db in _books.values) {
      await db.close();
    }
    _books.clear();
    for (final reg in _regs.values) {
      await reg.close();
    }
    _regs.clear();
  }
}

class _ControllableSyncApi implements SyncApi {
  int totalNetworkCalls = 0;
  int pushCalls = 0;
  int pullCalls = 0;
  int listSnapshotsCalls = 0;

  Future<PushResponse> Function(String bookId, int epoch, String payload)?
  onPush;
  Future<List<RemoteSnapshot>> Function(String bookId, int epoch)?
  onListSnapshots;
  List<ServerConflict> openConflictsResponse = const [];
  List<RemoteBook> remoteBooksResponse = const [];
  int currentSeq = 1;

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
    totalNetworkCalls++;
    return BookRegistrationResult(
      bookId: bookId,
      epoch: 1,
      currentSeq: currentSeq,
      role: BookRole.owner,
    );
  }

  @override
  Future<List<RemoteBook>> listBooks() async {
    totalNetworkCalls++;
    return remoteBooksResponse;
  }

  @override
  Future<PushResponse> push({
    required String bookId,
    required int epoch,
    required String frozenPayloadJson,
  }) async {
    totalNetworkCalls++;
    pushCalls++;
    if (onPush != null) {
      return onPush!(bookId, epoch, frozenPayloadJson);
    }
    return _acceptAllFromPayload(epoch, frozenPayloadJson);
  }

  PushResponse _acceptAllFromPayload(int epoch, String frozenPayloadJson) {
    final decoded = jsonDecode(frozenPayloadJson) as Map<String, Object?>;
    final changes = (decoded['changes'] as List?) ?? const [];
    final results = <PushRowResult>[];
    for (final raw in changes) {
      final map = raw as Map<String, Object?>;
      final entity = SyncEntity.fromWire(map['table'] as String);
      final id = map['id'] as String;
      final baseVersion = (map['base_version'] as int?) ?? 0;
      currentSeq++;
      results.add(
        PushRowResult(
          entity: entity,
          id: id,
          status: PushRowStatus.accepted,
          version: baseVersion + 1,
          syncSeq: currentSeq,
        ),
      );
    }
    return PushResponse(epoch: epoch, currentSeq: currentSeq, results: results);
  }

  bool rejectPullWhileOffline = false;

  @override
  Future<PullPage> pull({
    required String bookId,
    required int epoch,
    required int cursor,
    int limit = 500,
  }) async {
    totalNetworkCalls++;
    pullCalls++;
    if (rejectPullWhileOffline) {
      throw const SyncApiException(
        code: 'NETWORK_ERROR',
        message: 'network unreachable',
      );
    }
    return PullPage(
      epoch: epoch,
      changes: const [],
      nextCursor: currentSeq > cursor ? currentSeq : cursor,
      highWatermark: currentSeq > cursor ? currentSeq : cursor,
      hasMore: false,
    );
  }

  @override
  Future<List<ServerConflict>> listConflicts({
    required String bookId,
    required int epoch,
    String? status,
    int? changedSinceMs,
  }) async {
    totalNetworkCalls++;
    if (status == 'OPEN') return openConflictsResponse;
    return const [];
  }

  @override
  Future<BookEventPage> listEvents({
    required String bookId,
    required int afterId,
    int limit = 100,
  }) async {
    totalNetworkCalls++;
    return const BookEventPage(events: [], nextId: 0, hasMore: false);
  }

  @override
  Future<List<RemoteSnapshot>> listSnapshots({
    required String bookId,
    required int epoch,
  }) async {
    totalNetworkCalls++;
    listSnapshotsCalls++;
    if (onListSnapshots != null) {
      return onListSnapshots!(bookId, epoch);
    }
    return const [];
  }

  @override
  Future<SnapshotPage> snapshot({
    required String bookId,
    required int epoch,
    String? cursor,
    int limit = 1000,
  }) async {
    totalNetworkCalls++;
    return SnapshotPage(
      epoch: epoch,
      snapshotWatermark: currentSeq,
      rows: const [],
      hasMore: false,
    );
  }

  @override
  Future<ServerSyncState> fetchState(String bookId) async {
    totalNetworkCalls++;
    return ServerSyncState(
      bookId: bookId,
      epoch: 1,
      currentSeq: currentSeq,
      minValidSeq: 1,
      role: BookRole.owner,
      memberCount: 1,
    );
  }

  @override
  Future<ResolveConflictResult> resolveConflict({
    required String bookId,
    required int epoch,
    required ResolveConflictRequest request,
  }) => throw UnimplementedError();

  @override
  Future<RestoreImpact> restoreImpact({
    required String bookId,
    required int epoch,
    required String snapshotId,
  }) => throw UnimplementedError();

  @override
  Future<RestoreResult> restore({
    required String bookId,
    required String restoreRequestId,
    required String snapshotId,
    required int expectedEpoch,
  }) => throw UnimplementedError();

  @override
  Future<SnapshotDownload> downloadSnapshot({
    required String bookId,
    required int epoch,
    required String snapshotId,
  }) => throw UnimplementedError();
}

class _FakeAuthApi implements AuthBookApi {
  int totalCalls = 0;
  int createSnapshotCalls = 0;
  Future<RemoteSnapshot> Function(String bookId, int epoch)? onCreateSnapshot;

  @override
  Future<AuthSession> login({
    required String username,
    required String password,
  }) async {
    totalCalls++;
    return AuthSession(
      userId: 'u-1',
      username: username,
      displayName: '测试用户',
      accessToken: 'acc',
      refreshToken: 'ref',
    );
  }

  @override
  Future<AuthSession> register({
    required String username,
    required String password,
    required String displayName,
  }) async {
    totalCalls++;
    return AuthSession(
      userId: 'u-1',
      username: username,
      displayName: displayName,
      accessToken: 'acc',
      refreshToken: 'ref',
    );
  }

  @override
  Future<void> logout(String? refreshToken) async {
    totalCalls++;
  }

  @override
  Future<void> deleteBook(String bookId) async {
    totalCalls++;
  }

  @override
  Future<void> leaveBook(String bookId) async {
    totalCalls++;
  }

  @override
  Future<void> removeMember({
    required String bookId,
    required String targetUserId,
  }) async {
    totalCalls++;
  }

  @override
  Future<void> revokeInvite({
    required String bookId,
    required String inviteId,
  }) async {
    totalCalls++;
  }

  @override
  Future<AcceptInviteResult> acceptInvite(String code) =>
      throw UnimplementedError();

  @override
  Future<void> acceptTransfer({
    required String bookId,
    required String requestId,
  }) => throw UnimplementedError();

  @override
  Future<void> cancelTransfer({
    required String bookId,
    required String requestId,
  }) => throw UnimplementedError();

  @override
  Future<BookInviteInfo> createInvite(String bookId) =>
      throw UnimplementedError();

  @override
  Future<RemoteSnapshot> createSnapshot({
    required String bookId,
    required int epoch,
  }) async {
    totalCalls++;
    createSnapshotCalls++;
    if (onCreateSnapshot != null) {
      return onCreateSnapshot!(bookId, epoch);
    }
    return const RemoteSnapshot(
      id: 'snap-manual-1',
      triggerType: 'MANUAL',
      status: 'READY',
      createdAtMs: 1766052000000,
      snapshotSeq: 1,
      formatVersion: 1,
      rowCounts: {'accounts': 1, 'transactions': 0},
    );
  }

  @override
  Future<TransferRequestInfo> createTransfer({
    required String bookId,
    required String toUserId,
  }) => throw UnimplementedError();

  @override
  Future<void> declineTransfer({
    required String bookId,
    required String requestId,
  }) => throw UnimplementedError();

  @override
  Future<RemoteSnapshot> uploadSnapshot({
    required String bookId,
    required int epoch,
    required List<int> bytes,
    required String checksumSha256,
  }) => throw UnimplementedError();
}

Future<
  ({
    TreazureController controller,
    _MemDbManager manager,
    _ControllableSyncApi syncApi,
    _FakeAuthApi authApi,
    Directory dir,
    void Function(int deltaMs) advanceClock,
  })
>
_buildEnv({bool loggedIn = false, bool readOnlyBook = false}) async {
  var nowMs = DateTime(2026, 12, 18, 10, 0).millisecondsSinceEpoch;
  final dir = Directory.systemTemp.createTempSync('treazure_profile_sync_');
  final storage = InMemorySessionStorage();
  await storage.save(
    SessionSnapshot(
      deviceId: 'dev-profile-sync',
      auth: loggedIn
          ? const AuthSession(
              userId: 'user-1',
              username: 'xiaohei',
              displayName: '罗小黑',
              accessToken: 'token-a',
              refreshToken: 'token-r',
            )
          : null,
    ),
  );
  final tokenStore = PersistentSyncTokenStore(storage);
  final manager = _MemDbManager();
  final log = LocalStructuredLog(Directory('${dir.path}/logs'));
  final syncApi = _ControllableSyncApi();
  final authApi = _FakeAuthApi();
  final engine = SyncEngine(
    api: syncApi,
    databases: LocalDatabaseProvider(manager),
    openRegistry: manager.openRegistry,
    log: log,
    deviceId: 'dev-profile-sync',
    clock: () => nowMs,
  );
  final controller = TreazureController(
    sessionStorage: storage,
    tokenStore: tokenStore,
    dbManager: manager,
    syncApi: syncApi,
    authBookApi: authApi,
    syncEngine: engine,
    log: log,
    clock: () => nowMs,
    bookFileProvider: (u, b) async => File('${dir.path}/$u-$b.sqlite'),
    previewFileProvider: (u, b) async =>
        File('${dir.path}/$u-$b-preview.sqlite'),
  );
  await controller.initialize(autoSync: false);

  final bookId = await controller.createBook(
    name: '日常手账',
    currency: 'CNY',
    defaultAccountName: '招商银行',
    initialBalanceMinorUnits: 100000,
    autoSync: false,
  );

  if (loggedIn) {
    final db = await manager.openBook(controller.currentUserId, bookId);
    // 将初始骨架置为已同步基线，避免测试中首批把所有种子分类一并推走，
    // 仅让用例里新建的合成账单处于 PENDING 状态。
    await (db.update(db.books)).write(
      const BooksCompanion(
        syncStatus: Value(SyncStatus.synced),
        version: Value(1),
      ),
    );
    await (db.update(db.accounts)).write(
      const AccountsCompanion(
        syncStatus: Value(SyncStatus.synced),
        version: Value(1),
      ),
    );
    await (db.update(db.categories)).write(
      const CategoriesCompanion(
        syncStatus: Value(SyncStatus.synced),
        version: Value(1),
      ),
    );
    await (db.update(db.syncStates)).write(
      SyncStatesCompanion(
        registeredAtMs: Value(nowMs - 60000),
        lastSyncSeq: const Value(1),
        syncEpoch: const Value(1),
        membershipStatus: Value(
          readOnlyBook ? MembershipStatus.removed : MembershipStatus.active,
        ),
      ),
    );
    if (readOnlyBook) {
      final reg = await manager.openRegistry(controller.currentUserId);
      await (reg.update(
        reg.bookRegistry,
      )..where((t) => t.bookId.equals(bookId))).write(
        const BookRegistryCompanion(
          readOnly: Value(true),
          membershipStatus: Value(MembershipStatus.removed),
        ),
      );
      await controller.switchBook(bookId);
    } else {
      syncApi.remoteBooksResponse = [
        RemoteBook(
          bookId: bookId,
          name: '日常手账',
          currency: 'CNY',
          role: BookRole.owner,
          membershipStatus: MembershipStatus.active,
          memberCount: 1,
          epoch: 1,
          currentSeq: 1,
        ),
      ];
      await controller.reloadActiveBook();
    }
    // 清零初始化阶段计数，确保后续断言只计真实用户点击触发的请求。
    syncApi.totalNetworkCalls = 0;
    syncApi.pushCalls = 0;
    syncApi.pullCalls = 0;
    authApi.totalCalls = 0;
  }

  return (
    controller: controller,
    manager: manager,
    syncApi: syncApi,
    authApi: authApi,
    dir: dir,
    advanceClock: (int deltaMs) {
      nowMs += deltaMs;
    },
  );
}

Widget _wrapApp(Widget home) {
  return MaterialApp(
    theme: buildTreazureMaterialTheme(TreazureTheme.light),
    home: home,
  );
}

void main() {
  testWidgets('1) 游客未登录：零联网、可本地记账、登录/注册/连接配置入口清楚且不自动迁移', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildEnv(loggedIn: false));
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    // 游客态可正常本地记账，零网络调用
    await tester.runAsync(() async {
      final acc = env.controller.activeAccounts.first;
      final cat = env.controller
          .topCategoriesForTxType(CategoryTxType.expense)
          .first;
      await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 2800,
        categoryId: cat.id,
        occurredAtMs: DateTime(2026, 12, 18, 9, 30).millisecondsSinceEpoch,
        note: '游客本地咖啡',
      );
    });
    expect(env.controller.activeTransactions.length, 1);
    expect(env.syncApi.totalNetworkCalls, 0);
    expect(env.authApi.totalCalls, 0);

    await tester.pumpWidget(
      _wrapApp(ProfileMinePage(controller: env.controller)),
    );
    await tester.pump();

    expect(find.byKey(const Key('mine_space_card')), findsOneWidget);
    expect(find.text('未开启云同步'), findsOneWidget);
    expect(find.byKey(const Key('mine_guest_login_button')), findsOneWidget);
    expect(find.byKey(const Key('mine_guest_register_button')), findsOneWidget);
    expect(
      find.byKey(const Key('mine_guest_server_config_button')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('mine_sync_now_button')), findsNothing);

    // 点击「登录」直达登录模式
    await tester.tap(find.byKey(const Key('mine_guest_login_button')));
    await tester.pumpAndSettle();
    expect(find.byType(AuthPage), findsOneWidget);
    expect(find.text('登录空间账本'), findsOneWidget);
    expect(env.syncApi.totalNetworkCalls, 0);
    expect(env.authApi.totalCalls, 0);

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();

    // 点击「注册」直达注册模式
    await tester.tap(find.byKey(const Key('mine_guest_register_button')));
    await tester.pumpAndSettle();
    expect(find.byType(AuthPage), findsOneWidget);
    expect(find.text('注册云端账号'), findsOneWidget);
    expect(find.byKey(const Key('auth_display_name_field')), findsOneWidget);

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();

    // 点击「连接配置」直达展开的服务器地址配置
    await tester.tap(find.byKey(const Key('mine_guest_server_config_button')));
    await tester.pumpAndSettle();
    expect(find.byType(AuthPage), findsOneWidget);
    expect(find.byKey(const Key('auth_server_url_field')), findsOneWidget);
    expect(env.syncApi.totalNetworkCalls, 0);
    expect(env.authApi.totalCalls, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('2) 立即同步原地上传中、防双击只发一份请求、普通 busy 不误报上传中，完成后原卡更新', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildEnv(loggedIn: true));
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    await tester.runAsync(() async {
      final acc = env.controller.activeAccounts.first;
      final cat = env.controller
          .topCategoriesForTxType(CategoryTxType.expense)
          .first;
      await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 3500,
        categoryId: cat.id,
        occurredAtMs: DateTime(2026, 12, 18, 9, 45).millisecondsSinceEpoch,
        note: '午间简餐',
      );
    });

    await tester.pumpWidget(
      _wrapApp(ProfileMinePage(controller: env.controller)),
    );
    await tester.pump();

    expect(find.text('还有 1 笔等待上传'), findsOneWidget);

    // 1) 普通 busy（如加载快照）绝不能被当成「上传中」
    final snapCompleter = Completer<List<RemoteSnapshot>>();
    env.syncApi.onListSnapshots = (_, _) => snapCompleter.future;
    final snapFuture = env.controller.loadSnapshots();
    await tester.pump();
    expect(env.controller.busy, isTrue);
    expect(env.controller.isSyncingNow, isFalse);
    expect(
      find.byKey(const Key('mine_sync_in_progress_indicator')),
      findsNothing,
    );
    expect(find.text('正在上传与同步…'), findsNothing);
    snapCompleter.complete(const []);
    await tester.runAsync(() => snapFuture);
    await tester.pump();

    // 2) 真实点击「立即同步」：原地显示上传中、无伪造百分比、双击仅发 1 份请求
    final pushCompleter = (await tester.runAsync(
      () async => Completer<PushResponse>(),
    ))!;
    String? capturedPayload;
    env.syncApi.onPush = (bookId, epoch, payload) {
      capturedPayload = payload;
      return pushCompleter.future;
    };

    await tester.runAsync(
      () => tester.tap(find.byKey(const Key('mine_sync_now_button'))),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const Key('mine_space_card')), findsOneWidget);
    expect(
      find.byKey(const Key('mine_sync_in_progress_indicator')),
      findsOneWidget,
    );
    expect(find.text('正在上传与同步…'), findsOneWidget);
    expect(find.text('上传中…'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);

    // 连续再次点击按钮与并发调用 syncNow，均被拦截，只发一份请求
    await tester.tap(
      find.byKey(const Key('mine_sync_now_button')),
      warnIfMissed: false,
    );
    await tester.pump();
    final duplicateResult = await tester.runAsync(
      () => env.controller.syncNow(),
    );
    expect(duplicateResult, isNull);
    await tester.runAsync(() async {
      for (var ticks = 0; env.syncApi.pushCalls == 0 && ticks < 300; ticks++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    expect(env.syncApi.pushCalls, 1);

    // 完成请求后停留在原卡并更新为已同步
    expect(capturedPayload, isNotNull);
    await tester.runAsync(() async {
      pushCompleter.complete(
        env.syncApi._acceptAllFromPayload(1, capturedPayload!),
      );
      for (var ticks = 0; env.controller.isSyncingNow && ticks < 300; ticks++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pump();

    expect(find.byKey(const Key('mine_space_card')), findsOneWidget);
    expect(
      find.byKey(const Key('mine_sync_in_progress_indicator')),
      findsNothing,
    );
    expect(find.text('✓ 云端已同步'), findsOneWidget);
    expect(find.byKey(const Key('mine_sync_outcome_banner')), findsNothing);
    expect(env.controller.pendingTransactionCount, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('3) 同步结果差异：冲突不自动跳转，原卡提示并仅在主动点「去处理」后进入冲突页', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildEnv(loggedIn: true));
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    late String txId;
    await tester.runAsync(() async {
      final acc = env.controller.activeAccounts.first;
      final cat = env.controller
          .topCategoriesForTxType(CategoryTxType.expense)
          .first;
      txId = await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 6800,
        categoryId: cat.id,
        occurredAtMs: DateTime(2026, 12, 18, 9, 45).millisecondsSinceEpoch,
        note: '家庭晚餐',
      );
      final nowMs = DateTime(2026, 12, 18, 10, 0).millisecondsSinceEpoch;
      env.syncApi.openConflictsResponse = [
        ServerConflict(
          conflictId: 'srv-conf-1',
          entity: SyncEntity.transactions,
          rowId: txId,
          baseVersion: 0,
          serverVersion: 2,
          status: ConflictState.open,
          createdAtMs: nowMs,
          updatedAtMs: nowMs,
          serverRow: {
            'id': txId,
            'amount': 8800,
            'note': '家庭晚餐（云端改价）',
            'version': 2,
            'updated_by_display_name': '小白',
          },
        ),
      ];
      env.syncApi.onPush = (bookId, epoch, payload) async {
        return PushResponse(
          epoch: epoch,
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
                'amount': 8800,
                'note': '家庭晚餐（云端改价）',
                'version': 2,
                'updated_by_display_name': '小白',
              },
            ),
          ],
        );
      };
    });

    await tester.pumpWidget(
      _wrapApp(ProfileMinePage(controller: env.controller)),
    );
    await tester.pump();

    await tester.runAsync(
      () => tester.tap(find.byKey(const Key('mine_sync_now_button'))),
    );
    await tester.runAsync(() async {
      for (var ticks = 0; env.controller.isSyncingNow && ticks < 300; ticks++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pump();

    // 停留在原卡，不自动跳转
    expect(find.byType(ConflictsPage), findsNothing);
    expect(find.byKey(const Key('mine_space_card')), findsOneWidget);
    expect(find.text('有 1 笔待确认冲突'), findsOneWidget);
    expect(
      find.byKey(const Key('mine_sync_handle_conflict_button')),
      findsOneWidget,
    );

    // 只有主动点「去处理」才进入冲突页
    await tester.tap(find.byKey(const Key('mine_sync_handle_conflict_button')));
    await tester.pumpAndSettle();
    expect(find.byType(ConflictsPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('4) 同步结果差异：无法同步（拒收）不自动跳转，主动点「去处理」进入修正页', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildEnv(loggedIn: true));
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    late String txId;
    await tester.runAsync(() async {
      final acc = env.controller.activeAccounts.first;
      final cat = env.controller
          .topCategoriesForTxType(CategoryTxType.expense)
          .first;
      txId = await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 4500,
        categoryId: cat.id,
        occurredAtMs: DateTime(2026, 12, 18, 9, 45).millisecondsSinceEpoch,
        note: '拒收测试账单',
      );
      env.syncApi.onPush = (bookId, epoch, payload) async {
        return PushResponse(
          epoch: epoch,
          currentSeq: 2,
          results: [
            PushRowResult(
              entity: SyncEntity.transactions,
              id: txId,
              status: PushRowStatus.rejected,
              reason: PushRowReason.validationFailed,
              detail: '关联账户校验失败',
            ),
          ],
        );
      };
    });

    await tester.pumpWidget(
      _wrapApp(ProfileMinePage(controller: env.controller)),
    );
    await tester.pump();

    await tester.runAsync(
      () => tester.tap(find.byKey(const Key('mine_sync_now_button'))),
    );
    await tester.runAsync(() async {
      for (var ticks = 0; env.controller.isSyncingNow && ticks < 300; ticks++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pump();

    expect(find.byType(RejectedRowsPage), findsNothing);
    expect(find.byKey(const Key('mine_space_card')), findsOneWidget);
    expect(find.text('有 1 条记录无法同步'), findsOneWidget);
    expect(
      find.byKey(const Key('mine_sync_handle_rejected_button')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('mine_sync_handle_rejected_button')));
    await tester.pumpAndSettle();
    expect(find.byType(RejectedRowsPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('5) 同步结果差异：断网不伪造同步时间或自动重试，主动点「重试」后成功更新原卡', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildEnv(loggedIn: true));
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    await tester.runAsync(() async {
      final acc = env.controller.activeAccounts.first;
      final cat = env.controller
          .topCategoriesForTxType(CategoryTxType.expense)
          .first;
      await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 1900,
        categoryId: cat.id,
        occurredAtMs: DateTime(2026, 12, 18, 9, 45).millisecondsSinceEpoch,
        note: '离线测试账单',
      );
      var failOnce = true;
      env.syncApi.onPush = (bookId, epoch, payload) async {
        if (failOnce) {
          failOnce = false;
          env.syncApi.rejectPullWhileOffline = true;
          throw const SyncApiException(
            code: 'NETWORK_ERROR',
            message: 'network unreachable',
          );
        }
        return env.syncApi._acceptAllFromPayload(epoch, payload);
      };
    });

    await tester.pumpWidget(
      _wrapApp(ProfileMinePage(controller: env.controller)),
    );
    await tester.pump();

    final previousSyncTime = env.controller.currentSyncState?.lastSyncAtMs;
    await tester.runAsync(
      () => tester.tap(find.byKey(const Key('mine_sync_now_button'))),
    );
    await tester.runAsync(() async {
      for (var ticks = 0; env.controller.isSyncingNow && ticks < 300; ticks++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pump();

    expect(env.syncApi.pushCalls, 1);
    expect(find.text('同步未完成 · 网络或服务暂不可达'), findsOneWidget);
    expect(env.controller.currentSyncState?.lastSyncAtMs, previousSyncTime);
    expect(find.byKey(const Key('mine_sync_retry_button')), findsOneWidget);

    // 推进时钟越过退避窗口，用户主动点击「重试」
    env.advanceClock(60000);
    env.syncApi.rejectPullWhileOffline = false;
    await tester.runAsync(
      () => tester.tap(find.byKey(const Key('mine_sync_retry_button'))),
    );
    await tester.runAsync(() async {
      for (var ticks = 0; env.controller.isSyncingNow && ticks < 300; ticks++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pump();

    expect(env.syncApi.pushCalls, 2);
    expect(find.text('✓ 云端已同步'), findsOneWidget);
    expect(find.byKey(const Key('mine_sync_retry_button')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('6) 只读副本保护与 320×568 极窄屏零溢出回归', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // A) 只读副本：禁用同步、零联网、320px 无溢出
    final roEnv = await tester.runAsync(
      () => _buildEnv(loggedIn: true, readOnlyBook: true),
    );
    if (roEnv == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        roEnv.controller.dispose();
        await roEnv.manager.closeAll();
      });
      if (roEnv.dir.existsSync()) roEnv.dir.deleteSync(recursive: true);
    });

    await tester.pumpWidget(
      _wrapApp(ProfileMinePage(controller: roEnv.controller)),
    );
    await tester.pump();

    expect(find.text('只读副本 · 已停止同步'), findsOneWidget);
    expect(find.byKey(const Key('mine_sync_now_button')), findsNothing);
    final res = await tester.runAsync(() => roEnv.controller.syncNow());
    expect(res, isNull);
    expect(roEnv.syncApi.totalNetworkCalls, 0);
    expect(tester.takeException(), isNull);

    // B) 游客态在 320×568 窄屏：登录/注册/连接配置入口清晰且零溢出
    final guestEnv = await tester.runAsync(() => _buildEnv(loggedIn: false));
    if (guestEnv == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        guestEnv.controller.dispose();
        await guestEnv.manager.closeAll();
      });
      if (guestEnv.dir.existsSync()) guestEnv.dir.deleteSync(recursive: true);
    });

    await tester.pumpWidget(
      _wrapApp(ProfileMinePage(controller: guestEnv.controller)),
    );
    await tester.pump();

    expect(find.byKey(const Key('mine_guest_login_button')), findsOneWidget);
    expect(find.byKey(const Key('mine_guest_register_button')), findsOneWidget);
    expect(
      find.byKey(const Key('mine_guest_server_config_button')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('7) F15 空间同步页状态机与我的页对齐：登录过期与网络失败一致且主按钮导流重新登录', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildEnv(loggedIn: true));
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    // A) 网络错误态：SyncCenterPage 与 ProfileMinePage 状态文案一致
    await tester.runAsync(() async {
      final acc = env.controller.activeAccounts.first;
      await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 2500,
        occurredAtMs: DateTime(2026, 12, 18, 9, 45).millisecondsSinceEpoch,
        note: '网络错误测试',
      );
      env.syncApi.rejectPullWhileOffline = true;
      env.syncApi.onPush = (bookId, epoch, payload) async {
        throw const SyncApiException(
          code: 'NETWORK_ERROR',
          message: 'network unreachable',
        );
      };
      await env.controller.syncNow();
    });

    await tester.pumpWidget(
      _wrapApp(SyncCenterPage(controller: env.controller)),
    );
    await tester.pump();

    expect(find.text('同步未完成 · 网络或服务暂不可达'), findsOneWidget);
    expect(find.text('重试同步'), findsOneWidget);

    // B) 登录过期态（authRequired == true）：两页均显示「登录已过期，请重新登录」，主按钮导流 AuthPage(isReauth: true)
    await tester.runAsync(() async {
      env.advanceClock(60000);
      env.syncApi.rejectPullWhileOffline = false;
      env.syncApi.onPush = (bookId, epoch, payload) async {
        throw const SyncApiException(
          code: SyncErrorCode.authRequired,
          message: 'token expired',
          statusCode: 401,
        );
      };
      await env.controller.syncNow();
    });
    expect(env.controller.authRequired, isTrue);

    await tester.pumpWidget(
      _wrapApp(ProfileMinePage(controller: env.controller)),
    );
    await tester.pump();
    expect(find.text('登录已过期，请重新登录'), findsOneWidget);

    await tester.pumpWidget(
      _wrapApp(SyncCenterPage(controller: env.controller)),
    );
    await tester.pump();
    expect(find.text('登录已过期，请重新登录'), findsOneWidget);
    expect(find.text('重新登录'), findsOneWidget);

    await tester.tap(find.byKey(const Key('sync_center_sync_now_button')));
    await tester.pumpAndSettle();
    final authPage = tester.widget<AuthPage>(find.byType(AuthPage));
    expect(authPage.isReauth, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('8) F15 空间同步页指标直达、手动备份 B7 确认与异常脱敏、深色只读态对比度修复', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildEnv(loggedIn: true));
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTreazureMaterialTheme(TreazureTheme.light),
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.of(ctx).push(
                  MaterialPageRoute(
                    builder: (_) => SyncCenterPage(controller: env.controller),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // 返回按钮复用 TreazureBackButton 且中文 Tooltip 为「返回」
    final backBtn = tester.widget<TreazureBackButton>(
      find.byType(TreazureBackButton),
    );
    expect(backBtn.tooltip, '返回');

    // A) 三列指标直达：点击「待确认冲突」进入 ConflictsPage
    await tester.tap(find.byKey(const Key('sync_center_metric_conflicts')));
    await tester.pumpAndSettle();
    expect(find.byType(ConflictsPage), findsOneWidget);
    Navigator.of(tester.element(find.byType(ConflictsPage))).pop();
    await tester.pumpAndSettle();

    // 点击「无法同步」进入 RejectedRowsPage
    await tester.tap(find.byKey(const Key('sync_center_metric_rejected')));
    await tester.pumpAndSettle();
    expect(find.byType(RejectedRowsPage), findsOneWidget);
    Navigator.of(tester.element(find.byType(RejectedRowsPage))).pop();
    await tester.pumpAndSettle();

    // B) 手动备份前弹 B7 说明确认；点取消不触发接口
    await tester.scrollUntilVisible(
      find.byKey(const Key('sync_center_manual_backup_button')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('sync_center_manual_backup_button')));
    await tester.pumpAndSettle();
    expect(find.text('创建云端备份'), findsOneWidget);
    expect(
      find.text('这份备份会保留当前云端的账户、分类和流水，不包含本机尚未上传的修改。'),
      findsOneWidget,
    );
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(env.authApi.createSnapshotCalls, 0);

    // 确认后遇到底层异常：脱敏展示中文提示，绝不透出原始异常字符串
    env.authApi.onCreateSnapshot = (_, _) async {
      throw Exception('RAW_INTERNAL_PG_TIMEOUT_500');
    };
    await tester.tap(find.byKey(const Key('sync_center_manual_backup_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('立即备份'));
    await tester.pumpAndSettle();
    expect(env.authApi.createSnapshotCalls, 1);
    expect(find.text('暂时无法创建备份'), findsOneWidget);
    expect(find.text('创建云端备份失败，请稍后重试'), findsOneWidget);
    expect(find.textContaining('RAW_INTERNAL_PG_TIMEOUT_500'), findsNothing);
    await tester.tap(find.text('知道了'));
    await tester.pumpAndSettle();

    // C) 深色模式 + 只读副本：三列指标标签使用 readOnlyInk（不再误用深色 onAccentInk）
    final roEnv = await tester.runAsync(
      () => _buildEnv(loggedIn: true, readOnlyBook: true),
    );
    if (roEnv == null) fail('roEnv init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        roEnv.controller.dispose();
        await roEnv.manager.closeAll();
      });
      if (roEnv.dir.existsSync()) roEnv.dir.deleteSync(recursive: true);
    });

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTreazureMaterialTheme(TreazureTheme.dark),
        home: SyncCenterPage(controller: roEnv.controller),
      ),
    );
    await tester.pump();

    final pendingLabel = tester.widget<Text>(find.text('待上传'));
    expect(pendingLabel.style?.color, TreazureTheme.dark.readOnlyInk);
    expect(
      pendingLabel.style?.color,
      isNot(TreazureTheme.dark.onAccentInk.withValues(alpha: 0.78)),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('7) F11 同步中心三项指标热区点击直达空间同步、冲突与无法同步页', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildEnv(loggedIn: true));
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    await tester.pumpWidget(
      _wrapApp(ProfileMinePage(controller: env.controller)),
    );
    await tester.pump();

    // 1) 点「待上传」→ SyncCenterPage
    await tester.tap(find.byKey(const Key('mine_metric_pending')));
    await tester.pumpAndSettle();
    expect(find.byType(SyncCenterPage), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ProfileMinePage), findsOneWidget);

    // 2) 点「待确认冲突」→ ConflictsPage
    await tester.tap(find.byKey(const Key('mine_metric_conflicts')));
    await tester.pumpAndSettle();
    expect(find.byType(ConflictsPage), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ProfileMinePage), findsOneWidget);

    // 3) 点「无法同步」→ RejectedRowsPage
    await tester.tap(find.byKey(const Key('mine_metric_rejected')));
    await tester.pumpAndSettle();
    expect(find.byType(RejectedRowsPage), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ProfileMinePage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('8) F11 已登录平铺三组信息架构、个人资料抽屉、主题/隐私切换与退出强确认', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildEnv(loggedIn: true));
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    await tester.pumpWidget(
      _wrapApp(ProfileMinePage(controller: env.controller)),
    );
    await tester.pump();

    // 顶栏身份条展示云账户，点击打开个人资料抽屉（38:4409）
    expect(find.text('罗小黑'), findsOneWidget);
    expect(find.text('云账户'), findsOneWidget);
    await tester.tap(find.byKey(const Key('mine_identity_header')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('mine_profile_sheet')), findsOneWidget);
    expect(find.text('个人资料'), findsOneWidget);
    final nameField = tester.widget<TextField>(
      find.byKey(const Key('mine_profile_display_name_field')),
    );
    expect(nameField.controller?.text, '罗小黑');
    // 无改动时保存按钮禁用（F27 接线后仍可编辑昵称）
    final saveButton = tester.widget<TactileButton>(
      find.byKey(const Key('mine_profile_save_button')),
    );
    expect(saveButton.onPressed, isNull);
    expect(find.text('头像：默认角色'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('mine_profile_sheet')), findsNothing);

    // 三组平铺结构齐全
    expect(find.text('账本与共享'), findsOneWidget);
    expect(find.text('账本管理'), findsOneWidget);
    expect(find.text('分类管理'), findsOneWidget);
    expect(find.text('成员与共享'), findsOneWidget);
    expect(find.text('备份与同步'), findsOneWidget);
    expect(find.text('备份与恢复'), findsOneWidget);
    expect(find.text('账单导出'), findsOneWidget);
    expect(find.text('同步服务器'), findsOneWidget);
    expect(find.text('校准与重置本机同步'), findsOneWidget);
    expect(find.text('导出同步日志'), findsOneWidget);

    // 账单导出弹窗展示 CSV / JSON 双格式
    await tester.tap(find.byKey(const Key('mine_export_row')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('mine_export_sheet')), findsOneWidget);
    expect(find.byKey(const Key('mine_export_csv_option')), findsOneWidget);
    expect(find.byKey(const Key('mine_export_json_option')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    // 同步服务器弹窗校验非法 URL
    await tester.tap(find.byKey(const Key('mine_server_row')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('mine_server_sheet')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('mine_server_url_field')),
      'abc',
    );
    await tester.tap(find.byKey(const Key('mine_test_server_button')));
    await tester.pumpAndSettle();
    expect(find.text('请输入包含有效协议与主机的服务器地址'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const Key('mine_logout_row')),
      200,
    );
    await tester.pumpAndSettle();
    expect(find.text('隐私与账号'), findsOneWidget);
    expect(find.byKey(const Key('mine_theme_row')), findsOneWidget);
    expect(find.byKey(const Key('mine_privacy_switch')), findsOneWidget);
    expect(find.byKey(const Key('mine_logout_row')), findsOneWidget);

    // 外观主题切换抽屉
    await tester.tap(find.byKey(const Key('mine_theme_row')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('mine_theme_sheet')), findsOneWidget);
    await tester.tap(find.text('夜手账'));
    await tester.pumpAndSettle();
    expect(env.controller.themeMode, ThemeMode.dark);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    // 默认隐藏金额开关
    expect(env.controller.privacyMasked, isFalse);
    await tester.tap(find.byKey(const Key('mine_privacy_switch')));
    await tester.pumpAndSettle();
    expect(env.controller.privacyMasked, isTrue);

    // 退出账号强确认：取消保持登录，确认后切回未登录态
    await tester.tap(find.byKey(const Key('mine_logout_row')));
    await tester.pumpAndSettle();
    expect(find.text('退出当前账号？'), findsOneWidget);
    await tester.tap(find.text('先不操作'));
    await tester.pumpAndSettle();
    expect(env.controller.isGuest, isFalse);

    await tester.tap(find.byKey(const Key('mine_logout_row')));
    await tester.pumpAndSettle();
    await tester.runAsync(() => tester.tap(find.text('确认退出')));
    await tester.pumpAndSettle();
    expect(env.controller.isGuest, isTrue);
    await tester.drag(find.byType(ListView), const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(find.text('未登录'), findsOneWidget);
    expect(find.text('本地账户'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('9) F11 游客态在「隐私与账号」组显式展示主题切换入口并可切换外观', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildEnv(loggedIn: false));
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    await tester.pumpWidget(
      _wrapApp(ProfileMinePage(controller: env.controller)),
    );
    await tester.pump();

    await tester.scrollUntilVisible(
      find.byKey(const Key('mine_theme_row')),
      200,
    );
    await tester.pumpAndSettle();
    expect(find.text('手账外观主题'), findsOneWidget);
    await tester.tap(find.byKey(const Key('mine_theme_row')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('mine_theme_sheet')), findsOneWidget);
    await tester.tap(find.text('夜手账'));
    await tester.pumpAndSettle();
    expect(env.controller.themeMode, ThemeMode.dark);
    expect(env.syncApi.totalNetworkCalls, 0);
    expect(env.authApi.totalCalls, 0);
    expect(tester.takeException(), isNull);
  });
}
