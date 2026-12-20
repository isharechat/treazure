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
import 'package:treazure/domain/ledger/ledger_exceptions.dart';
import 'package:treazure/domain/ledger/ledger_rules.dart';
import 'package:treazure/domain/sync/auth_models.dart';
import 'package:treazure/domain/sync/sync_api.dart';
import 'package:treazure/domain/sync/sync_models.dart';
import 'package:treazure/ui/pages/account_editor_page.dart';
import 'package:treazure/ui/pages/accounts_page.dart';
import 'package:treazure/ui/pages/stats_page.dart';
import 'package:treazure/ui/theme/treazure_theme.dart';
import 'package:treazure/ui/widgets/luo_xiaohei_assets.dart';
import 'package:treazure/ui/widgets/tactile_components.dart';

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

class _NoopAuthApi implements AuthBookApi {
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
_buildEnv() async {
  final dir = Directory.systemTemp.createTempSync('treazure_f06_f09_');
  final storage = InMemorySessionStorage();
  await storage.save(const SessionSnapshot(deviceId: 'dev-f06-f09'));
  final tokenStore = PersistentSyncTokenStore(storage);
  final manager = _MemDbManager();
  final log = LocalStructuredLog(Directory('${dir.path}/logs'));
  final syncApi = _NoopSyncApi();
  final engine = SyncEngine(
    api: syncApi,
    databases: LocalDatabaseProvider(manager),
    openRegistry: manager.openRegistry,
    log: log,
    deviceId: 'dev-f06-f09',
  );
  final controller = TreazureController(
    sessionStorage: storage,
    tokenStore: tokenStore,
    dbManager: manager,
    syncApi: syncApi,
    authBookApi: _NoopAuthApi(),
    syncEngine: engine,
    log: log,
    bookFileProvider: (u, b) async => File('${dir.path}/$u-$b.sqlite'),
    previewFileProvider: (u, b) async =>
        File('${dir.path}/$u-$b-preview.sqlite'),
  );
  await controller.initialize(autoSync: false);
  return (controller: controller, manager: manager, dir: dir);
}

Widget _app(Widget home, {ThemeMode themeMode = ThemeMode.light}) =>
    MaterialApp(
      theme: buildTreazureMaterialTheme(TreazureTheme.light),
      darkTheme: buildTreazureMaterialTheme(TreazureTheme.dark),
      themeMode: themeMode,
      home: home,
    );

void main() {
  group('F07 · 「已用本期收入」6 态纯整数计算规则', () {
    test('覆盖全部 6 态与隐私掩码', () {
      // 1. 正常（一位小数 46.5%）
      final normal = StatsExpenseRatioDisplay.compute(
        incomeTotal: 1200000,
        expenseTotal: 557950,
        currency: 'CNY',
        masked: false,
      );
      expect(normal.showBar, isTrue);
      expect(normal.isOverIncome, isFalse);
      expect(normal.leadingText, '已用本期收入');
      expect(normal.labelText, '46.5%');
      expect(normal.barFactor, closeTo(557950 / 1200000, 1e-6));

      // 2. 刚好用完（100%）
      final full = StatsExpenseRatioDisplay.compute(
        incomeTotal: 1200000,
        expenseTotal: 1200000,
        currency: 'CNY',
        masked: false,
      );
      expect(full.showBar, isTrue);
      expect(full.isOverIncome, isFalse);
      expect(full.labelText, '100%');
      expect(full.barFactor, 1.0);

      // 3. 支出超出收入（条填满 + 超出金额 + 掩码）
      final over = StatsExpenseRatioDisplay.compute(
        incomeTotal: 500000,
        expenseTotal: 650000,
        currency: 'CNY',
        masked: false,
      );
      expect(over.showBar, isTrue);
      expect(over.isOverIncome, isTrue);
      expect(over.barFactor, 1.0);
      expect(over.leadingText, isNull);
      expect(over.labelText, '支出超出收入 ¥ 1,500.00');

      final overMasked = StatsExpenseRatioDisplay.compute(
        incomeTotal: 500000,
        expenseTotal: 650000,
        currency: 'CNY',
        masked: true,
      );
      expect(overMasked.labelText, '支出超出收入 ****');

      // 4. 有收入无支出（0%，barFactor == 0.0）
      final zeroExp = StatsExpenseRatioDisplay.compute(
        incomeTotal: 1200000,
        expenseTotal: 0,
        currency: 'CNY',
        masked: false,
      );
      expect(zeroExp.showBar, isTrue);
      expect(zeroExp.barFactor, 0.0);
      expect(zeroExp.labelText, '0%');

      // 5. 无收入有支出（隐藏进度条 + 本期支出 + 掩码）
      final noInc = StatsExpenseRatioDisplay.compute(
        incomeTotal: 0,
        expenseTotal: 120000,
        currency: 'CNY',
        masked: false,
      );
      expect(noInc.showBar, isFalse);
      expect(noInc.labelText, '本期支出 ¥ 1,200.00');

      final noIncMasked = StatsExpenseRatioDisplay.compute(
        incomeTotal: 0,
        expenseTotal: 120000,
        currency: 'CNY',
        masked: true,
      );
      expect(noIncMasked.showBar, isFalse);
      expect(noIncMasked.labelText, '本期支出 ****');

      // 6. 无收入无支出（隐藏进度条 + 本期暂无收支）
      final empty = StatsExpenseRatioDisplay.compute(
        incomeTotal: 0,
        expenseTotal: 0,
        currency: 'CNY',
        masked: false,
      );
      expect(empty.showBar, isFalse);
      expect(empty.labelText, '本期暂无收支');
    });
  });

  testWidgets('F06 & F07 · 统计页隐私掩码全覆盖、无账本空态、顶栏 38px 与 6 态渲染', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(_buildEnv);
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    // 无账本态
    await tester.pumpWidget(_app(StatsPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('stats_empty_book_card')), findsOneWidget);
    expect(
      tester.getRect(find.byKey(const Key('stats_back_button'))).height,
      38.0,
    );
    expect(
      tester.getRect(find.byKey(const Key('stats_date_filter_button'))).height,
      38.0,
    );
    expect(
      tester
          .getRect(find.byKey(const Key('stats_filter_drawer_button')))
          .height,
      38.0,
    );

    // 创建账本（无收支 -> 隐藏进度条，显示「本期暂无收支」）
    final now = DateTime.now();
    await tester.runAsync(() async {
      await env.controller.createBook(
        name: '统计隐私测试',
        currency: 'CNY',
        defaultAccountName: '零钱',
        autoSync: false,
      );
    });
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byKey(const Key('stats_empty_book_card')), findsNothing);
    expect(find.byKey(const Key('stats_expense_ratio_bar')), findsNothing);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('stats_expense_ratio_label')))
          .data,
      '本期暂无收支',
    );

    // 记入收入 5000.00 + 支出 6500.00 -> 支出超出收入 ¥ 1,500.00
    await tester.runAsync(() async {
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
        amount: 500000,
        categoryId: incCat.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          5,
          10,
          0,
        ).millisecondsSinceEpoch,
        note: '稿费',
      );
      await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 650000,
        categoryId: expCat.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          6,
          12,
          0,
        ).millisecondsSinceEpoch,
        note: '大额支出',
      );
    });
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byKey(const Key('stats_expense_ratio_bar')), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('stats_expense_ratio_label')))
          .data,
      '支出超出收入 ¥ 1,500.00',
    );

    // 展开分类排行首行，再开启隐私掩码，断言全页无明文金额泄露
    await tester.scrollUntilVisible(
      find.byKey(const Key('stats_category_ranking_card')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    final firstRank = find
        .byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key as ValueKey<String>).value.startsWith('stats_rank_row_'),
        )
        .first;
    await tester.tap(firstRank);
    await tester.pumpAndSettle();
    expect(find.textContaining('6,500.00'), findsWidgets);

    await tester.runAsync(() => env.controller.togglePrivacyMasked());
    await tester.pumpAndSettle();

    expect(find.textContaining('6,500.00'), findsNothing);
    expect(find.textContaining('5,000.00'), findsNothing);
    expect(find.textContaining('1,500.00'), findsNothing);
    expect(find.text('****'), findsWidgets);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('stats_expense_ratio_label')))
          .data,
      '支出超出收入 ****',
    );

    // 核对只读账本 Hero readOnly 透传
    final bookId = env.controller.activeBookId!;
    await tester.runAsync(() async {
      final db = await env.manager.openBook(
        env.controller.currentUserId,
        bookId,
      );
      await db.update(db.syncStates).write(
        const SyncStatesCompanion(
          membershipStatus: Value(MembershipStatus.removed),
        ),
      );
      await env.controller.reloadActiveBook();
    });
    await tester.pumpAndSettle();
    expect(env.controller.isReadOnlyBook, isTrue);
    final hero = tester.widget<NotchedMascotHeroCard>(
      find.byType(NotchedMascotHeroCard),
    );
    expect(hero.readOnly, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('F08 · 已删账户迁移闭环（不自迁移）、新建态隐藏迁移卡、深色模式 + 按钮对比度与中文返回', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(_buildEnv);
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    late String deletedAccId;
    late String keepAccId;
    await tester.runAsync(() async {
      await env.controller.createBook(
        name: '资产迁移测试',
        currency: 'CNY',
        defaultAccountName: '保留储蓄卡',
        initialBalanceMinorUnits: 100000,
        autoSync: false,
      );
      keepAccId = env.controller.activeAccounts.first.id;
      deletedAccId = await env.controller.createAccount(
        name: '旧零钱卡',
        accountType: 'DEBIT',
        currency: 'CNY',
        initialBalance: 50000,
      );
      final expCat = env.controller
          .topCategoriesForTxType(CategoryTxType.expense)
          .first;
      await env.controller.createTransaction(
        accountId: deletedAccId,
        txType: TxType.expense,
        amount: 3500,
        categoryId: expCat.id,
        occurredAtMs: DateTime.now().millisecondsSinceEpoch,
        note: '待迁移午餐',
      );
      await env.controller.softDeleteAccount(deletedAccId);
    });

    // 1. 深色模式下渲染资产页：校验 + 图标颜色为 TreazureTheme.dark.ink（非硬编码 #3A2416）
    await tester.pumpWidget(
      _app(AccountsPage(controller: env.controller), themeMode: ThemeMode.dark),
    );
    await tester.pump(const Duration(milliseconds: 250));
    final addIcon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const Key('accounts_add_button')),
        matching: find.byIcon(Icons.add_rounded),
      ),
    );
    expect(addIcon.color, TreazureTheme.dark.ink);

    // 纯 CNY 账本 Hero 胶囊文案为「转账」
    expect(find.text('转账'), findsOneWidget);
    expect(find.text('跨币种转账'), findsNothing);

    // 2. 新建账户态（ex == null）不显示无动作的已删账户迁移红卡，且返回钮为 TreazureBackButton（中文「返回」）
    await tester.tap(find.byKey(const Key('accounts_add_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byKey(const Key('accounts_create_type_funds')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AccountEditorPage), findsOneWidget);
    expect(find.byKey(const Key('account_deleted_migration_card')), findsNothing);
    expect(find.byType(TreazureBackButton), findsOneWidget);
    expect(find.byTooltip('返回'), findsOneWidget);
    expect(find.byTooltip('Back'), findsNothing);
    await tester.tap(find.byType(TreazureBackButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // 3. 点击资产页已删账户迁移红卡 -> 弹出目标有效账户选择抽屉 -> 选择「保留储蓄卡」完成迁移且红卡消失
    expect(
      find.byKey(const Key('accounts_deleted_migration_banner')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const Key('accounts_deleted_migration_banner')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.byKey(const Key('accounts_deleted_migration_sheet')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(Key('migrate_target_account_$keepAccId')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      find.byKey(const Key('accounts_deleted_migration_banner')),
      findsNothing,
    );
    expect(env.controller.deletedAccountsWithTransactions(), isEmpty);
    expect(
      env.controller.activeTransactions.every((t) => t.accountId == keepAccId),
      isTrue,
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('F09 · E5 信用卡分流、可用额度预览、每月还款日持久化与顶栏同步冲突徽标', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(_buildEnv);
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
        name: '信用卡与徽标测试',
        currency: 'CNY',
        defaultAccountName: '微信钱包',
        initialBalanceMinorUnits: 50000,
        autoSync: false,
      );
      // 控制器层校验非法 repaymentDay 被拒绝
      await expectLater(
        env.controller.createAccount(
          name: '坏还款日卡',
          accountType: 'CREDIT',
          currency: 'CNY',
          repaymentDay: 32,
        ),
        throwsA(isA<LedgerValidationException>()),
      );
    });

    await tester.pumpWidget(_app(AccountsPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 250));

    // 点 + 弹 E5 -> 选择「信用卡」-> 填写名称、总额度、每月还款日并保存
    await tester.tap(find.byKey(const Key('accounts_add_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('accounts_create_type_sheet')), findsOneWidget);
    await tester.tap(find.byKey(const Key('accounts_create_type_credit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(AccountEditorPage), findsOneWidget);
    expect(find.byKey(const Key('account_credit_limit_field')), findsOneWidget);
    expect(
      find.byKey(const Key('account_available_credit_preview')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('account_repayment_day_field')),
      findsOneWidget,
    );
    expect(find.textContaining('本额度'), findsNothing);

    await tester.enterText(
      find.byKey(const Key('account_name_field')),
      '招行信用卡',
    );
    await tester.enterText(
      find.byKey(const Key('account_credit_limit_field')),
      '20000',
    );
    await tester.enterText(
      find.byKey(const Key('account_repayment_day_field')),
      '5',
    );
    await tester.pump();
    expect(
      find.descendant(
        of: find.byKey(const Key('account_available_credit_preview')),
        matching: find.text('¥ 20,000.00'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('account_save_button')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(AccountEditorPage), findsNothing);
    final credit = env.controller.activeAccounts.firstWhere(
      (a) => a.name == '招行信用卡',
    );
    expect(credit.accountType, 'CREDIT');
    expect(credit.creditLimit, 2000000);
    expect(credit.repaymentDay, 5);
    expect(find.text('每月 5 日还款'), findsOneWidget);

    // 控制器层校验 updateAccount 更新与清空 repaymentDay / creditLimit
    await tester.runAsync(() async {
      await env.controller.updateAccount(
        credit.id,
        repaymentDay: 18,
      );
      expect(
        env.controller.activeAccounts
            .firstWhere((a) => a.id == credit.id)
            .repaymentDay,
        18,
      );
      await env.controller.updateAccount(
        credit.id,
        clearCreditLimit: true,
        clearRepaymentDay: true,
      );
      final cleared = env.controller.activeAccounts.firstWhere(
        (a) => a.id == credit.id,
      );
      expect(cleared.creditLimit, isNull);
      expect(cleared.repaymentDay, isNull);
    });
    await tester.pump(const Duration(milliseconds: 200));

    // 通过「设置额度」底部抽屉重新设置额度，确认使用 TreazureBottomSheetShell 且无「本额度」错字
    expect(find.byKey(const Key('credit_limit_set_button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('credit_limit_set_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('credit_limit_sheet')), findsOneWidget);
    expect(find.textContaining('本额度'), findsNothing);
    await tester.enterText(
      find.byKey(const Key('credit_limit_sheet_field')),
      '15000',
    );
    await tester.tap(find.byKey(const Key('credit_limit_sheet_save_button')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('credit_limit_sheet')), findsNothing);
    expect(
      env.controller.activeAccounts
          .firstWhere((a) => a.id == credit.id)
          .creditLimit,
      1500000,
    );

    // 注入一条 OPEN 冲突工单 -> 验证资产页个人图标展示 Badge.count(count: 1)
    await tester.runAsync(() async {
      final db = await env.manager.openBook(
        env.controller.currentUserId,
        env.controller.activeBookId!,
      );
      await db.into(db.syncConflicts).insert(
        SyncConflictsCompanion.insert(
          id: 'conflict-1',
          entity: 'transactions',
          rowId: 'tx-1',
          kind: ConflictKind.gone,
          state: ConflictState.open,
          baseVersion: 1,
          localRowJson: '{}',
          openedAtMs: 1,
          serverUpdatedAtMs: 1,
        ),
      );
      await env.controller.reloadActiveBook();
    });
    await tester.pump(const Duration(milliseconds: 200));

    final badgeFinder = find.descendant(
      of: find.byKey(const Key('accounts_profile_button')),
      matching: find.byType(Badge),
    );
    expect(badgeFinder, findsOneWidget);
    final badge = tester.widget<Badge>(badgeFinder);
    expect(badge.isLabelVisible, isTrue);
    expect(
      find.descendant(of: badgeFinder, matching: find.text('1')),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
