import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:treazure/app/treazure_controller.dart';
import 'package:treazure/core/logging/structured_log.dart';
import 'package:treazure/data/local/app_database.dart';
import 'package:treazure/data/local/connection/connection_manager.dart';
import 'package:treazure/data/local/daos/sync_dao.dart';
import 'package:treazure/data/local/registry_database.dart';
import 'package:treazure/data/local/session_storage.dart';
import 'package:treazure/data/sync/sync_engine.dart';
import 'package:treazure/domain/ledger/ledger_rules.dart';
import 'package:treazure/domain/sync/app_terminology.dart';
import 'package:treazure/domain/sync/auth_models.dart';
import 'package:treazure/domain/sync/pause_reason.dart';
import 'package:treazure/domain/sync/sync_api.dart';
import 'package:treazure/domain/sync/sync_entity.dart';
import 'package:treazure/domain/sync/sync_models.dart';
import 'package:treazure/ui/pages/conflicts_page.dart';
import 'package:treazure/ui/pages/epoch_align_wizard_page.dart';
import 'package:treazure/ui/pages/rejected_rows_page.dart';
import 'package:treazure/ui/pages/snapshots_page.dart';
import 'package:treazure/ui/pages/sync_reset_page.dart';
import 'package:treazure/ui/theme/treazure_theme.dart';
import 'package:treazure/ui/widgets/money_widgets.dart';
import 'package:treazure/ui/widgets/tactile_components.dart';

class _IsolatedFileDbManager extends LocalDatabaseManager {
  _IsolatedFileDbManager(this.dir);

  final Directory dir;
  final Map<String, AppDatabase> _books = {};
  final Map<String, RegistryDatabase> _regs = {};

  File fileFor(String userId, String bookId) =>
      File('${dir.path}/treazure_${userId}__b_$bookId.sqlite');

  @override
  Future<AppDatabase> openBook(
    String userId,
    String bookId, {
    bool readOnly = false,
  }) async {
    final key = '$userId/$bookId/${readOnly ? 'ro' : 'rw'}';
    final existing = _books[key];
    if (existing != null) return existing;
    final db = AppDatabase(NativeDatabase(fileFor(userId, bookId)));
    _books[key] = db;
    return db;
  }

  @override
  Future<RegistryDatabase> openRegistry(String userId) async {
    return _regs.putIfAbsent(
      userId,
      () => RegistryDatabase(
        NativeDatabase(File('${dir.path}/treazure_${userId}_registry.sqlite')),
      ),
    );
  }

  @override
  Future<void> closeBook(String userId, String bookId) async {
    final keys = _books.keys
        .where((k) => k.startsWith('$userId/$bookId/'))
        .toList();
    for (final k in keys) {
      await _books.remove(k)?.close();
    }
  }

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

class _FakeSyncApi implements SyncApi {
  int restoreCalls = 0;
  int pullCalls = 0;
  int pushCalls = 0;
  List<RemoteSnapshot> snapshots = [];
  List<RemoteRow> snapshotRows = [];
  String snapshotDocJson = '{}';
  Object? fetchStateError;

  @override
  Future<ServerSyncState> fetchState(String bookId) async {
    if (fetchStateError != null) throw fetchStateError!;
    return ServerSyncState(
      bookId: bookId,
      epoch: 2,
      currentSeq: 12,
      minValidSeq: 0,
      role: 'OWNER',
      memberCount: 2,
      lastEpochChange: const EpochChange(
        reason: 'RESTORE',
        changedByDisplayName: '小满',
        changedAtMs: 1734300000000,
      ),
    );
  }

  @override
  Future<BookRegistrationResult> registerBook({
    required String bookId,
    required String name,
    required String currency,
    String? icon,
    int? sortOrder,
    int? createdAtMs,
    int? updatedAtMs,
  }) async => BookRegistrationResult(
    bookId: bookId,
    epoch: 1,
    currentSeq: 1,
    role: 'OWNER',
  );

  @override
  Future<List<RemoteBook>> listBooks() async => const [];

  @override
  Future<PushResponse> push({
    required String bookId,
    required int epoch,
    required String frozenPayloadJson,
  }) async {
    pushCalls++;
    return PushResponse(epoch: epoch, currentSeq: 12, results: const []);
  }

