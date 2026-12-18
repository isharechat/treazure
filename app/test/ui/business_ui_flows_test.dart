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
import 'package:treazure/ui/pages/accounts_page.dart';
import 'package:treazure/ui/pages/book_members_page.dart';
import 'package:treazure/ui/pages/categories_page.dart';
import 'package:treazure/ui/pages/conflicts_page.dart';
import 'package:treazure/ui/pages/epoch_align_wizard_page.dart';
import 'package:treazure/ui/pages/main_shell_page.dart';
import 'package:treazure/ui/pages/rejected_rows_page.dart';
import 'package:treazure/ui/pages/snapshots_page.dart';
import 'package:treazure/ui/pages/sync_reset_page.dart';
import 'package:treazure/ui/pages/transaction_editor_page.dart';
import 'package:treazure/ui/theme/treazure_theme.dart';
import 'package:treazure/ui/widgets/money_widgets.dart';

class _TestFileDbManager extends LocalDatabaseManager {
  _TestFileDbManager(this.dir);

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

class _UiFakeSyncApi implements SyncApi {
  int serverEpoch = 2;
  bool throwConflictSetChangedOnce = false;
  int resolveCallCount = 0;
  List<ServerConflict> serverConflicts = [];
  List<RemoteSnapshot> serverSnapshots = [];
  List<RemoteRow> snapshotRows = [];
  String snapshotDocJson = '{}';

  @override
  Future<ServerSyncState> fetchState(String bookId) async => ServerSyncState(
    bookId: bookId,
    epoch: serverEpoch,
    currentSeq: 10,
    minValidSeq: 0,
    role: 'OWNER',
    memberCount: 2,
    lastEpochChange: const EpochChange(
      reason: 'RESTORE',
      changedByDisplayName: '小林',
      changedAtMs: 1734000000000,
    ),
  );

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
  }) async => PushResponse(epoch: epoch, currentSeq: 10, results: const []);

  @override
  Future<PullPage> pull({
    required String bookId,
    required int epoch,
    required int cursor,
    int limit = 500,
  }) async => PullPage(
    epoch: epoch,
    changes: const [],
    nextCursor: cursor,
    highWatermark: cursor,
    hasMore: false,
  );

  @override
  Future<SnapshotPage> snapshot({
    required String bookId,
    required int epoch,
    String? cursor,
    int limit = 1000,
  }) async => SnapshotPage(
    epoch: epoch,
    snapshotWatermark: 10,
    rows: snapshotRows,
    hasMore: false,
  );

  @override
  Future<List<ServerConflict>> listConflicts({
    required String bookId,
    required int epoch,
    String? status,
    int? changedSinceMs,
  }) async => serverConflicts;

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
  }) async {
    resolveCallCount++;
    if (throwConflictSetChangedOnce) {
      throwConflictSetChangedOnce = false;
      throw const SyncApiException(
        code: SyncErrorCode.conflictSetChanged,
        message: 'conflict changed',
        statusCode: 409,
      );
    }
    serverConflicts = [];
    return ResolveConflictResult(
      conflictId: request.conflictId,
      status: ConflictState.resolved,
      resolution: request.resolution,
      resolvedAtMs: 1734000050000,
      resolvedByName: '我',
      newVersion: request.expectedServerVersion + 1,
    );
  }

  @override
  Future<RestoreImpact> restoreImpact({
    required String bookId,
    required int epoch,
    required String snapshotId,
  }) async => RestoreImpact(
    snapshotId: snapshotId,
    snapshotSeq: 3,
    currentSeq: 10,
    willDisappearCount: 2,
    willRevertCount: 1,
    willResurrectCount: 0,
    willDisappearByMember: const [
      RestoreImpactMember(userId: 'u2', displayName: '阿杰', count: 2),
    ],
  );

  @override
  Future<RestoreResult> restore({
    required String bookId,
    required String restoreRequestId,
    required String snapshotId,
    required int expectedEpoch,
  }) async => RestoreResult(
    newEpoch: expectedEpoch + 1,
    restoredSeq: 3,
    guardSnapshotId: 'guard-1',
    discardedRows: 2,
  );

  @override
  Future<List<RemoteSnapshot>> listSnapshots({
    required String bookId,
    required int epoch,
  }) async => serverSnapshots;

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

