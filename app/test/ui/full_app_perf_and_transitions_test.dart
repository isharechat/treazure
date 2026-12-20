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
import 'package:treazure/domain/sync/app_terminology.dart';
import 'package:treazure/domain/sync/auth_models.dart';
import 'package:treazure/domain/sync/sync_api.dart';
import 'package:treazure/domain/sync/sync_models.dart';
import 'package:treazure/ui/pages/account_editor_page.dart';
import 'package:treazure/ui/pages/auth_page.dart';
import 'package:treazure/ui/pages/categories_page.dart';
import 'package:treazure/ui/pages/ledger_home_page.dart';
import 'package:treazure/ui/pages/main_shell_page.dart';
import 'package:treazure/ui/pages/search_filter_page.dart';
import 'package:treazure/ui/pages/stats_page.dart';
import 'package:treazure/ui/pages/transaction_detail_page.dart';
import 'package:treazure/ui/pages/transaction_editor_page.dart';
import 'package:treazure/ui/theme/treazure_theme.dart';
import 'package:treazure/ui/theme/treazure_transitions.dart';

class _FullPerfNoopSyncApi implements SyncApi {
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

class _FullPerfNoopAuthApi implements AuthBookApi {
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

class _FullPerfMemDbManager extends LocalDatabaseManager {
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

Future<({TreazureController controller, _FullPerfMemDbManager manager, Directory dir})>
_buildEnv() async {
  final dir = Directory.systemTemp.createTempSync('treazure_full_perf_');
  final storage = InMemorySessionStorage();
  await storage.save(const SessionSnapshot(deviceId: 'dev-full-perf'));
  final tokenStore = PersistentSyncTokenStore(storage);
  final manager = _FullPerfMemDbManager();
  final log = LocalStructuredLog(Directory('${dir.path}/logs'));
  final syncApi = _FullPerfNoopSyncApi();
  final engine = SyncEngine(
    api: syncApi,
    databases: LocalDatabaseProvider(manager),
    openRegistry: manager.openRegistry,
    log: log,
    deviceId: 'dev-full-perf',
  );
  final controller = TreazureController(
    sessionStorage: storage,
    tokenStore: tokenStore,
    dbManager: manager,
    syncApi: syncApi,
    authBookApi: _FullPerfNoopAuthApi(),
    syncEngine: engine,
    log: log,
    bookFileProvider: (u, b) async => File('${dir.path}/$u-$b.sqlite'),
    previewFileProvider: (u, b) async =>
        File('${dir.path}/$u-$b-preview.sqlite'),
  );
  await controller.initialize(autoSync: false);
  return (controller: controller, manager: manager, dir: dir);
}

Future<void> _seedBulkTransactions(
  TreazureController c,
  _FullPerfMemDbManager manager, {
  required int count,
  bool sameDay = false,
}) async {
  final bookId = c.activeBookId!;
  final acc = c.activeAccounts.first;
  final expenseCat = c.topCategoriesForTxType(CategoryTxType.expense).first;
  final incomeCat = c.topCategoriesForTxType(CategoryTxType.income).first;
  final db = await manager.openBook(c.currentUserId, bookId);
  final now = DateTime.now();
  final anchor = DateTime(now.year, now.month, now.day, 12, 0);
  final rows = <TransactionsCompanion>[];
  for (var i = 0; i < count; i++) {
    final isExpense = i % 5 != 0;
    final dt = sameDay
        ? anchor.subtract(Duration(seconds: i * 10))
        : anchor.subtract(Duration(hours: i * 3));
    final ms = dt.toUtc().millisecondsSinceEpoch;
    rows.add(
      TransactionsCompanion.insert(
        id: 'bulk-tx-$count-$i',
        bookId: bookId,
        accountId: acc.id,
        categoryId: Value(isExpense ? expenseCat.id : incomeCat.id),
        txType: isExpense ? TxType.expense : TxType.income,
        amount: 500 + (i % 90) * 100,
        occurredAtMs: ms,
        tzOffsetMin: Value(now.timeZoneOffset.inMinutes),
        note: Value('高频交易样本 #$i'),
        metadataJson: Value(
          i % 4 == 0
              ? '{"receipt":"INV-$i","tags":["高频","日常"],"location":"上海"}'
              : '{}',
        ),
        createdAtMs: ms,
        updatedAtMs: ms,
      ),
    );
  }
  await db.batch((b) => b.insertAll(db.transactions, rows));
  await c.activeLedgerDao!.recalculateAllBalances();
  await c.reloadActiveBook();
}

void _assertNoForbiddenVisibleText(WidgetTester tester) {
  for (final text in tester.widgetList<Text>(find.byType(Text))) {
    final raw = text.data ?? text.textSpan?.toPlainText() ?? '';
    if (raw.isEmpty) continue;
    expect(
      containsForbiddenTechnicalTerm(raw),
      isFalse,
      reason: '禁止暴露技术术语：$raw',
    );
  }
}

void main() {
  test('1. Controller 100x 热路径缓存、UI 偏好隔离与批量分类排序', () async {
    final env = await _buildEnv();
    try {
      final c = env.controller;
      await c.createBook(
        name: '千笔性能账本',
        currency: 'CNY',
        defaultAccountName: '主力卡',
        initialBalanceMinorUnits: 5000000,
        autoSync: false,
      );
      await _seedBulkTransactions(c, env.manager, count: 1000);

      final now = DateTime.now();
      final accs1 = c.activeAccounts;
      final accs2 = c.activeAccounts;
      final cats1 = c.activeCategories;
      final cats2 = c.activeCategories;
      final txs1 = c.activeTransactions;
      final txs2 = c.activeTransactions;
      final nets1 = c.netAssetsByCurrency();
      final nets2 = c.netAssetsByCurrency();
      final month1 = c.transactionViewsForMonth(now.year, now.month);
      final month2 = c.transactionViewsForMonth(now.year, now.month);
      final actors1 = c.activeActors;
      final actors2 = c.activeActors;
      final del1 = c.deletedAccountsWithTransactions();
      final del2 = c.deletedAccountsWithTransactions();
      final hit = c.transactionViewById('bulk-tx-1000-0');

      expect(identical(accs1, accs2), isTrue);
      expect(identical(cats1, cats2), isTrue);
      expect(identical(txs1, txs2), isTrue);
      expect(identical(nets1, nets2), isTrue);
      expect(identical(month1, month2), isTrue);
      expect(identical(actors1, actors2), isTrue);
      expect(identical(del1, del2), isTrue);
      expect(hit, isNotNull);
      expect(hit!.tagsList, contains('高频'));
      final activeViews = c.buildTransactionViews();
      final allViews = c.buildTransactionViews(includeDeleted: true);
      expect(identical(hit, activeViews.firstWhere((v) => v.row.id == hit.row.id)), isTrue);
      expect(identical(hit, allViews.firstWhere((v) => v.row.id == hit.row.id)), isTrue);

      // UI 偏好变更不得破坏数据缓存与递增 dataVersion
      final vBefore = c.dataVersion;
      await c.togglePrivacyMasked();
      await c.setThemeMode(ThemeMode.dark);
      await c.setMonthlyBudget(c.activeBookId!, 300000);
      expect(c.dataVersion, vBefore);
      expect(c.themeModeListenable.value, ThemeMode.dark);
      expect(identical(c.activeTransactions, txs1), isTrue);
      expect(identical(c.transactionViewsForMonth(now.year, now.month), month1), isTrue);

      // 跨月区间检索保持 occurredAtMs 降序（最新优先）
      final multiMonth = c.buildTransactionViews(
        startDate: DateTime(now.year, now.month - 3, 1),
        endDate: DateTime(now.year, now.month + 1, 0),
      );
      expect(multiMonth.length, greaterThan(100));
      for (var i = 1; i < multiMonth.length; i++) {
        expect(
          multiMonth[i].row.occurredAtMs <= multiMonth[i - 1].row.occurredAtMs,
          isTrue,
        );
      }

      // 100 次检索 + 100 次按月直查基准
      final sw = Stopwatch()..start();
      for (var i = 0; i < 100; i++) {
        c.buildTransactionViews(searchQuery: 'INV-${i * 4}');
        c.transactionViewsForMonth(now.year, now.month);
      }
      sw.stop();
      expect(sw.elapsedMilliseconds, lessThan(400));

      final versionBeforeTrim = c.dataVersion;
      c.trimTransientCaches();
      expect(c.dataVersion, versionBeforeTrim);
      final restored = c.transactionViewById(hit.row.id)!;
      expect(restored.row, hit.row);
      expect(identical(restored, hit), isFalse);
      expect(c.transactionViewsForMonth(now.year, now.month).map((v) => v.row.id),
          orderedEquals(month1.map((v) => v.row.id)));

      // 单事务批量分类排序持久生效
      final expenseParents = c.topCategoriesForTxType(CategoryTxType.expense);
      final reversedIds = expenseParents.reversed.map((e) => e.id).toList();
      await c.reorderCategories(reversedIds);
      final updatedParents = c.topCategoriesForTxType(CategoryTxType.expense);
      expect(updatedParents.map((e) => e.id).toList(), reversedIds);
    } finally {
      env.controller.dispose();
      await env.manager.closeAll();
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    }
  });

  testWidgets('2. 同日 300 笔流水虚拟化渲染 + 窄屏零溢出', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildEnv());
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
        name: '大账本虚拟化测试',
        currency: 'CNY',
        defaultAccountName: '现金账户',
        autoSync: false,
      );
      await _seedBulkTransactions(
        env.controller,
        env.manager,
        count: 300,
        sameDay: true,
      );
    });

