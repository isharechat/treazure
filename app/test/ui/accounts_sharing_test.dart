import 'dart:io';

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
import 'package:treazure/domain/ledger/shared_assets.dart';
import 'package:treazure/domain/sync/app_terminology.dart';
import 'package:treazure/domain/sync/auth_models.dart';
import 'package:treazure/domain/sync/pause_reason.dart';
import 'package:treazure/domain/sync/sync_api.dart';
import 'package:treazure/domain/sync/sync_models.dart';
import 'package:treazure/ui/pages/account_editor_page.dart';
import 'package:treazure/ui/pages/accounts_page.dart';
import 'package:treazure/ui/pages/main_shell_page.dart';
import 'package:treazure/ui/pages/profile_mine_page.dart';
import 'package:treazure/ui/theme/treazure_theme.dart';

import 'package:treazure/ui/widgets/money_widgets.dart';

Finder _money(int amount, [String currency = 'CNY']) => find.byWidgetPredicate(
  (w) => w is MoneyText && w.minorUnits == amount && w.currency == currency,
);

class _AssetsNoopSyncApi implements SyncApi {
  @override
  Future<SnapshotDownload> downloadSnapshot({
    required String bookId,
    required int epoch,
    required String snapshotId,
  }) => throw UnimplementedError();

  @override
  Future<ServerSyncState> fetchState(String bookId) =>
      throw UnimplementedError();

  @override
  Future<List<RemoteBook>> listBooks() async => const [];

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
  Future<List<RemoteSnapshot>> listSnapshots({
    required String bookId,
    required int epoch,
  }) async => const [];

  @override
  Future<PullPage> pull({
    required String bookId,
    required int epoch,
    required int cursor,
    int limit = 500,
  }) => throw UnimplementedError();

  @override
  Future<PushResponse> push({
    required String bookId,
    required int epoch,
    required String frozenPayloadJson,
  }) => throw UnimplementedError();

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
    currentSeq: 0,
    role: BookRole.owner,
  );

  @override
  Future<ResolveConflictResult> resolveConflict({
    required String bookId,
    required int epoch,
    required ResolveConflictRequest request,
  }) => throw UnimplementedError();

  @override
  Future<RestoreResult> restore({
    required String bookId,
    required String restoreRequestId,
    required String snapshotId,
    required int expectedEpoch,
  }) => throw UnimplementedError();

  @override
  Future<RestoreImpact> restoreImpact({
    required String bookId,
    required int epoch,
    required String snapshotId,
  }) => throw UnimplementedError();

  @override
  Future<SnapshotPage> snapshot({
    required String bookId,
    required int epoch,
    String? cursor,
    int limit = 1000,
  }) => throw UnimplementedError();
}