class _UiFakeAuthApi implements AuthBookApi {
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
  _TestFileDbManager manager,
  _UiFakeSyncApi syncApi,
  Directory dir,
})> _buildTestEnv({bool loggedIn = true}) async {
  final dir = await Directory.systemTemp.createTemp('treazure_ui_');
  final storage = InMemorySessionStorage(
    SessionSnapshot(
      deviceId: 'dev-ui',
      auth: loggedIn
          ? const AuthSession(
              userId: 'user-me',
              username: 'me',
              displayName: '我',
              accessToken: 'tok',
              refreshToken: 'ref',
            )
          : null,
    ),
  );
  final tokenStore = PersistentSyncTokenStore(storage);
  final manager = _TestFileDbManager(dir);
  final syncApi = _UiFakeSyncApi();
  final authApi = _UiFakeAuthApi();
  final log = LocalStructuredLog(Directory('${dir.path}/logs'));
  final engine = SyncEngine(
    api: syncApi,
    databases: LocalDatabaseProvider(manager),
    openRegistry: manager.openRegistry,
    log: log,
    deviceId: 'dev-ui',
    previewFileProvider: (u, b) async =>
        File('${dir.path}/preview_${u}_$b.sqlite'),
  );
  final controller = TreazureController(
    sessionStorage: storage,
    tokenStore: tokenStore,
    dbManager: manager,
    syncApi: syncApi,
    authBookApi: authApi,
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
  await controller.initialize(autoSync: false);
  return (controller: controller, manager: manager, syncApi: syncApi, dir: dir);
}

Widget _wrapApp(Widget child) {
  return MaterialApp(
    theme: buildTreazureMaterialTheme(TreazureTheme.light),
    home: child,
  );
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
  int maxRounds = 25,
}) async {
  for (var i = 0; i < maxRounds; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    if (condition()) break;
  }
  await tester.pump(const Duration(milliseconds: 350));
}