    // 验证主页仅构建视口附近行，远少于 300 行
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const TreazureScrollBehavior(),
        theme: buildTreazureMaterialTheme(TreazureTheme.light),
        home: LedgerHomePage(
          controller: env.controller,
          onOpenSyncTab: () {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 220));
    expect(tester.takeException(), isNull);
    final homeRenderedRows = find.textContaining('现金账户').evaluate().length;
    expect(homeRenderedRows, greaterThan(0));
    expect(homeRenderedRows, lessThan(40));

    // 验证搜索页虚拟化仅构建视口附近行
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const TreazureScrollBehavior(),
        theme: buildTreazureMaterialTheme(TreazureTheme.light),
        home: SearchFilterPage(controller: env.controller),
      ),
    );
    await tester.pump(const Duration(milliseconds: 220));
    expect(tester.takeException(), isNull);
    expect(find.textContaining('共找到'), findsNothing);
    final searchRenderedRows = find
        .textContaining('高频交易样本')
        .evaluate()
        .length;
    expect(searchRenderedRows, greaterThan(0));
    expect(searchRenderedRows, lessThan(40));

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('3. 全局连贯转场 + 页内功能切换动画与全量交互闭环', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final theme = buildTreazureMaterialTheme(TreazureTheme.light);
    expect(
      theme.pageTransitionsTheme.builders[TargetPlatform.android],
      isA<TreazurePageTransitionsBuilder>(),
    );
    expect(
      theme.pageTransitionsTheme.builders[TargetPlatform.iOS],
      isA<TreazurePageTransitionsBuilder>(),
    );

    final env = await tester.runAsync(() => _buildEnv());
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
        name: '连贯动效手账',
        currency: 'CNY',
        defaultAccountName: '招商储蓄',
        initialBalanceMinorUnits: 120000,
        autoSync: false,
      );
      await _seedBulkTransactions(env.controller, env.manager, count: 16);
    });

    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const TreazureScrollBehavior(),
        theme: theme,
        home: MainShellPage(controller: env.controller),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    _assertNoForbiddenVisibleText(tester);

    // 1) 主页顶栏月份胶囊弹窗连贯切换动画
    await tester.tap(find.byKey(const Key('hero_month_picker')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    expect(find.byKey(const Key('ledger_month_picker_sheet')), findsOneWidget);
    final prevMonth = DateTime(DateTime.now().year, DateTime.now().month - 1);
    if (prevMonth.year < DateTime.now().year) {
      await tester.tap(find.byKey(const Key('month_picker_prev_year')));
      await tester.pump();
    }
    await tester.tap(find.byKey(Key('month_picker_m_${prevMonth.month}')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('month_picker_confirm')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    expect(find.byKey(const Key('ledger_month_picker_sheet')), findsNothing);
    await tester.tap(find.byKey(const Key('hero_month_picker')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    expect(find.byKey(const Key('ledger_month_picker_sheet')), findsOneWidget);
    await tester.tap(find.text('回到本月'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    expect(find.byKey(const Key('ledger_month_picker_sheet')), findsNothing);

    // 2) 中央罗小黑 FAB -> TreazureModalPageRoute 打开「记一笔」
    await tester.tap(find.byKey(const Key('nav_record_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    expect(find.byType(TransactionEditorPage), findsOneWidget);

    // 切换 支出 -> 收入 -> 转账 -> 支出 + 输入金额 + 保存
    await tester.tap(find.text('收入'));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.tap(find.text('转账'));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.tap(find.text('支出'));
    await tester.pump(const Duration(milliseconds: 220));

    for (final k in ['4', '5']) {
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('tx_amount_keypad')),
          matching: find.text(k),
        ),
      );
      await tester.pump();
    }
    await tester.ensureVisible(find.byKey(const Key('tx_note_field')));
    await tester.enterText(find.byKey(const Key('tx_note_field')), '动效抹茶拿铁');
    await tester.pump();
    await tester.tap(find.byKey(const Key('tx_save_button')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(TransactionEditorPage), findsNothing);
    expect(find.textContaining('动效抹茶拿铁'), findsOneWidget);

    // 3) 点击流水 -> Hero 图标飞渡进入账单详情 -> 返回
    final ledgerTxFinder = find.textContaining('动效抹茶拿铁').first;
    await tester.scrollUntilVisible(
      ledgerTxFinder,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(
      tester.element(ledgerTxFinder),
      alignment: 0.35,
    );
    await tester.pump();
    await tester.tap(ledgerTxFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(TransactionDetailPage), findsOneWidget);
    _assertNoForbiddenVisibleText(tester);
    await tester.tap(find.byTooltip('返回'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(TransactionDetailPage), findsNothing);

    // 4) 搜索页跳转 -> 进入详情 -> 返回主页
    final searchBtnFinder = find.byKey(const Key('ledger_search_button'));
    await tester.scrollUntilVisible(
      searchBtnFinder,
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(
      tester.element(searchBtnFinder),
      alignment: 0.0,
    );
    await tester.pump();
    await tester.tap(searchBtnFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(SearchFilterPage), findsOneWidget);
    await tester.enterText(find.byKey(const Key('search_filter_input')), '动效抹茶拿铁');
    await tester.pump(const Duration(milliseconds: 220));
    final searchResultFinder = find.text('动效抹茶拿铁').last;
    await tester.ensureVisible(searchResultFinder);
    await tester.pump();
    await tester.tap(searchResultFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(TransactionDetailPage), findsOneWidget);
    await tester.tap(find.byTooltip('返回'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // 5) 统计页：支出 <-> 收入、月 <-> 年、点击柱条与展开/收起二级分类
    await tester.tap(find.byKey(const Key('ledger_stats_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(StatsPage), findsOneWidget);
    await tester.tap(find.text('收入').first);
    await tester.pump(const Duration(milliseconds: 220));
    await tester.tap(find.text('支出').first);
    await tester.pump(const Duration(milliseconds: 220));
    await tester.tap(find.byKey(const Key('stats_date_filter_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byKey(const Key('stats_date_mode_year')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('stats_date_confirm_year')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('每月收支趋势'), findsOneWidget);
    _assertNoForbiddenVisibleText(tester);

    // 6) 资产页：隐私眼遮罩切换 + 跳转分类管理页折叠展开
    await tester.tap(find.byKey(const Key('stats_back_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('nav_tab_3')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byKey(const Key('accounts_privacy_toggle')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('已隐藏'), findsOneWidget);

    await tester.tap(find.byKey(const Key('open_categories_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(CategoriesPage), findsOneWidget);
    await tester.tap(find.byIcon(Icons.expand_less_rounded).first);
    await tester.pump(const Duration(milliseconds: 220));
    await tester.tap(find.textContaining('收入分类'));
    await tester.pump(const Duration(milliseconds: 220));
    _assertNoForbiddenVisibleText(tester);
    // F10/F12：返回钮已统一为 TreazureBackButton（Tooltip「返回」）。
    await tester.tap(find.byTooltip('返回'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // 资产 -> E5 选择账户类型 -> 新建账户页再返回
    await tester.tap(find.byKey(const Key('accounts_add_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('accounts_create_type_sheet')), findsOneWidget);
    await tester.tap(find.byKey(const Key('accounts_create_type_funds')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(AccountEditorPage), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // 7) 我的 -> 登录页：登录/注册滑动胶囊 + 服务器地址折叠展开
    await tester.tap(find.byKey(const Key('accounts_profile_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    final guestLogin = find.byKey(const Key('mine_guest_login_button'));
    await tester.ensureVisible(guestLogin);
    await tester.pumpAndSettle();
    expect(guestLogin.hitTestable(), findsOneWidget);
    await tester.tap(guestLogin);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(AuthPage), findsOneWidget);
    await tester.tap(find.text('注册新账号'));
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.byKey(const Key('auth_display_name_field')), findsOneWidget);
    await tester.tap(find.text('服务器地址与连通性'));
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('测试连接'), findsOneWidget);
    _assertNoForbiddenVisibleText(tester);
    // F10/F12：返回钮已统一为 TreazureBackButton（Tooltip「返回」）。
    await tester.tap(find.byTooltip('返回'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