class _AssetsNoopAuthApi implements AuthBookApi {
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

class _AssetsMemDbManager extends LocalDatabaseManager {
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
  Future<void> closeBook(String userId, String bookId) async {
    final db = _books.remove('$userId/$bookId');
    await db?.close();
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

Future<
  ({TreazureController controller, _AssetsMemDbManager manager, Directory dir})
>
_buildEnv({bool loggedIn = false}) async {
  final dir = Directory.systemTemp.createTempSync('treazure_assets_test_');
  final storage = InMemorySessionStorage();
  await storage.save(
    SessionSnapshot(
      deviceId: 'dev-assets-test',
      auth: loggedIn
          ? const AuthSession(
              userId: 'user-self',
              username: 'self',
              displayName: '我',
              accessToken: 'tok',
              refreshToken: 'ref',
            )
          : null,
    ),
  );
  final tokenStore = PersistentSyncTokenStore(storage);
  final manager = _AssetsMemDbManager();
  final log = LocalStructuredLog(Directory('${dir.path}/logs'));
  final syncApi = _AssetsNoopSyncApi();
  final engine = SyncEngine(
    api: syncApi,
    databases: LocalDatabaseProvider(manager),
    openRegistry: manager.openRegistry,
    log: log,
    deviceId: 'dev-assets-test',
  );
  final controller = TreazureController(
    sessionStorage: storage,
    tokenStore: tokenStore,
    dbManager: manager,
    syncApi: syncApi,
    authBookApi: _AssetsNoopAuthApi(),
    syncEngine: engine,
    log: log,
    bookFileProvider: (u, b) async => File('${dir.path}/$u-$b.sqlite'),
    previewFileProvider: (u, b) async =>
        File('${dir.path}/$u-$b-preview.sqlite'),
  );
  await controller.initialize(autoSync: false);
  return (controller: controller, manager: manager, dir: dir);
}

Widget _app(Widget home) => MaterialApp(
  theme: buildTreazureMaterialTheme(TreazureTheme.light),
  home: home,
);

void _assertZeroForbiddenTerms(WidgetTester tester) {
  for (final widget in tester.widgetList<Text>(find.byType(Text))) {
    final value = widget.data ?? widget.textSpan?.toPlainText() ?? '';
    if (value.isEmpty) continue;
    expect(
      containsForbiddenTechnicalTerm(value),
      isFalse,
      reason: '发现违禁技术术语：$value',
    );
  }
}

SharedAssetsFeed _buildSyntheticSharedFeed({bool withForeignCurrency = false}) {
  return SharedAssetsFeed(
    isBackendAuthorized: true,
    members: [
      SharedAssetMember(
        userId: 'member-a',
        displayName: '成员A',
        accounts: [
          const SharedAssetAccount(
            id: 'acc-a-shared',
            ownerUserId: 'member-a',
            name: 'A 共享储蓄卡',
            accountType: 'DEBIT',
            currency: 'CNY',
            balance: 20000, // ¥200.00
            initialBalance: 20000,
            isExplicitlyShared: true,
          ),
          const SharedAssetAccount(
            id: 'acc-a-private',
            ownerUserId: 'member-a',
            name: 'A 私有存款',
            accountType: 'DEBIT',
            currency: 'CNY',
            balance: 90000, // ¥900.00（必须被严格排除）
            initialBalance: 90000,
            isExplicitlyShared: false,
          ),
          if (withForeignCurrency)
            const SharedAssetAccount(
              id: 'acc-a-usd-shared',
              ownerUserId: 'member-a',
              name: 'A 共享美元卡',
              accountType: 'DEBIT',
              currency: 'USD',
              balance: 2500, // $25.00
              initialBalance: 2500,
              isExplicitlyShared: true,
            ),
        ],
      ),
      const SharedAssetMember(
        userId: 'member-b',
        displayName: '成员B',
        accounts: [
          SharedAssetAccount(
            id: 'acc-b-shared',
            ownerUserId: 'member-b',
            name: 'B 共享钱包',
            accountType: 'EWALLET',
            currency: 'CNY',
            balance: 30000, // ¥300.00
            initialBalance: 30000,
            isExplicitlyShared: true,
          ),
        ],
      ),
    ],
  );
}

void main() {
  testWidgets(
    '1. 资产视角切换（自己 ¥1000 → A共享 ¥200 排除私有 ¥900 → B ¥300 → 自己 ¥1000）零旧余额闪回',
    (tester) async {
      tester.view.physicalSize = const Size(390, 869);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final env = await tester.runAsync(() => _buildEnv());
      if (env == null) fail('init failed');
      addTearDown(() async {
        await tester.runAsync(() async {
          env.controller.dispose();
          await env.manager.closeAll();
        });
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });

      await tester.runAsync(() async {
        await env.controller.createBook(
          name: '个人账本',
          currency: 'CNY',
          defaultAccountName: '我的招行卡',
          initialBalanceMinorUnits: 100000, // ¥1,000.00
          autoSync: false,
        );
      });

      final feed = _buildSyntheticSharedFeed();
      await tester.pumpWidget(
        _app(AccountsPage(controller: env.controller, sharedAssetsFeed: feed)),
      );
      await tester.pump(const Duration(milliseconds: 220));
      _assertZeroForbiddenTerms(tester);

      // 顶栏默认「我的账户」+ 资产共享 / + / 个人入口等高
      expect(find.byKey(const Key('accounts_top_bar')), findsOneWidget);
      expect(find.text('我的账户'), findsOneWidget);
      final switcherRect = tester.getRect(
        find.byKey(const Key('accounts_member_switcher')),
      );
      final sharingRect = tester.getRect(
        find.byKey(const Key('accounts_sharing_button')),
      );
      final addRect = tester.getRect(
        find.byKey(const Key('accounts_add_button')),
      );
      final profileRect = tester.getRect(
        find.byKey(const Key('accounts_profile_button')),
      );
      expect(sharingRect.height, switcherRect.height);
      expect(addRect.height, switcherRect.height);
      expect(profileRect.height, switcherRect.height);

      // 初始本人视角：¥1,000.00
      final netFinder = find.byKey(const Key('accounts_net_amount'));
      expect(
        find.descendant(of: netFinder, matching: _money(100000)),
        findsOneWidget,
      );
      expect(find.text('我的招行卡'), findsOneWidget);
      expect(find.text('A 私有存款'), findsNothing);
      expect(_money(90000), findsNothing);

      // 切换到 成员A：首帧即刻替换为 ¥200.00，严禁出现 ¥1,000.00 残影，且私有 ¥900.00 被严格排除
      await tester.tap(find.byKey(const Key('accounts_member_switcher')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(find.byKey(const Key('accounts_sharing_sheet')), findsOneWidget);
      await tester.tap(find.byKey(const Key('accounts_scope_member_member-a')));
      await tester.pump(); // 仅推进 1 帧，验证零旧余额闪回

      expect(
        find.descendant(of: netFinder, matching: _money(20000)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: netFinder, matching: _money(100000)),
        findsNothing,
      );
      expect(_money(100000), findsNothing);
      expect(_money(90000), findsNothing);
      expect(find.text('A 私有存款'), findsNothing);
      expect(find.text('A 共享储蓄卡'), findsOneWidget);
      expect(
        find.byKey(const Key('accounts_member_readonly_banner')),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 260));

      // 点击对方已共享账户为只读，不得打开编辑页
      await tester.tap(find.text('A 共享储蓄卡'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(AccountEditorPage), findsNothing);

      // 切换到 成员B：首帧即刻替换为 ¥300.00，无 ¥200.00 闪回
      await tester.tap(find.byKey(const Key('accounts_sharing_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      await tester.tap(find.byKey(const Key('accounts_scope_member_member-b')));
      await tester.pump(); // 首帧断言零旧余额闪回

      expect(
        find.descendant(of: netFinder, matching: _money(30000)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: netFinder, matching: _money(20000)),
        findsNothing,
      );
      expect(_money(20000), findsNothing);
      expect(find.text('A 共享储蓄卡'), findsNothing);
      expect(find.text('B 共享钱包'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 260));

      // 切回 自己：首帧即刻恢复 ¥1,000.00，无 ¥300.00 闪回
      await tester.tap(find.byKey(const Key('accounts_back_to_self_button')));
      await tester.pump(); // 首帧断言零旧余额闪回

      expect(find.text('我的账户'), findsOneWidget);
      expect(
        find.descendant(of: netFinder, matching: _money(100000)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: netFinder, matching: _money(30000)),
        findsNothing,
      );
      expect(find.text('B 共享钱包'), findsNothing);
      expect(find.text('我的招行卡'), findsOneWidget);

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('2. 320px 极窄屏零溢出：+ 始终只新增到自己、隐私遮罩与跨币种独立统计在成员/本人视角均保持有效', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildEnv());
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    await tester.runAsync(() async {
      await env.controller.createBook(
        name: '多币种个人账本',
        currency: 'CNY',
        defaultAccountName: '我的招行卡',
        initialBalanceMinorUnits: 100000, // ¥1,000.00
        autoSync: false,
      );
      await env.controller.createAccount(
        name: '我的美元账户',
        accountType: 'DEBIT',
        currency: 'USD',
        initialBalance: 5000, // $50.00
      );
    });

    final feed = _buildSyntheticSharedFeed(withForeignCurrency: true);
    await tester.pumpWidget(
      _app(AccountsPage(controller: env.controller, sharedAssetsFeed: feed)),
    );
    await tester.pump(const Duration(milliseconds: 220));
    expect(tester.takeException(), isNull);
    expect(
      tester.getRect(find.byKey(const Key('accounts_profile_button'))).right,
      lessThanOrEqualTo(320.0),
    );

    // 切到成员 A，核对跨币种独立统计（仅显示 A 的 $25.00，不混入自己的 $50.00）与隐私遮罩
    await tester.tap(find.byKey(const Key('accounts_member_switcher')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    await tester.tap(find.byKey(const Key('accounts_scope_member_member-a')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));

    expect(find.text('其他币种净资产（独立统计，不做汇率折算）'), findsOneWidget);
    expect(_money(2500, 'USD'), findsWidgets);
    expect(_money(5000, 'USD'), findsNothing);

    await tester.tap(find.byKey(const Key('accounts_privacy_toggle')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('****'), findsWidgets);
    await tester.tap(find.byKey(const Key('accounts_privacy_toggle')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 200));

    // 在成员 A 视角下点击顶栏「+」：先弹 E5 账户类型抽屉，选资金账户后新增到「我的账户」，保存后自动回到我的账户
    await tester.tap(find.byKey(const Key('accounts_add_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('accounts_create_type_sheet')), findsOneWidget);
    await tester.tap(find.byKey(const Key('accounts_create_type_funds')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AccountEditorPage), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('account_name_field')),
      '新增自有现金',
    );
    await tester.enterText(
      find.byKey(const Key('account_initial_balance_field')),
      '500',
    );
    await tester.pump();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    final save = find.byKey(const Key('account_save_button'));
    final editorScroll = find
        .descendant(
          of: find.byType(AccountEditorPage),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(save, -180, scrollable: editorScroll);
    await tester.pumpAndSettle();
    expect(save.hitTestable(), findsOneWidget);
    await tester.tap(save);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(AccountEditorPage), findsNothing);
    expect(find.text('我的账户'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('accounts_net_amount')),
        matching: _money(150000),
      ),
      findsOneWidget,
    );
    expect(
      env.controller.activeAccounts.any((a) => a.name == '新增自有现金'),
      isTrue,
    );
    // 成员 A 数据源完全不受影响
    expect(feed.sharedAccountsOf('member-a').length, 2);
    expect(tester.takeException(), isNull);
    _assertZeroForbiddenTerms(tester);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('3. 统计页多账本筛选不改变资产页 + 生产默认空共享源绝不将共享账本或成员流水推断为公开账户', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildEnv());
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    final now = DateTime.now();
    await tester.runAsync(() async {
      final book1 = await env.controller.createBook(
        name: '个人账本',
        currency: 'CNY',
        defaultAccountName: '个人主力卡',
        initialBalanceMinorUnits: 100000, // ¥1,000.00
        autoSync: false,
      );
      final book2 = await env.controller.createBook(
        name: '家庭共享账本',
        currency: 'CNY',
        defaultAccountName: '家庭公共卡',
        initialBalanceMinorUnits: 500000, // ¥5,000.00
        autoSync: false,
      );
      final acc2 = env.controller.activeAccounts.first;
      final cat2 = env.controller
          .topCategoriesForTxType(CategoryTxType.expense)
          .first;
      final tx2Id = await env.controller.createTransaction(
        accountId: acc2.id,
        txType: TxType.expense,
        amount: 10000,
        categoryId: cat2.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          5,
          12,
          0,
        ).millisecondsSinceEpoch,
        note: '家庭采购',
      );
      final db2 = await env.manager.openBook(
        env.controller.currentUserId,
        book2,
      );
      await (db2.update(db2.transactions)..where((t) => t.id.equals(tx2Id)))
          .write(const TransactionsCompanion(createdByName: Value('成员A')));
      await env.controller.switchBook(book1);
    });

    await tester.pumpWidget(_app(MainShellPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 280));

    // 切到统计页并启用多账本筛选（把「家庭共享账本」一起勾选并应用）
    await tester.tap(find.byKey(const Key('ledger_stats_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    await tester.tap(find.byKey(const Key('stats_filter_drawer_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    await tester.tap(find.byKey(const Key('filter_row_books')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    await tester.tap(find.text('家庭共享账本'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('filter_section_confirm_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    await tester.tap(find.byKey(const Key('filter_drawer_apply_button')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));

    // 切到资产页：必须仍仅显示当前个人账本 ¥1,000.00，不被统计多账本筛选污染
    await tester.tap(find.byKey(const Key('stats_back_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('nav_tab_3')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(find.text('我的账户'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('accounts_net_amount')),
        matching: _money(100000),
      ),
      findsOneWidget,
    );
    expect(find.text('个人主力卡'), findsOneWidget);
    expect(find.text('家庭公共卡'), findsNothing);

    // 打开资产共享弹层：默认空共享源严禁把「家庭共享账本」或流水中的「成员A」推断成共享账户
    await tester.tap(find.byKey(const Key('accounts_sharing_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(
      find.byKey(const Key('accounts_sharing_boundary_notice')),
      findsOneWidget,
    );
    expect(find.text('成员A'), findsNothing);
    Navigator.of(
      tester.element(find.byKey(const Key('accounts_sharing_sheet'))),
    ).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));

    // 点击顶栏个人入口直达「我的」Tab
    await tester.tap(find.byKey(const Key('accounts_profile_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(find.byType(ProfileMinePage), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('4. 只读副本下资产页保留只读提示与拦截 + 新增账户', (tester) async {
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
      final bookId = await env.controller.createBook(
        name: '只读家庭账本',
        currency: 'CNY',
        defaultAccountName: '只读卡',
        initialBalanceMinorUnits: 80000,
        autoSync: false,
      );
      final reg = await env.manager.openRegistry('user-self');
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
      final db = await env.manager.openBook('user-self', bookId);
      await SyncDao(db).markMembershipTerminal(
        reason: PauseReason.memberRemoved,
        membershipStatus: MembershipStatus.removed,
      );
      await env.controller.initialize(autoSync: false);
    });

    await tester.pumpWidget(_app(AccountsPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('只读副本不能新增或修改账户'), findsOneWidget);

    await tester.tap(find.byKey(const Key('accounts_add_button')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(AccountEditorPage), findsNothing);
    _assertZeroForbiddenTerms(tester);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    '5. SharedAssetsFeed 在 isBackendAuthorized=false 时显式 fail closed（非空 fixtures 也不暴露成员或金额）',
    (tester) async {
      final unauthorizedFeed = SharedAssetsFeed(
        isBackendAuthorized: false,
        members: _buildSyntheticSharedFeed().members,
      );

      // 领域层 fail closed：即使传入非空 fixtures，也不得暴露成员或账户金额
      expect(unauthorizedFeed.isBackendAuthorized, isFalse);
      expect(unauthorizedFeed.members, isEmpty);
      expect(unauthorizedFeed.memberById('member-a'), isNull);
      expect(unauthorizedFeed.sharedAccountsOf('member-a'), isEmpty);

      final env = await tester.runAsync(() => _buildEnv());
      if (env == null) fail('init failed');
      addTearDown(() async {
        await tester.runAsync(() async {
          env.controller.dispose();
          await env.manager.closeAll();
        });
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });

      await tester.runAsync(() async {
        await env.controller.createBook(
          name: '未授权隔离账本',
          currency: 'CNY',
          defaultAccountName: '我的招行卡',
          initialBalanceMinorUnits: 100000,
          autoSync: false,
        );
      });

      await tester.pumpWidget(
        _app(
          AccountsPage(
            controller: env.controller,
            sharedAssetsFeed: unauthorizedFeed,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 220));

      expect(find.text('我的账户'), findsOneWidget);
      expect(find.text('我的招行卡'), findsOneWidget);
      expect(find.text('A 共享储蓄卡'), findsNothing);
      expect(_money(20000), findsNothing);

      // 打开资产共享弹层：仅展示边界说明，绝不展示未授权 fixtures 中的成员与金额
      await tester.tap(find.byKey(const Key('accounts_sharing_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(
        find.byKey(const Key('accounts_sharing_boundary_notice')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('accounts_scope_member_member-a')),
        findsNothing,
      );
      expect(find.text('成员A'), findsNothing);
      expect(find.text('A 共享储蓄卡'), findsNothing);
      expect(_money(20000), findsNothing);
      expect(tester.takeException(), isNull);
      _assertZeroForbiddenTerms(tester);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