  @override
  Future<PullPage> pull({
    required String bookId,
    required int epoch,
    required int cursor,
    int limit = 500,
  }) async {
    pullCalls++;
    return PullPage(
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
  }) async => SnapshotPage(
    epoch: epoch,
    snapshotWatermark: 12,
    rows: snapshotRows,
    hasMore: false,
  );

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
  }) async => const BookEventPage(events: [], nextId: 0, hasMore: false);

  @override
  Future<ResolveConflictResult> resolveConflict({
    required String bookId,
    required int epoch,
    required ResolveConflictRequest request,
  }) async => ResolveConflictResult(
    conflictId: request.conflictId,
    status: ConflictState.resolved,
    resolution: request.resolution,
    resolvedAtMs: 1734300100000,
    resolvedByName: '罗小黑',
    newVersion: request.expectedServerVersion + 1,
  );

  @override
  Future<RestoreImpact> restoreImpact({
    required String bookId,
    required int epoch,
    required String snapshotId,
  }) async => RestoreImpact(
    snapshotId: snapshotId,
    snapshotSeq: 8,
    currentSeq: 12,
    willDisappearCount: 4,
    willRevertCount: 2,
    willResurrectCount: 1,
    willDisappearByMember: const [
      RestoreImpactMember(userId: 'u1', displayName: '罗小黑', count: 4),
      RestoreImpactMember(userId: 'u2', displayName: '小满', count: 3),
    ],
  );

  @override
  Future<RestoreResult> restore({
    required String bookId,
    required String restoreRequestId,
    required String snapshotId,
    required int expectedEpoch,
  }) async {
    restoreCalls++;
    return RestoreResult(
      newEpoch: expectedEpoch + 1,
      restoredSeq: 8,
      guardSnapshotId: 'guard-auto-1',
      discardedRows: 4,
    );
  }

  @override
  Future<List<RemoteSnapshot>> listSnapshots({
    required String bookId,
    required int epoch,
  }) async => snapshots;

  @override
  Future<SnapshotDownload> downloadSnapshot({
    required String bookId,
    required int epoch,
    required String snapshotId,
  }) async {
    final bytes = utf8.encode(snapshotDocJson);
    final digest = await Sha256().hash(bytes);
    final sha = [
      for (final b in digest.bytes) b.toRadixString(16).padLeft(2, '0'),
    ].join();
    return SnapshotDownload(
      bytes: Stream.value(bytes),
      checksumSha256: sha,
      formatVersion: 1,
    );
  }
}

class _FakeAuthApi implements AuthBookApi {
  @override
  Future<AcceptInviteResult> acceptInvite(String code) =>
      throw UnimplementedError();
  @override
  Future<void> acceptTransfer({
    required String bookId,
    required String requestId,
  }) async {}
  @override
  Future<void> cancelTransfer({
    required String bookId,
    required String requestId,
  }) async {}
  @override
  Future<BookInviteInfo> createInvite(String bookId) =>
      throw UnimplementedError();
  @override
  Future<RemoteSnapshot> createSnapshot({
    required String bookId,
    required int epoch,
  }) => throw UnimplementedError();
  @override
  Future<TransferRequestInfo> createTransfer({
    required String bookId,
    required String toUserId,
  }) => throw UnimplementedError();
  @override
  Future<void> declineTransfer({
    required String bookId,
    required String requestId,
  }) async {}
  @override
  Future<void> deleteBook(String bookId) async {}
  @override
  Future<void> leaveBook(String bookId) async {}
  @override
  Future<AuthSession> login({
    required String username,
    required String password,
  }) => throw UnimplementedError();
  @override
  Future<void> logout(String? refreshToken) async {}
  @override
  Future<AuthSession> register({
    required String username,
    required String password,
    required String displayName,
  }) => throw UnimplementedError();
  @override
  Future<void> removeMember({
    required String bookId,
    required String targetUserId,
  }) async {}
  @override
  Future<void> revokeInvite({
    required String bookId,
    required String inviteId,
  }) async {}
  @override
  Future<RemoteSnapshot> uploadSnapshot({
    required String bookId,
    required int epoch,
    required List<int> bytes,
    required String checksumSha256,
  }) => throw UnimplementedError();
}

Future<({
  TreazureController controller,
  _IsolatedFileDbManager manager,
  _FakeSyncApi syncApi,
  Directory dir,
})> _buildFixture(WidgetTester tester, {bool loggedIn = true}) async {
  final dir = Directory.systemTemp.createTempSync('treazure_p15_19_');
  final storage = InMemorySessionStorage(
    SessionSnapshot(
      deviceId: 'dev-p15-19',
      auth: loggedIn
          ? const AuthSession(
              userId: 'user-luo',
              username: 'luoxiaohei',
              displayName: '罗小黑',
              accessToken: 'tok',
              refreshToken: 'ref',
            )
          : null,
    ),
  );
  final tokenStore = PersistentSyncTokenStore(storage);
  final manager = _IsolatedFileDbManager(dir);
  final syncApi = _FakeSyncApi();
  final log = LocalStructuredLog(Directory('${dir.path}/logs'));
  final engine = SyncEngine(
    api: syncApi,
    databases: LocalDatabaseProvider(manager),
    openRegistry: manager.openRegistry,
    log: log,
    deviceId: 'dev-p15-19',
    previewFileProvider: (u, b) async =>
        File('${dir.path}/preview_${u}_$b.sqlite'),
  );
  final controller = TreazureController(
    sessionStorage: storage,
    tokenStore: tokenStore,
    dbManager: manager,
    syncApi: syncApi,
    authBookApi: _FakeAuthApi(),
    syncEngine: engine,
    log: log,
    bookFileProvider: (u, b) async => manager.fileFor(u, b),
    previewFileProvider: (u, b) async =>
        File('${dir.path}/preview_${u}_$b.sqlite'),
    previewExecutorProvider: (file) => NativeDatabase(
      file,
      setup: (db) => db.execute('PRAGMA query_only = ON;'),
    ),
  );
  await tester.runAsync(() async {
    await controller.initialize(autoSync: false);
    await controller.createBook(
      name: '小黑手账',
      currency: 'CNY',
      defaultAccountName: '微信钱包',
      initialBalanceMinorUnits: 100000,
      autoSync: false,
    );
  });
  return (controller: controller, manager: manager, syncApi: syncApi, dir: dir);
}

