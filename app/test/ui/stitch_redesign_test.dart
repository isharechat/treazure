import 'dart:io';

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
import 'package:treazure/domain/ledger/money.dart';
import 'package:treazure/domain/sync/app_terminology.dart';
import 'package:treazure/domain/sync/auth_models.dart';
import 'package:treazure/domain/sync/sync_api.dart';
import 'package:treazure/domain/sync/sync_models.dart';
import 'package:treazure/ui/pages/account_editor_page.dart';
import 'package:treazure/ui/pages/accounts_page.dart';
import 'package:treazure/ui/pages/auth_page.dart';
import 'package:treazure/ui/pages/categories_page.dart';
import 'package:treazure/ui/pages/main_shell_page.dart';
import 'package:treazure/ui/pages/profile_mine_page.dart';
import 'package:treazure/ui/pages/search_filter_page.dart';
import 'package:treazure/ui/pages/settings_page.dart';
import 'package:treazure/ui/pages/stats_page.dart';
import 'package:treazure/ui/pages/sync_center_page.dart';
import 'package:treazure/ui/pages/transaction_detail_page.dart';
import 'package:treazure/ui/pages/transaction_editor_page.dart';
import 'package:treazure/ui/theme/treazure_theme.dart';
import 'package:treazure/ui/widgets/luo_xiaohei_assets.dart';

class _NoopSyncApi implements SyncApi {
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
  }) => throw UnimplementedError();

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

class _NoopAuthApi implements AuthBookApi {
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
  }) => throw UnimplementedError();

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