void main() {
  testWidgets('1. 记一笔整数键盘校验与落库，更新余额并展示归属昵称', (tester) async {
    final env = await tester.runAsync(() => _buildTestEnv(loggedIn: false));
    if (env == null) fail('env init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    await tester.runAsync(() async {
      await env.controller.createBook(
        name: '我的日常账本',
        currency: 'CNY',
        defaultAccountName: '招行卡',
        initialBalanceMinorUnits: 50000,
      );
    });

    await tester.pumpWidget(_wrapApp(MainShellPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 300));
    _assertZeroForbiddenTerms(tester);

    // 点击底部中间「记一笔」打开记账页
    await tester.tap(find.byKey(const Key('nav_record_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(TransactionEditorPage), findsOneWidget);

    // 通过自定义键盘输入 12.34 → 1234 最小单位
    for (final key in ['1', '2', '.', '3', '4']) {
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('tx_amount_keypad')),
          matching: find.text(key),
        ),
      );
      await tester.pump();
    }
    await tester.ensureVisible(find.byKey(const Key('tx_note_field')));
    await tester.enterText(find.byKey(const Key('tx_note_field')), '午饭咖啡');
    await tester.pump();

    await tester.tap(find.byKey(const Key('tx_save_button')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      env.controller.activeTransactions.any(
        (t) => t.amount == 1234 && t.note == '午饭咖啡',
      ),
      isTrue,
    );
    final accId = env.controller.activeAccounts.first.id;
    expect(env.controller.accountBalances[accId], 50000 - 1234);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('2. EDITOR 成员账户/分类/成员管理入口全部置灰并展示原因说明', (tester) async {
    final env = await tester.runAsync(() => _buildTestEnv(loggedIn: true));
    if (env == null) fail('env init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    late String bookId;
    await tester.runAsync(() async {
      bookId = await env.controller.createBook(
        name: '合租账本',
        currency: 'CNY',
        defaultAccountName: '公共钱包',
        autoSync: false,
      );
      final db = await env.manager.openBook('user-me', bookId);
      await SyncDao(db).updateMembershipCache(
        role: BookRole.editor,
        membershipStatus: MembershipStatus.active,
      );
      final reg = await env.manager.openRegistry('user-me');
      await (reg.update(
        reg.bookRegistry,
      )..where((t) => t.bookId.equals(bookId))).write(
        const BookRegistryCompanion(role: Value(BookRole.editor)),
      );
      await env.controller.initialize(autoSync: false);
    });

    // AccountsPage 置灰
    await tester.pumpWidget(_wrapApp(AccountsPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text(kOwnerOnlyReasonText), findsOneWidget);
    _assertZeroForbiddenTerms(tester);

    // CategoriesPage 置灰
    await tester.pumpWidget(_wrapApp(CategoriesPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text(kOwnerOnlyReasonText), findsOneWidget);
    _assertZeroForbiddenTerms(tester);

    // BookMembersPage 7 项所有者控制置灰
    await tester.pumpWidget(_wrapApp(BookMembersPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('只有账本所有者可以'), findsNWidgets(7));
    _assertZeroForbiddenTerms(tester);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('3. 冲突并排 Diff、409 冲突集变化刷新重确认（不自动重试）与两个都保留', (tester) async {
    final env = await tester.runAsync(() => _buildTestEnv(loggedIn: true));
    if (env == null) fail('env init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    late String bookId;
    late String txId;
    const serverConflictId = 'sc-1';
    const localTicketId = 'lt-1';
    await tester.runAsync(() async {
      bookId = await env.controller.createBook(
        name: '共享冲突账本',
        currency: 'CNY',
        defaultAccountName: '储蓄卡',
        autoSync: false,
      );
      final accId = env.controller.activeAccounts.first.id;
      txId = await env.controller.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 2500,
        occurredAtMs: 1734000000000,
        note: '我的备注',
      );

      final serverRow = {
        'id': txId,
        'book_id': bookId,
        'account_id': accId,
        'tx_type': TxType.expense,
        'amount': 3800,
        'occurred_at': '2026-12-13T00:00:00Z',
        'note': '阿杰修改的备注',
        'is_deleted': false,
        'created_at': '2026-12-13T00:00:00Z',
        'updated_at': '2026-12-13T01:00:00Z',
        'version': 2,
      };
      env.syncApi.serverConflicts = [
        ServerConflict(
          conflictId: serverConflictId,
          entity: SyncEntity.transactions,
          rowId: txId,
          baseVersion: 1,
          serverVersion: 2,
          status: ConflictState.open,
          serverRow: serverRow,
          incomingFields: const {'amount': 2500, 'note': '我的备注'},
          pusherUserId: 'user-me',
          pusherDisplayName: '我',
          createdAtMs: 1734000000000,
          updatedAtMs: 1734000010000,
        ),
      ];
      env.syncApi.throwConflictSetChangedOnce = true;

      final db = await env.manager.openBook('user-me', bookId);
      await db.into(db.syncConflicts).insert(
        SyncConflictsCompanion.insert(
          id: localTicketId,
          serverConflictId: const Value(serverConflictId),
          entity: 'transactions',
          rowId: txId,
          kind: ConflictKind.versionMismatch,
          state: ConflictState.open,
          baseVersion: 1,
          serverVersion: const Value(2),
          localRowJson: jsonEncode({'amount': 2500, 'note': '我的备注'}),
          serverRowJson: Value(jsonEncode(serverRow)),
          diffFieldsJson: Value(jsonEncode(['amount', 'note'])),
          remoteActorName: const Value('阿杰'),
          remoteUpdatedAtMs: const Value(1734000010000),
          openedAtMs: 1734000010000,
          serverUpdatedAtMs: 1734000010000,
        ),
      );
      await env.controller.reloadActiveBook();
    });

    await tester.pumpWidget(_wrapApp(ConflictsPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.textContaining('对方版本（阿杰）'), findsOneWidget);
    expect(find.text('¥ 25.00'), findsOneWidget);
    expect(find.text('¥ 38.00'), findsOneWidget);
    _assertZeroForbiddenTerms(tester);

    // 1) 点「采用我的」命中 409 CONFLICT_SET_CHANGED → 提示刷新重确认且不自动重试
    final keepMineFinder = find.byKey(
      const Key('conflict_keep_mine_$localTicketId'),
    );
    await tester.ensureVisible(keepMineFinder);
    await tester.pump();
    await tester.tap(keepMineFinder);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('确认覆盖'), findsOneWidget);
    await tester.tap(find.text('确认覆盖'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump(const Duration(milliseconds: 250));

    expect(env.syncApi.resolveCallCount, 1);
    expect(find.textContaining('这笔账单刚刚又被其他成员修改了'), findsOneWidget);

    // 2) 点「两个都保留（变两笔）」→ 明确提示变成两笔账单并重建另一条
    final keepBothFinder = find.byKey(
      const Key('conflict_keep_both_$localTicketId'),
    );
    await tester.scrollUntilVisible(
      keepBothFinder,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    await tester.tap(keepBothFinder);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('账本里会变成两笔账单'), findsOneWidget);
    await tester.tap(find.text('确认保留两笔账单'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump(const Duration(milliseconds: 300));

    expect(env.controller.openConflicts, isEmpty);
    expect(env.controller.activeTransactions, hasLength(2));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('4. 只读副本独立权限卡、禁用记账并严格隐藏校准与重置入口', (tester) async {
    final env = await tester.runAsync(() => _buildTestEnv(loggedIn: true));
    if (env == null) fail('env init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    await tester.runAsync(() async {
      final bookId = await env.controller.createBook(
        name: '家庭账本',
        currency: 'CNY',
        autoSync: false,
      );
      final reg = await env.manager.openRegistry('user-me');
      await (reg.update(
        reg.bookRegistry,
      )..where((t) => t.bookId.equals(bookId))).write(
        const BookRegistryCompanion(
          readOnly: Value(true),
          membershipStatus: Value(MembershipStatus.removed),
          removedByName: Value('小林'),
          removedAtMs: Value(1734000000000),
        ),
      );
      final db = await env.manager.openBook('user-me', bookId);
      await SyncDao(db).markMembershipTerminal(
        reason: PauseReason.memberRemoved,
        membershipStatus: MembershipStatus.removed,
      );
      await env.controller.initialize(autoSync: false);
    });

    await tester.pumpWidget(_wrapApp(MainShellPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byKey(const Key('readonly_permission_banner')), findsOneWidget);
    expect(find.textContaining('你已被 小林 移出「家庭账本」'), findsOneWidget);
    _assertZeroForbiddenTerms(tester);

    // 切到同步 Tab：只读副本严格隐藏「校准进度与重置本机同步」与云端备份还原入口
    await tester.tap(find.byKey(const Key('ledger_profile_button')));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byKey(const Key('sync_center_reset_card')), findsNothing);
    expect(find.byKey(const Key('sync_center_snapshots_tile')), findsNothing);
    _assertZeroForbiddenTerms(tester);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('5. 409 三选一向导与快照只读预览奶油黄横幅（取消无损返回）', (tester) async {
    final env = await tester.runAsync(() => _buildTestEnv(loggedIn: true));
    if (env == null) fail('env init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    late String bookId;
    late String accId;
    await tester.runAsync(() async {
      bookId = await env.controller.createBook(
        name: '旅行共享账本',
        currency: 'CNY',
        defaultAccountName: '旅行基金',
        autoSync: false,
      );
      accId = env.controller.activeAccounts.first.id;
      await env.controller.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 8800,
        occurredAtMs: 1734000000000,
        note: '离线新建机票',
      );
      final db = await env.manager.openBook('user-me', bookId);
      await SyncDao(db).pause(PauseReason.epochMismatch);

      env.syncApi.snapshotRows = [
        RemoteRow(
          entity: SyncEntity.books,
          id: bookId,
          version: 1,
          fields: const {
            'name': '旅行共享账本',
            'currency': 'CNY',
            'sort_order': 0,
            'is_deleted': false,
            'created_at': '2026-12-13T00:00:00Z',
            'updated_at': '2026-12-13T00:00:00Z',
          },
        ),
        RemoteRow(
          entity: SyncEntity.accounts,
          id: accId,
          version: 1,
          fields: {
            'book_id': bookId,
            'name': '旅行基金',
            'account_type': 'DEBIT',
            'currency': 'CNY',
            'initial_balance': 0,
            'include_in_net': true,
            'sort_order': 0,
            'is_deleted': false,
            'created_at': '2026-12-13T00:00:00Z',
            'updated_at': '2026-12-13T00:00:00Z',
          },
        ),
      ];
      env.syncApi.serverSnapshots = [
        const RemoteSnapshot(
          id: 'snap-guard-1',
          triggerType: 'PRE_RESTORE_GUARD',
          status: 'READY',
          createdAtMs: 1734000000000,
          snapshotSeq: 3,
          formatVersion: 1,
          rowCounts: {'accounts': 1, 'transactions': 0},
        ),
      ];
      env.syncApi.snapshotDocJson = jsonEncode({
        'format_version': 1,
        'book_id': bookId,
        'epoch': 2,
        'snapshot_seq': 3,
        'tables': {
          'books': [
            {
              'id': bookId,
              'version': 1,
              'name': '旅行共享账本',
              'currency': 'CNY',
              'sort_order': 0,
              'is_deleted': false,
              'created_at': '2026-12-13T00:00:00Z',
              'updated_at': '2026-12-13T00:00:00Z',
            },
          ],
          'accounts': [
            {
              'id': accId,
              'book_id': bookId,
              'version': 1,
              'name': '旅行基金（备份态）',
              'account_type': 'DEBIT',
              'currency': 'CNY',
              'initial_balance': 100000,
              'include_in_net': true,
              'sort_order': 0,
              'is_deleted': false,
              'created_at': '2026-12-13T00:00:00Z',
              'updated_at': '2026-12-13T00:00:00Z',
            },
          ],
          'categories': const [],
          'transactions': const [],
        },
      });
      await env.controller.reloadActiveBook();
    });

    // A) 409 三选一向导
    await tester.pumpWidget(_wrapApp(MainShellPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byKey(const Key('global_epoch_align_banner')), findsOneWidget);
    _assertZeroForbiddenTerms(tester);

    await tester.pumpWidget(
      _wrapApp(EpochAlignWizardPage(controller: env.controller)),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('离线新建 1 笔'), findsOneWidget);
    expect(find.byKey(const Key('align_export_and_sync_button')), findsOneWidget);
    _assertZeroForbiddenTerms(tester);

    await tester.ensureVisible(
      find.byKey(const Key('align_keep_new_only_button')),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('align_keep_new_only_button')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump(const Duration(milliseconds: 250));
    expect(env.controller.currentSyncState?.pauseReason, isNull);
    expect(env.controller.activeTransactions.single.note, '离线新建机票');

    // B) 快照只读预览横幅（取消即无损返回）
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(_wrapApp(SnapshotsPage(controller: env.controller)));
    await tester.runAsync(() => env.controller.loadSnapshots());
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('还原前自动备份'), findsOneWidget);
    _assertZeroForbiddenTerms(tester);

    await tester.tap(find.byKey(const Key('snapshot_preview_btn_snap-guard-1')));
    await _pumpUntil(
      tester,
      () => find.byKey(const Key('preview_readonly_banner')).evaluate().isNotEmpty,
    );

    expect(find.byKey(const Key('preview_readonly_banner')), findsOneWidget);
    expect(find.textContaining('只读）· 不改动本机账本'), findsOneWidget);
    expect(find.text('旅行基金（备份态）'), findsOneWidget);
    _assertZeroForbiddenTerms(tester);

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('preview_readonly_banner')),
        matching: find.text('取消还原'),
      ),
    );
    await _pumpUntil(
      tester,
      () => env.controller.currentSyncState?.pauseReason == null && !env.controller.busy,
    );
    expect(env.controller.currentSyncState?.pauseReason, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('6. 13 位多币种长数字窄屏换行不截断 + 重置/无法同步页零技术术语回归', (tester) async {
    final env = await tester.runAsync(() => _buildTestEnv(loggedIn: true));
    if (env == null) fail('env init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    await tester.runAsync(() async {
      await env.controller.createBook(
        name: '边界测试账本',
        currency: 'CNY',
        autoSync: false,
      );
    });

    // 窄屏 360px 渲染 13 位极限长数字
    await tester.pumpWidget(
      _wrapApp(
        Scaffold(
          body: SizedBox(
            width: 320,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                MoneyText(
                  minorUnits: 9999999999999,
                  currency: 'CNY',
                  size: MoneySize.xl,
                ),
                MoneyText(
                  minorUnits: 9999999999999,
                  currency: 'JPY',
                  size: MoneySize.lg,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);

    // 扫描 SyncResetPage 与 RejectedRowsPage 零术语
    await tester.pumpWidget(_wrapApp(SyncResetPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 200));
    _assertZeroForbiddenTerms(tester);

    await tester.pumpWidget(_wrapApp(RejectedRowsPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 200));
    _assertZeroForbiddenTerms(tester);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