Widget _wrapPage(Widget child) {
  return MaterialApp(
    theme: buildTreazureMaterialTheme(TreazureTheme.light),
    home: child,
  );
}

/// 构造含 N 笔流水的快照文档 JSON（账户币种 CNY）。
String _snapshotDocWithTxs({
  required String bookId,
  required String accId,
  required int txCount,
}) {
  return jsonEncode({
    'format_version': 1,
    'book_id': bookId,
    'epoch': 1,
    'snapshot_seq': 8,
    'tables': {
      'books': [
        {
          'id': bookId,
          'version': 1,
          'name': '小黑手账',
          'currency': 'CNY',
          'sort_order': 0,
          'is_deleted': false,
          'created_at': '2026-12-16T00:00:00Z',
          'updated_at': '2026-12-16T00:00:00Z',
        },
      ],
      'accounts': [
        {
          'id': accId,
          'book_id': bookId,
          'version': 1,
          'name': '微信钱包',
          'account_type': 'DEBIT',
          'currency': 'CNY',
          'initial_balance': 100000,
          'include_in_net': true,
          'sort_order': 0,
          'is_deleted': false,
          'created_at': '2026-12-16T00:00:00Z',
          'updated_at': '2026-12-16T00:00:00Z',
        },
      ],
      'categories': const [],
      'transactions': [
        for (var i = 0; i < txCount; i++)
          {
            'id': 'tx-p-$i',
            'book_id': bookId,
            'account_id': accId,
            'tx_type': i.isEven ? 1 : 2,
            'amount': 1234 + i,
            'occurred_at': '2026-01-02T00:00:00Z',
            'note': '预览账单 $i',
            'is_deleted': false,
            'created_at': '2026-01-02T00:00:00Z',
            'updated_at': '2026-01-02T00:00:00Z',
          },
      ],
    },
  });
}

void _assertZeroForbiddenTerms(WidgetTester tester) {
  final texts = tester.widgetList<Text>(find.byType(Text));
  for (final widget in texts) {
    final value = widget.data ?? widget.textSpan?.toPlainText() ?? '';
    if (value.isEmpty) continue;
    expect(
      containsForbiddenTechnicalTerm(value),
      isFalse,
      reason: 'UI 中出现了禁止透出的技术术语：$value',
    );
  }
}

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  int maxRounds = 30,
}) async {
  for (var i = 0; i < maxRounds; i++) {
    await tester.pump(const Duration(milliseconds: 40));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 40));
    if (condition()) break;
  }
  await tester.pump(const Duration(milliseconds: 200));
}