Future<({TreazureController controller, _MemDbManager manager, Directory dir})>
_buildController({bool loggedIn = false}) async {
  final dir = Directory.systemTemp.createTempSync('treazure_stitch_');
  final storage = InMemorySessionStorage();
  await storage.save(
    SessionSnapshot(
      deviceId: 'dev-stitch',
      auth: loggedIn
          ? const AuthSession(
              userId: 'user-stitch',
              username: 'luoxiaohei',
              displayName: '罗小黑',
              accessToken: 'tok',
              refreshToken: 'ref',
            )
          : null,
    ),
  );
  final tokenStore = PersistentSyncTokenStore(storage);
  final manager = _MemDbManager();
  final log = LocalStructuredLog(Directory('${dir.path}/logs'));
  final syncApi = _NoopSyncApi();
  final authApi = _NoopAuthApi();
  final engine = SyncEngine(
    api: syncApi,
    databases: LocalDatabaseProvider(manager),
    openRegistry: manager.openRegistry,
    log: log,
    deviceId: 'dev-stitch',
  );
  final controller = TreazureController(
    sessionStorage: storage,
    tokenStore: tokenStore,
    dbManager: manager,
    syncApi: syncApi,
    authBookApi: authApi,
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
  final texts = tester.widgetList<Text>(find.byType(Text));
  for (final widget in texts) {
    final value = widget.data ?? widget.textSpan?.toPlainText() ?? '';
    if (value.isEmpty) continue;
    expect(
      containsForbiddenTechnicalTerm(value),
      isFalse,
      reason: '发现违禁技术术语：$value',
    );
  }
}

void main() {
  testWidgets('15 张罗小黑 & 嘿咻原版 SVG 资产均可正常挂载渲染', (tester) async {
    expect(LuoAsset.values.length, 15);
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: SingleChildScrollView(
            child: Wrap(
              children: [
                for (final asset in LuoAsset.values)
                  LuoIllustration(asset: asset, width: 40, height: 40),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(LuoIllustration), findsNWidgets(15));
  });

  testWidgets('核心-1 首页月份切换、点击流水进入 P0-1 详情与 P0-3 搜索筛选', (tester) async {
    final env = await tester.runAsync(() => _buildController());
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
        name: '小黑手账',
        currency: 'CNY',
        defaultAccountName: '微信钱包',
        initialBalanceMinorUnits: 100000,
        autoSync: false,
      );
      final acc = env.controller.activeAccounts.first;
      final cat = env.controller.activeCategories.first;
      await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 3500,
        categoryId: cat.id,
        occurredAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
        note: '生椰拿铁',
        metadataPatch: {
          'receipt': '瑞幸门店 #021',
          'tags': ['咖啡', '早安'],
          'location': '中关村',
        },
      );
    });

    await tester.pumpWidget(_app(MainShellPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.scrollUntilVisible(
      find.textContaining('生椰拿铁'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('生椰拿铁'), findsOneWidget);

    // 通过顶栏月份胶囊弹窗切换月份
    final now = DateTime.now();
    final prevMonth = DateTime(now.year, now.month - 1, 1);
    await tester.scrollUntilVisible(
      find.byKey(const Key('hero_month_picker')),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('hero_month_picker')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    if (prevMonth.year < now.year) {
      await tester.tap(find.byKey(const Key('month_picker_prev_year')));
      await tester.pump();
    }
    await tester.tap(find.byKey(Key('month_picker_m_${prevMonth.month}')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('month_picker_confirm')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      find.text('${prevMonth.year}年${prevMonth.month}月'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('hero_month_picker')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.text('回到本月'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    // 点击流水进入 P0-1 账单详情
    await tester.scrollUntilVisible(
      find.textContaining('生椰拿铁'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.textContaining('生椰拿铁'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(TransactionDetailPage), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('tx_detail_duplicate_button')),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.textContaining('瑞幸门店 #021'), findsOneWidget);
    expect(find.textContaining('中关村'), findsOneWidget);
    expect(find.text('复制再记'), findsOneWidget);

    Navigator.of(tester.element(find.byType(TransactionDetailPage))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();

    // 滑回顶部打开 P0-3 搜索页并按关键词筛选
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 600));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('ledger_search_button')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ledger_search_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(find.byType(SearchFilterPage), findsOneWidget);
    expect(find.textContaining('生椰拿铁'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('核心-2 记一笔键盘纯整数加减运算与元数据落库', (tester) async {
    expect(evaluateAmountExpression('12+8-5', currency: 'CNY'), 1500);
    expect(evaluateAmountExpression('10.5+2.25', currency: 'CNY'), 1275);
    expect(
      formatExchangeRatio(10000, 'USD', 72000, 'CNY'),
      '⇄ 1 USD ≈ 7.20 CNY',
    );

    final env = await tester.runAsync(() => _buildController());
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
        name: '计算测试账本',
        currency: 'CNY',
        defaultAccountName: '支付宝',
        initialBalanceMinorUnits: 50000,
        autoSync: false,
      );
    });

    await tester.pumpWidget(
      _app(TransactionEditorPage(controller: env.controller)),
    );
    await tester.pump();

    for (final k in ['1', '0', '+', '5', '.', '5']) {
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('tx_amount_keypad')),
          matching: find.text(k),
        ),
      );
      await tester.pump();
    }
    expect(find.text('= ¥ 15.50'), findsOneWidget);

    await tester.tap(find.byKey(const Key('tx_save_button')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      env.controller.activeTransactions.any((tx) => tx.amount == 1550),
      isTrue,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('核心-3 资产页隐私遮罩切换、分币种展示不折算与 P1-2 账户编辑', (tester) async {
    final env = await tester.runAsync(() => _buildController());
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
        name: '多币种资产账本',
        currency: 'CNY',
        defaultAccountName: '招行储蓄卡',
        initialBalanceMinorUnits: 200000,
        autoSync: false,
      );
      await env.controller.createAccount(
        name: '美区储蓄账户',
        accountType: 'DEBIT',
        currency: 'USD',
        initialBalance: 50000,
      );
    });

    await tester.pumpWidget(_app(AccountsPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 200));

    // 多币种独立展示，不做伪造汇率换算
    expect(find.textContaining('其他币种净资产（独立统计，不做汇率折算）'), findsOneWidget);
    expect(find.text('美区储蓄账户'), findsOneWidget);

    // 切换隐私遮罩
    await tester.tap(find.byKey(const Key('accounts_privacy_toggle')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('****'), findsWidgets);

    // 恢复显示金额
    await tester.tap(find.byKey(const Key('accounts_privacy_toggle')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 200));

    // 点右上角先弹 E5 选择账户类型抽屉，再进入 P1-2 独立账户编辑器
    await tester.tap(find.byKey(const Key('accounts_add_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('accounts_create_type_sheet')), findsOneWidget);
    await tester.tap(find.byKey(const Key('accounts_create_type_funds')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(AccountEditorPage), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    '核心-4 统计页周期切换/纯整数汇总/环形图 + P1-3 分类搜索折叠 + 核心-5 零术语同步中心 + P0-4 登录配置',
    (tester) async {
      final env = await tester.runAsync(
        () => _buildController(loggedIn: false),
      );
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
          name: '全功能测试',
          currency: 'CNY',
          defaultAccountName: '零钱',
          initialBalanceMinorUnits: 90000,
          autoSync: false,
        );
        final acc = env.controller.activeAccounts.first;
        final cat = env.controller.activeCategories.first;
        await env.controller.createTransaction(
          accountId: acc.id,
          txType: TxType.expense,
          amount: 6200,
          categoryId: cat.id,
          occurredAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
          note: '猫咪罐头',
        );
      });

      // StatsPage（单行顶栏：通过日期胶囊抽屉切换按年）
      await tester.pumpWidget(_app(StatsPage(controller: env.controller)));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('分类构成'), findsOneWidget);
      await tester.tap(find.byKey(const Key('stats_date_filter_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.byKey(const Key('stats_date_mode_year')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('stats_date_confirm_year')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('每月收支趋势'), findsOneWidget);
      _assertZeroForbiddenTerms(tester);

      // CategoriesPage
      await tester.pumpWidget(_app(CategoriesPage(controller: env.controller)));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('二级分类管理'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '餐饮');
      await tester.pump();
      expect(find.textContaining('餐饮'), findsWidgets);
      _assertZeroForbiddenTerms(tester);

      // SyncCenterPage（游客模式下零技术术语 + 隐藏重置卡）
      await tester.pumpWidget(_app(SyncCenterPage(controller: env.controller)));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('待上传'), findsOneWidget);
      expect(find.text('待确认冲突'), findsOneWidget);
      expect(find.text('无法同步'), findsOneWidget);
      expect(find.byKey(const Key('sync_center_reset_card')), findsNothing);
      _assertZeroForbiddenTerms(tester);

      // AuthPage（P0-4 + 可折叠服务器地址配置）
      await tester.pumpWidget(_app(AuthPage(controller: env.controller)));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Treazure · 空间账本'), findsOneWidget);
      expect(find.text('服务器地址与连通性'), findsOneWidget);
      _assertZeroForbiddenTerms(tester);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('390×869 主画板适配：明细日历弹窗、我的空间云朵卡片与设置页闭环', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildController(loggedIn: false));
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
        name: '小黑主账本',
        currency: 'CNY',
        defaultAccountName: '零钱通',
        initialBalanceMinorUnits: 80000,
        autoSync: false,
      );
      final acc = env.controller.activeAccounts.first;
      final cat = env.controller.activeCategories.first;
      await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 2800,
        categoryId: cat.id,
        occurredAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
        note: '日历筛选测试咖啡',
      );
    });

    await tester.pumpWidget(_app(MainShellPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);

    // 打开明细月份弹层内的日历弹窗并按当日筛选
    await tester.tap(find.byKey(const Key('hero_month_picker')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    await tester.tap(find.byKey(const Key('ledger_calendar_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('ledger_calendar_sheet')), findsOneWidget);
    await tester.tap(find.byKey(Key('calendar_day_${DateTime.now().day}')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byKey(const Key('ledger_day_filter_banner')), findsOneWidget);
    await tester.tap(find.byKey(const Key('ledger_clear_day_filter')));
    await tester.pump();

    // 切到第 4 个主导航「我的」，检查「空间同步中心」云朵卡片与设置页入口
    await tester.tap(find.byKey(const Key('ledger_profile_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(ProfileMinePage), findsOneWidget);
    expect(find.byKey(const Key('mine_space_card')), findsOneWidget);
    expect(find.text('空间同步中心'), findsOneWidget);
    _assertZeroForbiddenTerms(tester);

    // 打开独立设置页并切换隐私遮罩
    await tester.ensureVisible(find.byKey(const Key('mine_settings_button')));
    await tester.tap(find.byKey(const Key('mine_settings_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(SettingsPage), findsOneWidget);
    await tester.tap(find.byKey(const Key('settings_privacy_switch')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump();
    expect(env.controller.privacyMasked, isTrue);
    _assertZeroForbiddenTerms(tester);

    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('明细首页（node 3:2）：320px 极窄屏零溢出、无同步噪音、滚动时固定顶栏仍可操作', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildController(loggedIn: false));
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    final now = DateTime.now();
    late String bookId;
    await tester.runAsync(() async {
      bookId = await env.controller.createBook(
        name: '小黑日常手账本',
        currency: 'CNY',
        defaultAccountName: '招商银行',
        initialBalanceMinorUnits: 200000,
        autoSync: false,
      );
      await env.controller.setMonthlyBudget(bookId, 500000);
      final acc = env.controller.activeAccounts.first;
      final expCat = env.controller
          .topCategoriesForTxType(CategoryTxType.expense)
          .first;
      final incCat = env.controller
          .topCategoriesForTxType(CategoryTxType.income)
          .first;

      await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.income,
        amount: 850000,
        categoryId: incCat.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          2,
          10,
          0,
        ).millisecondsSinceEpoch,
        note: '月度薪资',
      );
      final origId = await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 12000,
        categoryId: expCat.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          5,
          12,
          0,
        ).millisecondsSinceEpoch,
        note: '降噪耳机',
      );
      await env.controller.createRefundTransaction(
        originalTxId: origId,
        accountId: acc.id,
        amount: 4000,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          6,
          14,
          0,
        ).millisecondsSinceEpoch,
        note: '价保退款',
      );
      for (var i = 0; i < 14; i++) {
        final day = (i % 10) + 1;
        await env.controller.createTransaction(
          accountId: acc.id,
          txType: TxType.expense,
          amount: 1500 + i * 100,
          categoryId: expCat.id,
          occurredAtMs: DateTime(
            now.year,
            now.month,
            day,
            11,
            i,
          ).millisecondsSinceEpoch,
          note: '日常消费记录 #$i',
        );
      }
    });

    await tester.pumpWidget(_app(MainShellPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 300));
    _assertZeroForbiddenTerms(tester);

    // 1. 顶栏日期胶囊与右侧搜索/统计/个人按钮等高且全部位于 320px 视口内
    final monthRectBefore = tester.getRect(
      find.byKey(const Key('hero_month_picker')),
    );
    final searchRectBefore = tester.getRect(
      find.byKey(const Key('ledger_search_button')),
    );
    final statsRectBefore = tester.getRect(
      find.byKey(const Key('ledger_stats_button')),
    );
    final profileRectBefore = tester.getRect(
      find.byKey(const Key('ledger_profile_button')),
    );
    expect(searchRectBefore.height, monthRectBefore.height);
    expect(statsRectBefore.height, monthRectBefore.height);
    expect(profileRectBefore.height, monthRectBefore.height);
    expect(profileRectBefore.right, lessThanOrEqualTo(320.0));

    // 2. 黄卡核心结构完整，无「待同步」噪音
    expect(find.byKey(const Key('ledger_hero_card')), findsOneWidget);
    expect(find.byKey(const Key('ledger_book_switcher')), findsOneWidget);
    expect(find.byKey(const Key('ledger_balance_amount')), findsOneWidget);
    expect(find.byKey(const Key('ledger_income_card')), findsOneWidget);
    expect(find.byKey(const Key('ledger_expense_card')), findsOneWidget);
    expect(find.byKey(const Key('ledger_budget_bar')), findsOneWidget);
    expect(find.text('待同步'), findsNothing);
    // 净支出 381 元（其中一笔已冲减退款）；覆盖预算未设、刚用完、超出。
    for (final (budget, label) in <(int?, String)>[
      (null, '月度预算 未设置'),
      (38100, '剩余 0%'),
      (38099, '超预算 ¥ 0.01'),
    ]) {
      await tester.runAsync(
        () => env.controller.setMonthlyBudget(bookId, budget),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text(label), findsOneWidget);
      if (budget == null) {
        expect(find.byKey(const Key('ledger_budget_progress_bar')), findsNothing);
      } else {
        expect(
          find.byKey(const Key('ledger_budget_progress_bar')),
          findsOneWidget,
        );
      }
    }

    // 3. 向下大幅滚动流水列表后，顶栏保持固定位置不动且仍可直接点击
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -520));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));

    final monthRectAfter = tester.getRect(
      find.byKey(const Key('hero_month_picker')),
    );
    final statsRectAfter = tester.getRect(
      find.byKey(const Key('ledger_stats_button')),
    );
    expect(monthRectAfter.top, closeTo(monthRectBefore.top, 0.5));
    expect(statsRectAfter.top, closeTo(statsRectBefore.top, 0.5));

    // 滚动状态下直接点击顶栏「统计」切到统计页，再点统计返回回到明细
    await tester.tap(find.byKey(const Key('ledger_stats_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(StatsPage), findsOneWidget);
    await tester.tap(find.byKey(const Key('stats_back_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('ledger_top_bar')), findsOneWidget);

    // 滚动状态下直接点击顶栏「个人」切到我的页，再回明细点月份胶囊打开选月弹层
    await tester.tap(find.byKey(const Key('ledger_profile_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(ProfileMinePage), findsOneWidget);
    await tester.tap(find.byKey(const Key('mine_back_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('hero_month_picker')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(find.byKey(const Key('ledger_month_picker_sheet')), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