void main() {
  testWidgets('15 云端快照只读预览：对比表、还原影响展示且取消不触发还原', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final env = await _buildFixture(tester);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });
    });

    final bookId = env.controller.activeBookId!;
    final accId = env.controller.activeAccounts.first.id;
    const snap = RemoteSnapshot(
      id: 'snap-auto-1',
      triggerType: 'DAILY_AUTO',
      status: 'READY',
      createdAtMs: 1734300000000,
      snapshotSeq: 8,
      formatVersion: 1,
      rowCounts: {'accounts': 1, 'transactions': 0},
    );
    env.syncApi.snapshots = const [snap];
    env.syncApi.snapshotDocJson = jsonEncode({
      'format_version': 1,
      'book_id': bookId,
      'epoch': 1,
      'snapshot_seq': 8,
      'tables': {
        'books': [
          {
            'id': bookId,
            'version': 1,
            'name': '小黑手账',
            'currency': 'CNY',
            'sort_order': 0,
            'is_deleted': false,
            'created_at': '2026-12-16T00:00:00Z',
            'updated_at': '2026-12-16T00:00:00Z',
          },
        ],
        'accounts': [
          {
            'id': accId,
            'book_id': bookId,
            'version': 1,
            'name': '微信钱包',
            'account_type': 'DEBIT',
            'currency': 'CNY',
            'initial_balance': 100000,
            'include_in_net': true,
            'sort_order': 0,
            'is_deleted': false,
            'created_at': '2026-12-16T00:00:00Z',
            'updated_at': '2026-12-16T00:00:00Z',
          },
        ],
        'categories': const [],
        'transactions': const [],
      },
    });

    await tester.runAsync(() => env.controller.startRestorePreview(snap.id));
    await tester.pumpWidget(
      _wrapPage(
        SnapshotPreviewPage(controller: env.controller, snapshot: snap),
      ),
    );
    await _pumpUntil(
      tester,
      () => find.text('4 笔').evaluate().isNotEmpty,
    );

    expect(find.text('云端快照'), findsOneWidget);
    expect(find.text('只读预览'), findsOneWidget);
    expect(find.text('本机与快照对比'), findsOneWidget);
    expect(find.text('还原影响'), findsOneWidget);
    expect(find.text('4 笔'), findsOneWidget);
    expect(find.byKey(const Key('preview_continue_restore_button')), findsOneWidget);
    _assertZeroForbiddenTerms(tester);

    // 点继续还原弹出强二次确认，取消时不执行 restore
    await tester.ensureVisible(
      find.byKey(const Key('preview_continue_restore_button')),
    );
    await tester.tap(find.byKey(const Key('preview_continue_restore_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('确认还原并覆盖云端账本？'), findsOneWidget);
    await tester.tap(find.text('返回继续只读预览'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(env.syncApi.restoreCalls, 0);
  });

  testWidgets('16 冲突与合并：分段切换、双列对比与合计金额提示', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final env = await _buildFixture(tester);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });
    });

    final bookId = env.controller.activeBookId!;
    final accId = env.controller.activeAccounts.first.id;
    await tester.runAsync(() async {
      final db = await env.manager.openBook('user-luo', bookId);
      await db.into(db.syncConflicts).insert(
        SyncConflictsCompanion.insert(
          id: 'ticket-16',
          serverConflictId: const Value('sc-16'),
          entity: 'transactions',
          rowId: 'tx-16',
          kind: ConflictKind.versionMismatch,
          state: ConflictState.open,
          baseVersion: 1,
          serverVersion: const Value(2),
          localRowJson: jsonEncode({
            'account_id': accId,
            'amount': 2800,
            'note': '牛肉面',
          }),
          serverRowJson: Value(
            jsonEncode({
              'account_id': accId,
              'amount': 3200,
              'note': '牛肉面，加蛋',
            }),
          ),
          diffFieldsJson: Value(jsonEncode(['amount', 'note'])),
          remoteActorName: const Value('小满'),
          remoteUpdatedAtMs: const Value(1734300000000),
          openedAtMs: 1734300000000,
          serverUpdatedAtMs: 1734300000000,
        ),
      );
      await env.controller.reloadActiveBook();
    });

    await tester.pumpWidget(_wrapPage(ConflictsPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('冲突与合并'), findsOneWidget);
    expect(find.text('待确认 (1)'), findsOneWidget);
    expect(find.text('合并记录 (0)'), findsOneWidget);
    expect(find.text('我的版本'), findsOneWidget);
    expect(find.text('云端版本'), findsOneWidget);
    expect(find.textContaining('¥ 60.00'), findsOneWidget);
    expect(find.text('合并后仍可核对'), findsOneWidget);
    _assertZeroForbiddenTerms(tester);

    // 切到合并记录空态
    await tester.tap(find.text('合并记录 (0)'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('近 90 天暂无历史合并记录'), findsOneWidget);
  });

  testWidgets('17 重新连接账本：展示三列未上传统计且放弃需强确认', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final env = await _buildFixture(tester);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });
    });

    final bookId = env.controller.activeBookId!;
    final accId = env.controller.activeAccounts.first.id;
    await tester.runAsync(() async {
      await env.controller.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 3500,
        occurredAtMs: 1734300000000,
        note: '离线晚餐',
      );
      final db = await env.manager.openBook('user-luo', bookId);
      await SyncDao(db).pause(PauseReason.epochMismatch);
      await env.controller.reloadActiveBook();
    });

    await tester.pumpWidget(
      _wrapPage(EpochAlignWizardPage(controller: env.controller)),
    );
    await _pumpUntil(
      tester,
      () => find.text('本机尚未上传的改动').evaluate().isNotEmpty,
    );

    expect(find.text('重新连接账本'), findsOneWidget);
    expect(find.text('导出并同步最新账本'), findsOneWidget);
    expect(find.text('仅带入离线新建账单'), findsOneWidget);
    expect(find.text('离线新建 1 笔'), findsOneWidget);
    _assertZeroForbiddenTerms(tester);

    // 滚动到放弃按钮并点击弹出强确认，点「先不操作」取消后保留未上传账单
    await tester.scrollUntilVisible(
      find.byKey(const Key('align_discard_button')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('align_discard_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('确认放弃本机未同步的修改？'), findsOneWidget);
    expect(find.text('先不操作'), findsOneWidget);
    await tester.tap(find.text('先不操作'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(env.controller.activeTransactions.length, 1);
  });

  testWidgets('18 无法同步的账单：同屏内联修正并恢复待上传状态', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final env = await _buildFixture(tester, loggedIn: false);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });
    });

    final bookId = env.controller.activeBookId!;
    late String txId;
    await tester.runAsync(() async {
      final deletedAccId = await env.controller.createAccount(
        name: '交通卡',
        accountType: 'DEBIT',
        currency: 'CNY',
        initialBalance: 0,
      );
      txId = await env.controller.createTransaction(
        accountId: deletedAccId,
        txType: TxType.expense,
        amount: 600,
        occurredAtMs: 1734300000000,
        note: '地铁通勤',
      );
      await env.controller.softDeleteAccount(deletedAccId);
      final db = await env.manager.openBook(env.controller.currentUserId, bookId);
      await (db.update(db.transactions)..where((t) => t.id.equals(txId))).write(
        const TransactionsCompanion(syncStatus: Value(SyncStatus.rejected)),
      );
      await env.controller.reloadActiveBook();
    });

    await tester.pumpWidget(
      _wrapPage(RejectedRowsPage(controller: env.controller)),
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('无法同步的账单'), findsOneWidget);
    expect(find.text('1 笔待修正'), findsOneWidget);
    expect(find.textContaining('原账户「交通卡」已删除'), findsOneWidget);
    expect(find.text('修正这笔账单'), findsOneWidget);
    _assertZeroForbiddenTerms(tester);

    await tester.ensureVisible(
      find.byKey(const Key('rejected_fix_save_button')),
    );
    await tester.tap(find.byKey(const Key('rejected_fix_save_button')));
    await _pumpUntil(
      tester,
      () => env.controller.rejectedTransactions.isEmpty,
    );

    expect(env.controller.rejectedTransactions, isEmpty);
    final fixed = env.controller.activeTransactions
        .where((t) => t.id == txId)
        .single;
    expect(fixed.syncStatus, SyncStatus.pending);
    expect(fixed.amount, 600);
  });

  testWidgets('19 校准与重置：统计胶囊、清空需强确认、只读副本禁用重置', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final env = await _buildFixture(tester);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });
    });

    await tester.pumpWidget(_wrapPage(SyncResetPage(controller: env.controller)));
    await _pumpUntil(
      tester,
      () => find.textContaining('笔未上传改动').evaluate().isNotEmpty,
    );

    expect(find.text('校准与重置'), findsOneWidget);
    expect(find.text('仅限本机的「小黑手账」'), findsOneWidget);
    expect(find.text('校准本机同步进度'), findsOneWidget);
    expect(find.text('清空本机缓存并重新下载'), findsOneWidget);
    _assertZeroForbiddenTerms(tester);

    // 滚动到清空按钮并触发强确认，点「先不操作」取消后不执行重拉
    await tester.scrollUntilVisible(
      find.byKey(const Key('reset_hard_clear_button')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('reset_hard_clear_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('确认清空本机未上传修改？'), findsOneWidget);
    expect(find.text('先不操作'), findsOneWidget);
    await tester.tap(find.text('先不操作'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(env.syncApi.pullCalls, 0);

    // 切为只读副本后严禁展示重置入口
    await tester.runAsync(() async {
      final bookId = env.controller.activeBookId!;
      final reg = await env.manager.openRegistry('user-luo');
      await (reg.update(reg.bookRegistry)
            ..where((t) => t.bookId.equals(bookId)))
          .write(const BookRegistryCompanion(readOnly: Value(true)));
      await env.controller.initialize(autoSync: false);
    });
    await tester.pumpWidget(_wrapPage(SyncResetPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('只读副本已停止同步，不提供重置功能'), findsOneWidget);
    expect(find.byKey(const Key('reset_hard_clear_button')), findsNothing);
  });

  testWidgets('17-F18 重连对齐向导：缺失分类支持重选有效分类或未分类并成功带入，金额按原账户币种格式化', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final env = await _buildFixture(tester);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });
    });

    final bookId = env.controller.activeBookId!;
    late String usdAccId;
    late String keptCatId;
    late String deletedCatId;
    late String txPickCatId;
    late String txPickUncatId;

    await tester.runAsync(() async {
      usdAccId = await env.controller.createAccount(
        name: '美元旅行卡',
        accountType: 'DEBIT',
        currency: 'USD',
        initialBalance: 0,
      );
      keptCatId = await env.controller.createCategory(
        name: '保留餐饮',
        txType: CategoryTxType.expense,
        icon: 'utensils',
      );
      deletedCatId = await env.controller.createCategory(
        name: '临时被删分类',
        txType: CategoryTxType.expense,
        icon: 'utensils',
      );
      txPickCatId = await env.controller.createTransaction(
        accountId: usdAccId,
        categoryId: deletedCatId,
        txType: TxType.expense,
        amount: 2500,
        occurredAtMs: 1734300000000,
        note: '离线美元午餐',
      );
      txPickUncatId = await env.controller.createTransaction(
        accountId: usdAccId,
        categoryId: deletedCatId,
        txType: TxType.expense,
        amount: 1200,
        occurredAtMs: 1734303600000,
        note: '离线咖啡',
      );
      await env.controller.softDeleteCategory(deletedCatId);

      // 服务端新纪元快照：仅含账本、美元账户与保留分类（不包含已删分类）
      env.syncApi.snapshotRows = [
        RemoteRow(
          entity: SyncEntity.books,
          id: bookId,
          version: 1,
          fields: const {
            'name': '小黑手账',
            'currency': 'CNY',
            'sort_order': 0,
            'is_deleted': false,
            'created_at': '2026-12-13T00:00:00Z',
            'updated_at': '2026-12-13T00:00:00Z',
          },
        ),
        RemoteRow(
          entity: SyncEntity.accounts,
          id: usdAccId,
          version: 1,
          fields: {
            'book_id': bookId,
            'name': '美元旅行卡',
            'account_type': 'DEBIT',
            'currency': 'USD',
            'initial_balance': 0,
            'include_in_net': true,
            'sort_order': 0,
            'is_deleted': false,
            'created_at': '2026-12-13T00:00:00Z',
            'updated_at': '2026-12-13T00:00:00Z',
          },
        ),
        RemoteRow(
          entity: SyncEntity.categories,
          id: keptCatId,
          version: 1,
          fields: {
            'book_id': bookId,
            'parent_id': null,
            'name': '保留餐饮',
            'tx_type': CategoryTxType.expense,
            'icon': 'utensils',
            'color_hex': '#9EE093',
            'sort_order': 0,
            'is_deleted': false,
            'created_at': '2026-12-13T00:00:00Z',
            'updated_at': '2026-12-13T00:00:00Z',
          },
        ),
      ];

      final db = await env.manager.openBook('user-luo', bookId);
      await SyncDao(db).pause(PauseReason.epochMismatch);
      await env.controller.reloadActiveBook();
    });

    await tester.pumpWidget(
      _wrapPage(EpochAlignWizardPage(controller: env.controller)),
    );
    await _pumpUntil(
      tester,
      () => find.byKey(Key('align_remap_category_$txPickCatId')).evaluate().isNotEmpty,
    );

    // 复用 TreazureBackButton 且中文 Tooltip 为「返回」
    final backBtn = tester.widget<TreazureBackButton>(
      find.byType(TreazureBackButton),
    );
    expect(backBtn.tooltip, '返回');

    // 金额按原账户币种（USD）格式化而非账本 CNY
    final moneyWidgets = tester.widgetList<MoneyText>(find.byType(MoneyText));
    expect(
      moneyWidgets.any((m) => m.minorUnits == 2500 && m.currency == 'USD'),
      isTrue,
    );
    expect(moneyWidgets.every((m) => m.currency == 'USD'), isTrue);
    expect(find.text('原关联分类已不存在，请重选分类：'), findsNWidgets(2));
    _assertZeroForbiddenTerms(tester);

    // 第一笔：重选为有效分类「保留餐饮」
    await tester.scrollUntilVisible(
      find.byKey(Key('align_remap_category_$txPickCatId')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    await tester.tap(find.byKey(Key('align_remap_category_$txPickCatId')));
    await tester.pumpAndSettle();
    expect(find.text('未分类'), findsOneWidget);
    expect(find.text('保留餐饮'), findsOneWidget);
    await tester.ensureVisible(find.text('保留餐饮'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保留餐饮'));
    await tester.pumpAndSettle();

    // 第二笔：重选为「未分类」
    await tester.scrollUntilVisible(
      find.byKey(Key('align_remap_category_$txPickUncatId')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    await tester.tap(find.byKey(Key('align_remap_category_$txPickUncatId')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('未分类'));
    await tester.pumpAndSettle();

    // 执行「仅带入选中新建并同步」应全部成功带入
    await tester.scrollUntilVisible(
      find.byKey(const Key('align_keep_new_only_button')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('align_keep_new_only_button')));
    await _pumpUntil(
      tester,
      () => env.controller.currentSyncState?.pauseReason == null,
    );

    final carried = env.controller.activeTransactions;
    expect(carried.length, 2);
    final lunch = carried.firstWhere((t) => t.note == '离线美元午餐');
    final coffee = carried.firstWhere((t) => t.note == '离线咖啡');
    expect(lunch.categoryId, keptCatId);
    expect(coffee.categoryId, isNull);
  });

  testWidgets('17-F18 重连对齐向导：无可用账户时展示引导提示且非 API 异常脱敏', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final env = await _buildFixture(tester);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });
    });

    final bookId = env.controller.activeBookId!;
    late String txId;
    await tester.runAsync(() async {
      final accId = env.controller.activeAccounts.first.id;
      txId = await env.controller.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 9900,
        occurredAtMs: 1734300000000,
        note: '无账户场景账单',
      );
      // 软删全部账户以模拟 activeAccs.isEmpty
      for (final a in env.controller.activeAccounts.toList()) {
        await env.controller.softDeleteAccount(a.id);
      }
      env.syncApi.fetchStateError = StateError('INTERNAL_DB_LEAK_XYZ');
      final db = await env.manager.openBook('user-luo', bookId);
      await SyncDao(db).pause(PauseReason.epochMismatch);
      await env.controller.reloadActiveBook();
    });

    await tester.pumpWidget(
      _wrapPage(EpochAlignWizardPage(controller: env.controller)),
    );
    await _pumpUntil(
      tester,
      () => find.byKey(Key('align_no_active_accounts_hint_$txId')).evaluate().isNotEmpty,
    );

    expect(
      find.byKey(Key('align_no_active_accounts_hint_$txId')),
      findsOneWidget,
    );
    expect(find.textContaining('当前账本暂无可用账户'), findsOneWidget);

    // 触发对齐并验证底层非 SyncApiException 错误已脱敏
    await tester.scrollUntilVisible(
      find.byKey(const Key('align_export_and_sync_button')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('align_export_and_sync_button')));
    await _pumpUntil(
      tester,
      () => find.text('重新连接账本失败，本机数据已安全保留，请稍后重试').evaluate().isNotEmpty,
    );

    expect(find.text('重新连接账本失败，本机数据已安全保留，请稍后重试'), findsOneWidget);
    expect(find.textContaining('INTERNAL_DB_LEAK_XYZ'), findsNothing);
    _assertZeroForbiddenTerms(tester);
  });

  testWidgets('F16 快照预览：开启隐私掩码后金额全部脱敏，不泄露明文金额', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final env = await _buildFixture(tester);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });
    });

    final bookId = env.controller.activeBookId!;
    final accId = env.controller.activeAccounts.first.id;
    const snap = RemoteSnapshot(
      id: 'snap-mask-1',
      triggerType: 'DAILY_AUTO',
      status: 'READY',
      createdAtMs: 1734300000000,
      snapshotSeq: 8,
      formatVersion: 1,
      rowCounts: {'accounts': 1, 'transactions': 2},
    );
    env.syncApi.snapshots = const [snap];
    env.syncApi.snapshotDocJson = _snapshotDocWithTxs(
      bookId: bookId,
      accId: accId,
      txCount: 2,
    );

    await tester.runAsync(() async {
      await env.controller.togglePrivacyMasked();
      await env.controller.startRestorePreview(snap.id);
    });
    expect(env.controller.privacyMasked, isTrue);

    await tester.pumpWidget(
      _wrapPage(
        SnapshotPreviewPage(controller: env.controller, snapshot: snap),
      ),
    );
    await _pumpUntil(
      tester,
      () => find.text('备份中的流水（共 2 笔）').evaluate().isNotEmpty,
    );

    // 账户余额与流水金额全部脱敏，页面不出现明文货币金额
    expect(find.text('****'), findsWidgets);
    expect(find.textContaining('¥'), findsNothing);
    _assertZeroForbiddenTerms(tester);
  });

  testWidgets('F16 快照预览：超 50 笔流水截断展示并提示总笔数', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final env = await _buildFixture(tester);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });
    });

    final bookId = env.controller.activeBookId!;
    final accId = env.controller.activeAccounts.first.id;
    const snap = RemoteSnapshot(
      id: 'snap-trunc-1',
      triggerType: 'DAILY_AUTO',
      status: 'READY',
      createdAtMs: 1734300000000,
      snapshotSeq: 8,
      formatVersion: 1,
      rowCounts: {'accounts': 1, 'transactions': 51},
    );
    env.syncApi.snapshots = const [snap];
    env.syncApi.snapshotDocJson = _snapshotDocWithTxs(
      bookId: bookId,
      accId: accId,
      txCount: 51,
    );

    await tester.runAsync(() => env.controller.startRestorePreview(snap.id));
    await tester.pumpWidget(
      _wrapPage(
        SnapshotPreviewPage(controller: env.controller, snapshot: snap),
      ),
    );
    await _pumpUntil(
      tester,
      () => find.text('备份中的流水（共 51 笔）').evaluate().isNotEmpty,
    );
    expect(find.text('备份中的流水（共 51 笔）'), findsOneWidget);

    // 滑到底部出现截断提示，且只预览前 50 笔
    await tester.scrollUntilVisible(
      find.byKey(const Key('snapshot_preview_truncation_hint')),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    expect(
      find.text('仅预览前 50 笔，共 51 笔'),
      findsOneWidget,
      reason: '超 50 笔时底部应提示截断',
    );
    _assertZeroForbiddenTerms(tester);
  });

  testWidgets('F17 冲突 GONE 重建：先弹确认弹窗，取消不重建，确认后处理中禁用', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final env = await _buildFixture(tester);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });
    });

    final bookId = env.controller.activeBookId!;
    final accId = env.controller.activeAccounts.first.id;
    late String txId;
    await tester.runAsync(() async {
      txId = await env.controller.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 1500,
        occurredAtMs: 1734300000000,
        note: 'GONE 午餐',
      );
      final db = await env.manager.openBook('user-luo', bookId);
      await db.into(db.syncConflicts).insert(
        SyncConflictsCompanion.insert(
          id: 'ticket-gone-1',
          serverConflictId: const Value('sc-gone-1'),
          entity: 'transactions',
          rowId: txId,
          kind: ConflictKind.gone,
          state: ConflictState.open,
          baseVersion: 1,
          serverVersion: const Value(2),
          localRowJson: jsonEncode({
            'account_id': accId,
            'amount': 1500,
            'note': 'GONE 午餐',
          }),
          openedAtMs: 1734300000000,
          serverUpdatedAtMs: 1734300000000,
        ),
      );
      await env.controller.reloadActiveBook();
    });

    await tester.pumpWidget(_wrapPage(ConflictsPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('待确认 (1)'), findsOneWidget);

    final recreateFinder = find.byKey(
      const Key('conflict_recreate_ticket-gone-1'),
    );
    await tester.scrollUntilVisible(
      recreateFinder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();

    // 1) 点重建先弹强确认；取消后工单保留、账单不动
    await tester.tap(recreateFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('将这条修改重建为新账单？'), findsOneWidget);
    await tester.tap(find.text('先不操作'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('待确认 (1)'), findsOneWidget);
    expect(env.controller.activeTransactions, hasLength(1));

    // 2) 再次点击并确认：重建为微任务级同步完成，确认后按钮要么已移除、
    //    要么处于禁用态（_resolvingTicketId 锁），用户无法再次触发重建。
    await tester.tap(recreateFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.text('确认重建为新账单'));
    await tester.pump();
    if (recreateFinder.evaluate().isNotEmpty) {
      expect(
        tester.widget<TactileButton>(recreateFinder).onPressed,
        isNull,
        reason: '重建处理中按钮应禁用防连点',
      );
    }
    await tester.pump(const Duration(milliseconds: 120));

    // 3) 工单关闭，原行重建为新账单（仅执行一次，不重复）
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(env.controller.openConflicts, isEmpty);
    expect(env.controller.activeTransactions, hasLength(1));
    expect(env.controller.activeTransactions.single.id, isNot(txId));
    _assertZeroForbiddenTerms(tester);
  });

  testWidgets('F19 无法同步转账：转入账户已删时提供重选下拉，重选后可保存', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final env = await _buildFixture(tester, loggedIn: false);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });
    });

    final bookId = env.controller.activeBookId!;
    late String fromAccId;
    late String toAccId;
    late String txId;
    await tester.runAsync(() async {
      fromAccId = await env.controller.createAccount(
        name: '支付宝',
        accountType: 'DEBIT',
        currency: 'CNY',
        initialBalance: 0,
      );
      toAccId = await env.controller.createAccount(
        name: '银行卡',
        accountType: 'DEBIT',
        currency: 'CNY',
        initialBalance: 0,
      );
      txId = await env.controller.createTransaction(
        accountId: fromAccId,
        txType: TxType.transfer,
        amount: 5000,
        occurredAtMs: 1734300000000,
        toAccountId: toAccId,
        note: '转账到银行卡',
      );
      await env.controller.softDeleteAccount(toAccId);
      final db = await env.manager.openBook(
        env.controller.currentUserId,
        bookId,
      );
      await (db.update(db.transactions)
            ..where((t) => t.id.equals(txId)))
          .write(const TransactionsCompanion(syncStatus: Value(SyncStatus.rejected)));
      await env.controller.reloadActiveBook();
    });

    await tester.pumpWidget(
      _wrapPage(RejectedRowsPage(controller: env.controller)),
    );
    await tester.pump(const Duration(milliseconds: 250));

    // 转入账户已删：展示重选下拉框且未预选
    expect(find.text('重新选择转入账户'), findsOneWidget);
    expect(
      find.text('请选择'),
      findsOneWidget,
      reason: '转入账户下拉应处于未选择状态',
    );

    // 打开下拉并选择转出账户作为新转入账户
    await tester.ensureVisible(
      find.byKey(const Key('rejected_fix_to_account_dropdown')),
    );
    await tester.pump();
    await tester.tap(find.text('请选择'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('选择转入账户'), findsOneWidget);
    // 可选转入账户 = 除转出账户（支付宝）外的有效账户（微信钱包）
    await tester.tap(find.text('微信钱包 (CNY)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // 保存修改并重新同步
    await tester.ensureVisible(
      find.byKey(const Key('rejected_fix_save_button')),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('rejected_fix_save_button')));
    await _pumpUntil(
      tester,
      () => env.controller.rejectedTransactions.isEmpty,
    );

    expect(env.controller.rejectedTransactions, isEmpty);
    final fixed = env.controller.activeTransactions
        .where((t) => t.id == txId)
        .single;
    expect(fixed.syncStatus, SyncStatus.pending);
    final wechatAccId = env.controller.activeAccounts
        .firstWhere((a) => a.name == '微信钱包')
        .id;
    expect(fixed.toAccountId, wechatAccId);
    _assertZeroForbiddenTerms(tester);
  });

  testWidgets('F20 校准与重置：页面打开期间切为只读副本即时切换只读提示态', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final env = await _buildFixture(tester);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });
    });

    // 不重新 pumpWidget，验证同一页面实例响应式刷新
    await tester.pumpWidget(_wrapPage(SyncResetPage(controller: env.controller)));
    await _pumpUntil(
      tester,
      () => find.textContaining('笔未上传改动').evaluate().isNotEmpty,
    );
    expect(find.byKey(const Key('reset_hard_clear_button')), findsOneWidget);

    await tester.runAsync(() async {
      final bookId = env.controller.activeBookId!;
      final reg = await env.manager.openRegistry('user-luo');
      await (reg.update(reg.bookRegistry)
            ..where((t) => t.bookId.equals(bookId)))
          .write(const BookRegistryCompanion(readOnly: Value(true)));
      await env.controller.initialize(autoSync: false);
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('只读副本已停止同步，不提供重置功能'), findsOneWidget);
    expect(find.byKey(const Key('reset_hard_clear_button')), findsNothing);
    expect(find.byKey(const Key('reset_safe_calibration_button')), findsNothing);
    _assertZeroForbiddenTerms(tester);
  });
}
