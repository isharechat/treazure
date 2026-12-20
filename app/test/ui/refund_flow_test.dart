import 'dart:io';

import 'package:drift/drift.dart' as drift show Value;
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
import 'package:treazure/ui/pages/ledger_home_page.dart';
import 'package:treazure/ui/pages/stats_page.dart';
import 'package:treazure/ui/pages/transaction_detail_page.dart';
import 'package:treazure/ui/theme/treazure_theme.dart';
import 'package:treazure/ui/widgets/luo_xiaohei_assets.dart';
import 'package:treazure/ui/widgets/money_widgets.dart';
import 'package:treazure/ui/widgets/tactile_components.dart';
import 'package:treazure/ui/widgets/transaction_row.dart';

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
    // 保留内存库实例以支持只读副本重开测试。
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
_buildController() async {
  final dir = Directory.systemTemp.createTempSync('treazure_refund_');
  final storage = InMemorySessionStorage();
  await storage.save(const SessionSnapshot(deviceId: 'dev-refund'));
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
    deviceId: 'dev-refund',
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

void main() {
  testWidgets('部分退款与全额退款：独立流水、净支出标记、账户余额与超额拦截', (tester) async {
    final env = await tester.runAsync(() => _buildController());
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    final now = DateTime.now();
    final day1 = DateTime(now.year, now.month, 1, 10, 0);
    final day2 = DateTime(now.year, now.month, 2, 14, 30);
    final day3 = DateTime(now.year, now.month, 3, 16, 0);

    late String origId;
    late String partialRefundId;
    late String accountId;

    await tester.runAsync(() async {
      await env.controller.createBook(
        name: '退款回归账本',
        currency: 'CNY',
        defaultAccountName: '招商银行',
        initialBalanceMinorUnits: 100000,
        autoSync: false,
      );
      final acc = env.controller.activeAccounts.first;
      accountId = acc.id;
      final cat = env.controller.activeCategories.first;

      origId = await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 10000,
        categoryId: cat.id,
        occurredAtMs: day1.millisecondsSinceEpoch,
        note: '运动跑鞋',
      );
      partialRefundId = await env.controller.createRefundTransaction(
        originalTxId: origId,
        amount: 3000,
        occurredAtMs: day2.millisecondsSinceEpoch,
        note: '退差价',
      );
    });

    // 余额重算：1000.00 - 100.00 + 30.00 = 930.00
    expect(env.controller.accountBalances[accountId], 93000);
    final origView = env.controller.transactionViewById(origId)!;
    expect(origView.isPartiallyRefunded, isTrue);
    expect(origView.isFullyRefunded, isFalse);
    expect(origView.netExpenseAmount, 7000);
    expect(origView.refundableRemaining, 7000);

    // 空退款备注不是原支出备注；显式清空应移除第二行。
    await tester.runAsync(() async {
      final id = await env.controller.createRefundTransaction(
        originalTxId: origId,
        amount: 1,
        occurredAtMs: day2.millisecondsSinceEpoch,
        note: '  ',
      );
      expect(env.controller.transactionViewById(id)!.row.note, isNull);
      await env.controller.updateRefundTransaction(
        refundTxId: id,
        amount: 1,
        occurredAtMs: day2.millisecondsSinceEpoch,
        accountId: accountId,
        note: '仅供测试',
      );
      await env.controller.updateRefundTransaction(
        refundTxId: id,
        amount: 1,
        occurredAtMs: day2.millisecondsSinceEpoch,
        accountId: accountId,
        note: '',
      );
      expect(env.controller.transactionViewById(id)!.row.note, isNull);
      await env.controller.softDeleteTransaction(id);
      expect(
        env.controller.transactionViewById(origId)!.refundableRemaining,
        7000,
      );
    });

    // 超额退款必须被拦截
    await tester.runAsync(() async {
      await expectLater(
        env.controller.createRefundTransaction(
          originalTxId: origId,
          amount: 7001,
          occurredAtMs: day3.millisecondsSinceEpoch,
        ),
        throwsArgumentError,
      );
    });

    // 渲染明细页：原支出显示净支出 -¥ 70.00 + 已退 ¥ 30.00；退款行灰色金额不带 +
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: LedgerHomePage(
            controller: env.controller,
            onOpenSyncTab: () {},
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('退差价'), findsOneWidget);
    expect(find.text('运动跑鞋'), findsOneWidget);
    expect(find.text('已退 ¥ 30.00'), findsOneWidget);

    final refundAmountWidget = tester.widget<MoneyText>(
      find.byKey(Key('tx_row_amount_$partialRefundId')),
    );
    expect(refundAmountWidget.signed, isFalse);
    expect(refundAmountWidget.color, TreazureTheme.light.inkSoft);
    expect(refundAmountWidget.minorUnits, 3000);

    final origAmountWidget = tester.widget<MoneyText>(
      find.byKey(Key('tx_row_amount_$origId')),
    );
    expect(origAmountWidget.minorUnits, -7000);

    // 补记剩余 70.00 -> 全额退款
    await tester.runAsync(() async {
      await env.controller.createRefundTransaction(
        originalTxId: origId,
        amount: 7000,
        occurredAtMs: day3.millisecondsSinceEpoch,
        note: '退货全额退回',
      );
    });
    await tester.pump(const Duration(milliseconds: 200));

    expect(env.controller.accountBalances[accountId], 100000);
    final fullOrigView = env.controller.transactionViewById(origId)!;
    expect(fullOrigView.isFullyRefunded, isTrue);
    expect(fullOrigView.netExpenseAmount, 0);
    expect(fullOrigView.refundableRemaining, 0);

    // 插入 day3 退款后，day1 原支出被推至首屏下方，需真实滚动触达后再断言全额退款标记与净支出 0
    await tester.scrollUntilVisible(
      find.text('全额退款'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('全额退款'), findsOneWidget);
    final fullOrigAmountWidget = tester.widget<MoneyText>(
      find.byKey(Key('tx_row_amount_$origId')),
    );
    expect(fullOrigAmountWidget.minorUnits, 0);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('跨月退款全期原单净额口径：原单按全期净额化、跨月全退净额 0、账户余额实算回款、收入不含退款（ADR-0002）', () async {
    final env = await _buildController();
    addTearDown(() async {
      env.controller.dispose();
      await env.manager.closeAll();
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });
    final c = env.controller;
    await c.createBook(
      name: '跨月口径',
      currency: 'CNY',
      defaultAccountName: '现金',
      initialBalanceMinorUnits: 1000000,
      autoSync: false,
    );
    final acc = c.activeAccounts.first;

    final purchase = await c.createTransaction(
      accountId: acc.id,
      txType: TxType.expense,
      amount: 2850,
      occurredAtMs: DateTime(2026, 12, 20, 12).millisecondsSinceEpoch,
    );
    expect(c.accountBalances[acc.id], 997150);

    final refund = await c.createRefundTransaction(
      originalTxId: purchase,
      amount: 1000,
      occurredAtMs: DateTime(2027, 1, 15, 12).millisecondsSinceEpoch,
    );

    final p = c.transactionViewById(purchase)!;
    final r = c.transactionViewById(refund)!;
    // ADR-0002：原单统一按全期退款净额化，退款行本身净支出为 0 且不计入收入，账户余额按回款实算。
    expect(p.netExpenseAmount, 1850);
    expect(p.refundedAmount, 1000);
    expect(p.refundableRemaining, 1850);
    expect(p.isPartiallyRefunded, isTrue);
    expect(p.isFullyRefunded, isFalse);
    expect(r.isRefund, isTrue);
    expect(r.netExpenseAmount, 0);
    expect(c.accountBalances[acc.id], 998150);
    expect(c.buildTransactionViews(filterTxType: TxType.income), isEmpty);

    // 超额退款按全期剩余可退余额拦截（剩余 1850）。
    await expectLater(
      c.createRefundTransaction(
        originalTxId: purchase,
        amount: 2000,
        occurredAtMs: DateTime(2027, 1, 20, 12).millisecondsSinceEpoch,
      ),
      throwsA(isA<ArgumentError>()),
    );

    // 跨月补退剩余 1850 -> 全额退款：原单净额归零，账户实时余额全额回款。
    await c.createRefundTransaction(
      originalTxId: purchase,
      amount: 1850,
      occurredAtMs: DateTime(2027, 1, 20, 12).millisecondsSinceEpoch,
    );
    final pFull = c.transactionViewById(purchase)!;
    expect(pFull.isFullyRefunded, isTrue);
    expect(pFull.refundedAmount, 2850);
    expect(pFull.netExpenseAmount, 0);
    expect(pFull.refundableRemaining, 0);
    expect(c.accountBalances[acc.id], 1000000);

    // 同月退款同样按全期净额化，账户余额精确扣除净流出。
    final same = await c.createTransaction(
      accountId: acc.id,
      txType: TxType.expense,
      amount: 500,
      occurredAtMs: DateTime(2026, 12, 5, 12).millisecondsSinceEpoch,
    );
    await c.createRefundTransaction(
      originalTxId: same,
      amount: 200,
      occurredAtMs: DateTime(2026, 12, 25, 12).millisecondsSinceEpoch,
    );
    expect(c.transactionViewById(same)!.netExpenseAmount, 300);
    expect(c.transactionViewById(same)!.refundedAmount, 200);
    expect(c.accountBalances[acc.id], 999700);
  });

  testWidgets('跨月全额退款原单展示：列表行与详情页恒显 ¥ 0.00 + 全额退款，且回款账户实时余额准确（ADR-0002）', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildController());
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    late String origId;
    late String refundId;
    late String payAccId;
    late String refundAccId;

    await tester.runAsync(() async {
      final c = env.controller;
      await c.createBook(
        name: '跨月全退展示',
        currency: 'CNY',
        defaultAccountName: '招商银行',
        initialBalanceMinorUnits: 100000,
        autoSync: false,
      );
      payAccId = c.activeAccounts.first.id;
      refundAccId = await c.createAccount(
        name: '支付宝',
        accountType: 'EWALLET',
        currency: 'CNY',
        initialBalance: 50000,
      );
      final expCat = c.topCategoriesForTxType(CategoryTxType.expense).first;

      origId = await c.createTransaction(
        accountId: payAccId,
        txType: TxType.expense,
        amount: 8800,
        categoryId: expCat.id,
        occurredAtMs: DateTime(2026, 12, 28, 12).millisecondsSinceEpoch,
        note: '跨月退货外套',
      );
      refundId = await c.createRefundTransaction(
        originalTxId: origId,
        accountId: refundAccId,
        amount: 8800,
        occurredAtMs: DateTime(2027, 1, 5, 12).millisecondsSinceEpoch,
        note: '退回支付宝',
      );
    });

    final c = env.controller;
    final origView = c.transactionViewById(origId)!;
    expect(origView.isFullyRefunded, isTrue);
    expect(origView.netExpenseAmount, 0);
    // 账户实时余额：原付款账户扣款 8800，到账账户回款 8800。
    expect(c.accountBalances[payAccId], 91200);
    expect(c.accountBalances[refundAccId], 58800);

    // 1. TreazureTransactionRow：跨月全额退款原单恒显 ¥ 0.00 + 全额退款徽标。
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: TreazureTransactionRow(
            item: origView,
            readOnly: false,
            privacyMasked: false,
            actorName: '测试',
            isSharedBook: false,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('全额退款'), findsOneWidget);
    final rowMoney = tester.widget<MoneyText>(
      find.byKey(Key('tx_row_amount_$origId')),
    );
    expect(rowMoney.minorUnits, 0);
    expect(rowMoney.currency, 'CNY');
    expect(rowMoney.signed, isFalse);
    expect(rowMoney.color, TreazureTheme.light.inkSoft);
    expect(
      find.descendant(
        of: find.byKey(Key('tx_row_amount_$origId')),
        matching: find.textContaining('0.00', findRichText: true),
      ),
      findsOneWidget,
    );

    // 2. 原单详情页：顶卡金额恒显 ¥ 0.00 且灰色弱化，禁止再记退款。
    await tester.pumpWidget(
      _app(
        TransactionDetailPage(
          controller: c,
          transactionId: origId,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    final detailMoney = tester.widget<MoneyText>(
      find.byKey(const Key('tx_detail_amount')),
    );
    expect(detailMoney.minorUnits, 0);
    expect(detailMoney.currency, 'CNY');
    expect(detailMoney.signed, isFalse);
    expect(detailMoney.color, TreazureTheme.light.inkSoft);
    expect(
      find.descendant(
        of: find.byKey(const Key('tx_detail_amount')),
        matching: find.textContaining('0.00', findRichText: true),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('tx_detail_refund_button')), findsNothing);

    // 3. 退款详情页的「关联原账单」行：同样恒显 ¥ 0.00 + 全额退款。
    await tester.pumpWidget(
      _app(
        TransactionDetailPage(
          controller: c,
          transactionId: refundId,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    final relatedOrig = find.byKey(Key('detail_related_tx_$origId'));
    await tester.scrollUntilVisible(
      relatedOrig,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(
      find.descendant(of: relatedOrig, matching: find.text('全额退款')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<MoneyText>(
            find.descendant(
              of: relatedOrig,
              matching: find.byKey(Key('tx_row_amount_$origId')),
            ),
          )
          .minorUnits,
      0,
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('信用卡额度：CREDIT 可设可空正额度、其余类型拒绝；CREDIT 期初可为负（M5/M8）', () async {
    final env = await _buildController();
    addTearDown(() async {
      env.controller.dispose();
      await env.manager.closeAll();
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });
    final c = env.controller;
    await c.createBook(
      name: '额度',
      currency: 'CNY',
      defaultAccountName: '现金',
      autoSync: false,
    );

    final credit = await c.createAccount(
      name: '信用卡',
      accountType: 'CREDIT',
      currency: 'CNY',
      initialBalance: -153850,
      creditLimit: 2000000,
    );
    final row = c.accountById(credit)!;
    expect(row.creditLimit, 2000000);
    expect(row.initialBalance, -153850);

    await c.updateAccount(credit, creditLimit: 4000000);
    expect(c.accountById(credit)!.creditLimit, 4000000);

    await expectLater(
      c.createAccount(
        name: '借记卡',
        accountType: 'DEBIT',
        currency: 'CNY',
        creditLimit: 100,
      ),
      throwsA(isA<LedgerValidationException>()),
    );
    await expectLater(
      c.createAccount(
        name: '信用卡二',
        accountType: 'CREDIT',
        currency: 'CNY',
        creditLimit: 0,
      ),
      throwsA(isA<LedgerValidationException>()),
    );
    await expectLater(
      c.createAccount(
        name: '借记卡二',
        accountType: 'DEBIT',
        currency: 'CNY',
        initialBalance: -1,
      ),
      throwsA(isA<LedgerValidationException>()),
    );
  });

  testWidgets('跨日退款按到账时间倒序排列、不计入收入，且详情共用模板无同步状态并支持同款流水行互跳', (tester) async {
    final env = await tester.runAsync(() => _buildController());
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    final now = DateTime.now();
    final day1 = DateTime(now.year, now.month, 1, 9, 0);
    final day2 = DateTime(now.year, now.month, 2, 12, 0);
    final day3 = DateTime(now.year, now.month, 3, 18, 0);

    late String origId;
    late String midId;
    late String refundId;

    await tester.runAsync(() async {
      await env.controller.createBook(
        name: '跨日退款账本',
        currency: 'CNY',
        defaultAccountName: '支付宝',
        initialBalanceMinorUnits: 50000,
        autoSync: false,
      );
      final acc = env.controller.activeAccounts.first;
      final cat = env.controller.activeCategories.first;

      origId = await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 12000,
        categoryId: cat.id,
        occurredAtMs: day1.millisecondsSinceEpoch,
        note: '蓝牙耳机',
      );
      midId = await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 2000,
        categoryId: cat.id,
        occurredAtMs: day2.millisecondsSinceEpoch,
        note: '工作午餐',
      );
      refundId = await env.controller.createRefundTransaction(
        originalTxId: origId,
        amount: 4000,
        occurredAtMs: day3.millisecondsSinceEpoch,
        note: '耳机保价退回',
      );
    });

    // 按到账/发生时间倒序：day3 退款 -> day2 午餐 -> day1 耳机
    final ordered = env.controller.transactionViewsForMonth(
      now.year,
      now.month,
    );
    expect(ordered.map((e) => e.row.id).toList(), [refundId, midId, origId]);

    // 退款不算收入：收入筛选返回空
    final incomeViews = env.controller.buildTransactionViews(
      filterTxType: TxType.income,
    );
    expect(incomeViews, isEmpty);

    // 统计页：收入统计排除退款，支出统计按净支出 80.00 + 20.00 = 100.00（MoneyText 含 WidgetSpan，按组件金额核验）
    await tester.pumpWidget(_app(StatsPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      find.byWidgetPredicate(
        (w) => w is MoneyText && w.minorUnits == 10000 && w.currency == 'CNY',
      ),
      findsWidgets,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is MoneyText && w.minorUnits == 14000 && w.currency == 'CNY',
      ),
      findsNothing,
    );
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('stats_breakdown_type_toggle')),
        matching: find.text('收入'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.textContaining('当前周期暂无'), findsOneWidget);

    // 详情页：原支出与退款共用模板、移除同步状态、关联入口复用 TreazureTransactionRow 且可互跳
    await tester.pumpWidget(
      _app(
        TransactionDetailPage(
          controller: env.controller,
          transactionId: origId,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('账单详情'), findsOneWidget);
    expect(find.textContaining('待上传'), findsNothing);
    expect(find.textContaining('已同步'), findsNothing);
    expect(find.text('原支出 ¥ 120.00'), findsOneWidget);

    // 真实滚动至详情底部的「退款记录」区，再断言标题与关联退款行
    final detailScrollable = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.text('退款记录'),
      200,
      scrollable: detailScrollable,
    );
    expect(find.text('退款记录'), findsOneWidget);

    final relatedRefundFinder = find.byKey(Key('detail_related_tx_$refundId'));
    await tester.scrollUntilVisible(
      relatedRefundFinder,
      200,
      scrollable: detailScrollable,
    );
    expect(relatedRefundFinder, findsOneWidget);
    expect(tester.widget(relatedRefundFinder), isA<TreazureTransactionRow>());

    // 点击关联退款流水行 -> 进入退款详情（共用模板、灰色金额不带 +、无同步状态）
    await tester.ensureVisible(relatedRefundFinder);
    await tester.pump();
    await tester.tap(relatedRefundFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('退款详情'), findsOneWidget);
    expect(find.textContaining('待上传'), findsNothing);
    expect(find.textContaining('已同步'), findsNothing);
    final detailRefundAmount = tester.widget<MoneyText>(
      find.byKey(const Key('tx_detail_amount')),
    );
    expect(detailRefundAmount.signed, isFalse);
    expect(detailRefundAmount.color, TreazureTheme.light.inkSoft);
    expect(detailRefundAmount.minorUnits, 4000);

    // 退款详情同样真实滚动到「关联原账单」，核验同款流水行并互跳回原支出详情
    final refundDetailScrollable = find.byType(Scrollable).last;
    final relatedOrigFinder = find.byKey(Key('detail_related_tx_$origId'));
    await tester.scrollUntilVisible(
      relatedOrigFinder,
      200,
      scrollable: refundDetailScrollable,
    );
    expect(relatedOrigFinder, findsOneWidget);
    expect(tester.widget(relatedOrigFinder), isA<TreazureTransactionRow>());
    await tester.ensureVisible(relatedOrigFinder);
    await tester.pump();
    await tester.tap(relatedOrigFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('账单详情'), findsOneWidget);
    expect(find.text('原支出 ¥ 120.00'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('只读账本禁止记退款且隐藏详情写入动作', (tester) async {
    final env = await tester.runAsync(() => _buildController());
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    late String origId;
    await tester.runAsync(() async {
      await env.controller.createBook(
        name: '只读测试账本',
        currency: 'CNY',
        defaultAccountName: '现金',
        initialBalanceMinorUnits: 30000,
        autoSync: false,
      );
      final acc = env.controller.activeAccounts.first;
      final cat = env.controller.activeCategories.first;
      origId = await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 5000,
        categoryId: cat.id,
        occurredAtMs: DateTime.now().millisecondsSinceEpoch,
        note: '只读账单',
      );
      // 模拟账本进入只读副本状态
      await env.controller.deleteCurrentBook();
    });

    expect(env.controller.isReadOnlyBook, isTrue);

    await tester.runAsync(() async {
      await expectLater(
        env.controller.createRefundTransaction(
          originalTxId: origId,
          amount: 1000,
          occurredAtMs: DateTime.now().millisecondsSinceEpoch,
        ),
        throwsStateError,
      );
    });

    await tester.pumpWidget(
      _app(
        TransactionDetailPage(
          controller: env.controller,
          transactionId: origId,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byKey(const Key('tx_detail_refund_button')), findsNothing);
    expect(find.byKey(const Key('tx_detail_duplicate_button')), findsNothing);
    expect(find.byKey(const Key('tx_detail_delete_button')), findsNothing);
    final editBtn = tester.widget<TactileButton>(
      find.byKey(const Key('tx_detail_edit_button')),
    );
    expect(editBtn.onPressed, isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    '记退款底部抽屉（对齐 node 46:10361 结构）：居中拖柄、左标题右可退、第二行账户/时间/用剩余金额、备注左金额右同行、共享键盘退格清空、外侧点击无写入、小视口软键盘可达、确认保存并刷新净额与多次退款',
    (tester) async {
      tester.view.physicalSize = const Size(390, 869);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final env = await tester.runAsync(() => _buildController());
      if (env == null) fail('init failed');
      addTearDown(() async {
        await tester.runAsync(() async {
          env.controller.dispose();
          await env.manager.closeAll();
        });
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });

      late String origId;
      late String cmbAccId;
      late String alipayAccId;
      late String catName;

      await tester.runAsync(() async {
        await env.controller.createBook(
          name: '退款抽屉测试账本',
          currency: 'CNY',
          defaultAccountName: '招商银行',
          initialBalanceMinorUnits: 100000,
          autoSync: false,
        );
        await env.controller.createAccount(
          name: '支付宝',
          accountType: 'EWALLET',
          currency: 'CNY',
          initialBalance: 50000,
        );
        final cmbAcc = env.controller.activeAccounts.firstWhere(
          (a) => a.name == '招商银行',
        );
        final alipayAcc = env.controller.activeAccounts.firstWhere(
          (a) => a.name == '支付宝',
        );
        cmbAccId = cmbAcc.id;
        alipayAccId = alipayAcc.id;
        final cat = env.controller.activeCategories.first;
        catName = cat.name;

        origId = await env.controller.createTransaction(
          accountId: cmbAcc.id,
          txType: TxType.expense,
          amount: 12000,
          categoryId: cat.id,
          occurredAtMs: DateTime.now()
              .subtract(const Duration(days: 1))
              .millisecondsSinceEpoch,
          note: '降噪耳机',
        );
      });

      await tester.pumpWidget(
        _app(
          TransactionDetailPage(
            controller: env.controller,
            transactionId: origId,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      // 顶部摘要为横向布局（左图标、中一级/二级分类、右金额），无装饰插画；备注与账户在下方属性卡中
      final summaryCard = find.byKey(const Key('tx_detail_summary_card'));
      expect(summaryCard, findsOneWidget);
      expect(find.byType(LuoIllustration), findsNothing);
      final iconFinder = find.byKey(const Key('tx_detail_summary_icon'));
      final catFinder = find.byKey(const Key('tx_detail_summary_category'));
      final amountFinder = find.byKey(const Key('tx_detail_amount'));
      expect(
        find.descendant(of: summaryCard, matching: iconFinder),
        findsOneWidget,
      );
      expect(
        find.descendant(of: summaryCard, matching: find.text(catName)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: summaryCard, matching: amountFinder),
        findsOneWidget,
      );
      final iconRect = tester.getRect(iconFinder);
      final catRect = tester.getRect(catFinder);
      final amountRect = tester.getRect(amountFinder);
      expect(iconRect.right, lessThan(catRect.left));
      expect(catRect.right, lessThanOrEqualTo(amountRect.left));
      expect((iconRect.center.dy - amountRect.center.dy).abs(), lessThan(12.0));
      expect(
        find.descendant(of: summaryCard, matching: find.text('降噪耳机')),
        findsNothing,
      );
      expect(
        find.descendant(of: summaryCard, matching: find.text('招商银行')),
        findsNothing,
      );
      expect(find.text('降噪耳机'), findsOneWidget);
      expect(find.text('招商银行'), findsOneWidget);

      // 真实滚动并点击「记一笔退款」打开贴底抽屉
      final detailScrollable = find.byType(Scrollable).first;
      final refundBtn = find.byKey(const Key('tx_detail_refund_button'));
      await tester.scrollUntilVisible(
        refundBtn,
        200,
        scrollable: detailScrollable,
      );
      await tester.ensureVisible(refundBtn);
      await tester.pump();
      await tester.tap(refundBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));

      // 抽屉贴底且保留详情背景，复用 AmountKeypad，默认预填剩余 120 但未落库
      final sheetFinder = find.byKey(const Key('refund_editor_sheet'));
      expect(sheetFinder, findsOneWidget);
      expect(find.byType(TransactionDetailPage), findsOneWidget);
      final sheetRect = tester.getRect(sheetFinder);
      expect(sheetRect.top, greaterThan(40));
      expect(sheetRect.bottom, closeTo(869, 1.0));

      // 校验 node 46:10361 结构：居中拖柄 -> 标题行左「记退款」右「剩余可退」+ 可访问关闭
      final handleRect = tester.getRect(
        find.byKey(const Key('refund_drag_handle')),
      );
      expect(handleRect.center.dx, closeTo(sheetRect.center.dx, 2.0));

      final headerRect = tester.getRect(
        find.byKey(const Key('refund_header_row')),
      );
      final titleFinder = find.byKey(const Key('refund_sheet_title'));
      final limitFinder = find.byKey(const Key('refund_limit_caption'));
      expect(tester.widget<Text>(titleFinder).data, '记退款');
      expect(tester.widget<Text>(limitFinder).data, '剩余可退 ¥ 120.00');
      expect(
        find.byKey(const Key('refund_editor_close_button')),
        findsOneWidget,
      );
      final titleRect = tester.getRect(titleFinder);
      final limitRect = tester.getRect(limitFinder);
      expect(titleRect.right, lessThan(limitRect.left));
      expect((titleRect.center.dy - limitRect.center.dy).abs(), lessThan(8.0));

      // 第二行：到账账户 / 时间 / 用剩余金额，取消「一半」「清空」两个额外胶囊
      final selectorRect = tester.getRect(
        find.byKey(const Key('refund_selector_wrap')),
      );
      expect(selectorRect.top, greaterThanOrEqualTo(headerRect.bottom));
      expect(find.byKey(const Key('refund_quick_half')), findsNothing);
      expect(find.byKey(const Key('refund_quick_clear')), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const Key('refund_quick_full')),
          matching: find.text('用剩余金额'),
        ),
        findsOneWidget,
      );
      final accRect = tester.getRect(
        find.byKey(const Key('refund_account_chip')),
      );
      final dateRect = tester.getRect(
        find.byKey(const Key('refund_date_chip')),
      );
      final quickFullRect = tester.getRect(
        find.byKey(const Key('refund_quick_full')),
      );
      expect(accRect.size, dateRect.size);
      expect(accRect.size, quickFullRect.size);
      expect(accRect.height, 36);
      expect(dateRect.left - accRect.right, 13);
      expect(quickFullRect.left - dateRect.right, 13);
      expect(find.byIcon(Icons.bolt_rounded), findsNothing);
      expect(accRect.left, lessThan(dateRect.left));
      expect(dateRect.left, lessThan(quickFullRect.left));

      // 备注（左）与金额（右）同一行，下方紧接共享 AmountKeypad
      final noteAmountRowRect = tester.getRect(
        find.byKey(const Key('refund_note_amount_row')),
      );
      final noteRect = tester.getRect(
        find.byKey(const Key('refund_note_container')),
      );
      final amountBoxRect = tester.getRect(
        find.byKey(const Key('refund_amount_box')),
      );
      expect(noteRect.right, lessThanOrEqualTo(amountBoxRect.left));
      expect(
        (noteRect.center.dy - amountBoxRect.center.dy).abs(),
        lessThan(10.0),
      );

      final keypadFinder = find.byKey(const Key('refund_amount_keypad'));
      expect(keypadFinder, findsOneWidget);
      expect(tester.widget(keypadFinder), isA<AmountKeypad>());
      expect(
        tester
            .widget<Text>(find.byKey(const Key('refund_amount_display')))
            .data,
        '120',
      );
      expect(env.controller.activeTransactions, hasLength(1));
      expect(env.controller.accountBalances[cmbAccId], 88000);

      // 校验间距：第二行选择项 -> 备注金额行约 8px，备注金额行 -> 第一排按键约 28px
      final firstKeyTileFinder = find
          .ancestor(
            of: find.descendant(of: keypadFinder, matching: find.text('1')),
            matching: find.byType(GestureDetector),
          )
          .first;
      final firstKeyRect = tester.getRect(firstKeyTileFinder);
      expect(noteAmountRowRect.top - selectorRect.bottom, closeTo(8, 2.0));
      expect(firstKeyRect.top - noteAmountRowRect.bottom, closeTo(28, 3.0));

      // 通过共享数字键盘退格（单按删位、长按清空）与「用剩余金额」交互
      final backspaceFinder = find.descendant(
        of: keypadFinder,
        matching: find.byIcon(Icons.backspace_outlined),
      );
      await tester.tap(backspaceFinder);
      await tester.pump();
      expect(
        tester
            .widget<Text>(find.byKey(const Key('refund_amount_display')))
            .data,
        '12',
      );
      await tester.tap(find.byKey(const Key('refund_quick_full')));
      await tester.pump();
      expect(
        tester
            .widget<Text>(find.byKey(const Key('refund_amount_display')))
            .data,
        '120',
      );
      await tester.longPress(backspaceFinder);
      await tester.pump();
      expect(
        tester
            .widget<Text>(find.byKey(const Key('refund_amount_display')))
            .data,
        '0',
      );

      // 手动数字键盘输入超额金额 150 -> 拦截且不落库
      for (final k in ['1', '5', '0']) {
        await tester.tap(
          find.descendant(of: keypadFinder, matching: find.text(k)),
        );
        await tester.pump();
      }
      expect(
        tester
            .widget<Text>(find.byKey(const Key('refund_amount_display')))
            .data,
        '150',
      );
      await tester.tap(
        find.descendant(
          of: keypadFinder,
          matching: find.byKey(const Key('tx_save_button')),
        ),
      );
      await tester.pump();
      expect(find.byKey(const Key('refund_error_banner')), findsOneWidget);
      expect(find.textContaining('不能超过剩余可退金额'), findsOneWidget);
      expect(env.controller.activeTransactions, hasLength(1));

      // 报错后重新测量抽屉实际顶部坐标，确保上方存在真实可点遮罩背景，点击遮罩关闭且无任何写入
      final errorSheetRect = tester.getRect(sheetFinder);
      expect(errorSheetRect.top, greaterThan(40));
      await tester.tapAt(
        Offset(errorSheetRect.center.dx, errorSheetRect.top / 2),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(sheetFinder, findsNothing);
      expect(env.controller.activeTransactions, hasLength(1));
      expect(env.controller.accountBalances[cmbAccId], 88000);
      expect(env.controller.accountBalances[alipayAccId], 50000);

      // 重新打开 -> 长按退格清空并手动输入 40 -> 切换退回账户为支付宝 -> 备注 + 小视口软键盘弹起可达无溢出 -> 保存
      await tester.tap(refundBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));

      await tester.longPress(backspaceFinder);
      await tester.pump();
      for (final k in ['4', '0']) {
        await tester.tap(
          find.descendant(of: keypadFinder, matching: find.text(k)),
        );
        await tester.pump();
      }
      expect(
        tester
            .widget<Text>(find.byKey(const Key('refund_amount_display')))
            .data,
        '40',
      );

      await tester.tap(find.byKey(const Key('refund_account_chip')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.text('支付宝 (CNY)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        find.descendant(
          of: find.byKey(const Key('refund_account_chip')),
          matching: find.text('支付宝'),
        ),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const Key('refund_note_input')),
        '部分退差价',
      );
      await tester.pump();

      // 模拟小视口（360×640）+ 系统软键盘弹起：收起数字键盘、显示紧凑保存条、备注/金额/保存均可达且无溢出
      tester.view.physicalSize = const Size(360, 640);
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(keypadFinder, findsNothing);
      expect(find.byKey(const Key('refund_soft_keyboard_bar')), findsOneWidget);
      final confirmBtnFinder = find.byKey(const Key('refund_confirm_button'));
      expect(confirmBtnFinder, findsOneWidget);
      expect(
        tester.getRect(confirmBtnFinder).bottom,
        lessThanOrEqualTo(640 - 260 + 1),
      );
      expect(
        tester.getRect(find.byKey(const Key('refund_note_amount_row'))).bottom,
        lessThanOrEqualTo(tester.getRect(confirmBtnFinder).top + 12),
      );
      expect(tester.takeException(), isNull);

      await tester.tap(confirmBtnFinder);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      tester.view.viewInsets = FakeViewPadding.zero;
      tester.view.physicalSize = const Size(390, 869);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // 校验落库、账户余额与详情页净支出刷新（120 - 40 = 80）
      expect(sheetFinder, findsNothing);
      expect(env.controller.activeTransactions, hasLength(2));
      expect(env.controller.accountBalances[cmbAccId], 88000);
      expect(env.controller.accountBalances[alipayAccId], 54000);
      final afterFirstRefund = env.controller.transactionViewById(origId)!;
      expect(afterFirstRefund.netExpenseAmount, 8000);
      expect(afterFirstRefund.refundableRemaining, 8000);
      expect(
        tester
            .widget<MoneyText>(find.byKey(const Key('tx_detail_amount')))
            .minorUnits,
        -8000,
      );

      // 再次打开记退款（一原账单多退款）：预填更新后的剩余 80，通过 AmountKeypad 保存键完成全额退款
      await tester.scrollUntilVisible(
        refundBtn,
        200,
        scrollable: detailScrollable,
      );
      await tester.ensureVisible(refundBtn);
      await tester.pump();
      await tester.tap(refundBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));

      expect(
        tester
            .widget<Text>(find.byKey(const Key('refund_amount_display')))
            .data,
        '80',
      );
      await tester.tap(
        find.descendant(
          of: keypadFinder,
          matching: find.byKey(const Key('tx_save_button')),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(sheetFinder, findsNothing);
      expect(env.controller.activeTransactions, hasLength(3));
      final afterFullRefund = env.controller.transactionViewById(origId)!;
      expect(afterFullRefund.isFullyRefunded, isTrue);
      expect(afterFullRefund.netExpenseAmount, 0);
      expect(afterFullRefund.refundableRemaining, 0);
      expect(refundBtn, findsNothing);
      await tester.scrollUntilVisible(
        find.byKey(const Key('tx_detail_amount')),
        -200,
        scrollable: detailScrollable,
      );
      expect(
        tester
            .widget<MoneyText>(find.byKey(const Key('tx_detail_amount')))
            .minorUnits,
        0,
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('退款详情编辑：预填与锁定关联、上限=原金额减其他已退、改到账账户两侧余额重算、取消无写入、超额/冲突/只读拦截', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildController());
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    final now = DateTime.now();
    final day1 = DateTime(now.year, now.month, 1, 10, 0);
    final day2 = DateTime(now.year, now.month, 2, 11, 0);
    final day3 = DateTime(now.year, now.month, 3, 12, 0);

    late String origId;
    late String refund1Id;
    late String refund2Id;
    late String cmbAccId;
    late String alipayAccId;

    await tester.runAsync(() async {
      await env.controller.createBook(
        name: '退款编辑回归账本',
        currency: 'CNY',
        defaultAccountName: '招商银行',
        initialBalanceMinorUnits: 100000,
        autoSync: false,
      );
      await env.controller.createAccount(
        name: '支付宝',
        accountType: 'EWALLET',
        currency: 'CNY',
        initialBalance: 50000,
      );
      final cmbAcc = env.controller.activeAccounts.firstWhere(
        (a) => a.name == '招商银行',
      );
      final alipayAcc = env.controller.activeAccounts.firstWhere(
        (a) => a.name == '支付宝',
      );
      cmbAccId = cmbAcc.id;
      alipayAccId = alipayAcc.id;
      final cat = env.controller.activeCategories.first;

      origId = await env.controller.createTransaction(
        accountId: cmbAccId,
        txType: TxType.expense,
        amount: 12000,
        categoryId: cat.id,
        occurredAtMs: day1.millisecondsSinceEpoch,
        note: '机械键盘',
      );
      refund1Id = await env.controller.createRefundTransaction(
        originalTxId: origId,
        amount: 4000,
        occurredAtMs: day2.millisecondsSinceEpoch,
        accountId: cmbAccId,
        note: '第一次退差价',
      );
      refund2Id = await env.controller.createRefundTransaction(
        originalTxId: origId,
        amount: 3000,
        occurredAtMs: day3.millisecondsSinceEpoch,
        accountId: cmbAccId,
        note: '第二次退差价',
      );
    });

    // 初始余额：招行 1000 - 120 + 40 + 30 = 950；支付宝 500；refund1 可退上限 = 120 - 30 = 90
    expect(env.controller.accountBalances[cmbAccId], 95000);
    expect(env.controller.accountBalances[alipayAccId], 50000);
    expect(
      env.controller.maxEditableRefundAmount(
        env.controller.transactionViewById(refund1Id)!,
      ),
      9000,
    );

    await tester.pumpWidget(
      _app(
        TransactionDetailPage(
          controller: env.controller,
          transactionId: refund1Id,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    // 打开编辑退款抽屉：复用新结构、保留「编辑退款」标题与「可退上限 ¥ 90.00」、无另设保存草稿
    await tester.tap(find.byKey(const Key('tx_detail_edit_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));

    final sheetFinder = find.byKey(const Key('refund_editor_sheet'));
    final keypadFinder = find.byKey(const Key('refund_amount_keypad'));
    expect(sheetFinder, findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('refund_sheet_title'))).data,
      '编辑退款',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('refund_limit_caption'))).data,
      '可退上限 ¥ 90.00',
    );
    expect(find.byKey(const Key('refund_quick_half')), findsNothing);
    expect(find.byKey(const Key('refund_quick_clear')), findsNothing);
    expect(find.text('用可退上限'), findsOneWidget);
    expect(find.text('保存草稿'), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const Key('refund_amount_display'))).data,
      '40',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('refund_note_input')))
          .controller
          ?.text,
      '第一次退差价',
    );

    // 取消无写入（通过可访问关闭按钮）
    await tester.tap(find.byKey(const Key('refund_editor_close_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(sheetFinder, findsNothing);
    expect(env.controller.transactionViewById(refund1Id)!.row.amount, 4000);
    expect(env.controller.accountBalances[cmbAccId], 95000);
    expect(env.controller.accountBalances[alipayAccId], 50000);

    // 重新打开 -> 长按数字键盘退格清空并输入超额 95 -> 被拦截不写入
    await tester.tap(find.byKey(const Key('tx_detail_edit_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));

    await tester.longPress(
      find.descendant(
        of: keypadFinder,
        matching: find.byIcon(Icons.backspace_outlined),
      ),
    );
    await tester.pump();
    for (final k in ['9', '5']) {
      await tester.tap(
        find.descendant(of: keypadFinder, matching: find.text(k)),
      );
      await tester.pump();
    }
    await tester.tap(
      find.descendant(
        of: keypadFinder,
        matching: find.byKey(const Key('tx_save_button')),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('refund_error_banner')), findsOneWidget);
    expect(find.textContaining('不能超过可退上限'), findsOneWidget);
    expect(env.controller.transactionViewById(refund1Id)!.row.amount, 4000);

    // 点快捷「用可退上限」填入 90、改退回账户为支付宝、更新备注 -> 保存
    await tester.tap(find.byKey(const Key('refund_quick_full')));
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const Key('refund_amount_display'))).data,
      '90',
    );

    await tester.tap(find.byKey(const Key('refund_account_chip')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.text('支付宝 (CNY)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.enterText(
      find.byKey(const Key('refund_note_input')),
      '改退至支付宝',
    );
    await tester.pump();

    await tester.tap(
      find.descendant(
        of: keypadFinder,
        matching: find.byKey(const Key('tx_save_button')),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // 校验：仅 refund1 更新、锁定原账单与退款类型、refund2 未变、两侧账户余额精确重算、原账单更新为全额退款
    expect(sheetFinder, findsNothing);
    final updatedRefund1 = env.controller.transactionViewById(refund1Id)!;
    final untouchedRefund2 = env.controller.transactionViewById(refund2Id)!;
    final updatedOrig = env.controller.transactionViewById(origId)!;

    expect(updatedRefund1.row.amount, 9000);
    expect(updatedRefund1.row.accountId, alipayAccId);
    expect(updatedRefund1.row.note, '改退至支付宝');
    expect(updatedRefund1.isRefund, isTrue);
    expect(updatedRefund1.refundOfTxId, origId);
    expect(updatedRefund1.row.txType, TxType.income);

    expect(untouchedRefund2.row.amount, 3000);
    expect(untouchedRefund2.row.accountId, cmbAccId);

    // 招行：1000 - 120 + 30 = 910；支付宝：500 + 90 = 590
    expect(env.controller.accountBalances[cmbAccId], 91000);
    expect(env.controller.accountBalances[alipayAccId], 59000);

    expect(updatedOrig.isFullyRefunded, isTrue);
    expect(updatedOrig.netExpenseAmount, 0);
    expect(updatedOrig.refundableRemaining, 0);
    expect(updatedOrig.refundCount, 2);
    expect(
      env.controller.buildTransactionViews(filterTxType: TxType.income),
      isEmpty,
    );

    // 冲突冻结与只读守卫：控制器直接拒绝编辑退款
    await tester.runAsync(() async {
      final db = await env.manager.openBook(
        env.controller.currentUserId,
        env.controller.activeBookId!,
      );
      await (db.update(
        db.transactions,
      )..where((t) => t.id.equals(refund1Id))).write(
        const TransactionsCompanion(
          syncStatus: drift.Value(SyncStatus.conflict),
        ),
      );
      await env.controller.reloadActiveBook();
      await expectLater(
        env.controller.updateRefundTransaction(
          refundTxId: refund1Id,
          amount: 5000,
          occurredAtMs: day2.millisecondsSinceEpoch,
          accountId: alipayAccId,
        ),
        throwsStateError,
      );

      await (db.update(
        db.transactions,
      )..where((t) => t.id.equals(refund1Id))).write(
        const TransactionsCompanion(syncStatus: drift.Value(SyncStatus.synced)),
      );
      await env.controller.reloadActiveBook();
      await env.controller.deleteCurrentBook();
      expect(env.controller.isReadOnlyBook, isTrue);
      await expectLater(
        env.controller.updateRefundTransaction(
          refundTxId: refund1Id,
          amount: 5000,
          occurredAtMs: day2.millisecondsSinceEpoch,
          accountId: alipayAccId,
        ),
        throwsStateError,
      );
    });

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('退款详情复制再记（预填草稿不落库、超额与原账单全退拦截）与统一删除二次确认（取消无损、仅删所选退款并刷新净额与标记）', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildController());
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    final now = DateTime.now();
    final day1 = DateTime(now.year, now.month, 1, 9, 0);
    final day2 = DateTime(now.year, now.month, 2, 15, 0);

    late String origId;
    late String refund1Id;
    late String cmbAccId;

    await tester.runAsync(() async {
      await env.controller.createBook(
        name: '退款复制与删除回归账本',
        currency: 'CNY',
        defaultAccountName: '招商银行',
        initialBalanceMinorUnits: 100000,
        autoSync: false,
      );
      final acc = env.controller.activeAccounts.first;
      cmbAccId = acc.id;
      final cat = env.controller.activeCategories.first;

      origId = await env.controller.createTransaction(
        accountId: cmbAccId,
        txType: TxType.expense,
        amount: 10000,
        categoryId: cat.id,
        occurredAtMs: day1.millisecondsSinceEpoch,
        note: '羽绒服',
      );
      refund1Id = await env.controller.createRefundTransaction(
        originalTxId: origId,
        amount: 6000,
        occurredAtMs: day2.millisecondsSinceEpoch,
        accountId: cmbAccId,
        note: '首笔退款',
      );
    });

    expect(env.controller.accountBalances[cmbAccId], 96000);

    await tester.pumpWidget(
      _app(
        TransactionDetailPage(
          controller: env.controller,
          transactionId: refund1Id,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    final detailScrollable = find.byType(Scrollable).first;
    final duplicateBtn = find.byKey(const Key('tx_detail_duplicate_button'));
    await tester.scrollUntilVisible(
      duplicateBtn,
      200,
      scrollable: detailScrollable,
    );
    await tester.ensureVisible(duplicateBtn);
    await tester.pump();
    await tester.tap(duplicateBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));

    // 复制打开预填草稿，复用新结构且保留「复制再记退款」标题，不立即落库，不另设保存草稿按钮
    final sheetFinder = find.byKey(const Key('refund_editor_sheet'));
    final keypadFinder = find.byKey(const Key('refund_amount_keypad'));
    expect(sheetFinder, findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('refund_sheet_title'))).data,
      '复制再记退款',
    );
    expect(find.byKey(const Key('refund_quick_half')), findsNothing);
    expect(find.byKey(const Key('refund_quick_clear')), findsNothing);
    expect(find.text('保存草稿'), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const Key('refund_amount_display'))).data,
      '60',
    );
    expect(env.controller.activeTransactions, hasLength(2));

    // 直接以预填 60 保存（超出剩余 40）-> 拦截且不落库
    await tester.tap(
      find.descendant(
        of: keypadFinder,
        matching: find.byKey(const Key('tx_save_button')),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('refund_error_banner')), findsOneWidget);
    expect(find.textContaining('不能超过剩余可退金额'), findsOneWidget);
    expect(env.controller.activeTransactions, hasLength(2));

    // 点「用剩余金额」调整为 40 -> 保存成功，原账单变为全额退款且保留两笔独立退款
    await tester.tap(find.byKey(const Key('refund_quick_full')));
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const Key('refund_amount_display'))).data,
      '40',
    );
    await tester.tap(
      find.descendant(
        of: keypadFinder,
        matching: find.byKey(const Key('tx_save_button')),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(sheetFinder, findsNothing);
    expect(env.controller.activeTransactions, hasLength(3));
    expect(env.controller.accountBalances[cmbAccId], 100000);
    final fullOrig = env.controller.transactionViewById(origId)!;
    expect(fullOrig.isFullyRefunded, isTrue);
    expect(fullOrig.netExpenseAmount, 0);
    expect(fullOrig.refundCount, 2);

    // 原账单已全额退款后再点复制再记：立即展示阻断横幅、禁用保存且不写入
    await tester.ensureVisible(duplicateBtn);
    await tester.pump();
    await tester.tap(duplicateBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));

    expect(sheetFinder, findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('refund_limit_caption'))).data,
      '剩余可退 ¥ 0.00',
    );
    final errorBanner = find.byKey(const Key('refund_error_banner'));
    expect(errorBanner, findsOneWidget);
    expect(
      find.descendant(of: errorBanner, matching: find.text('原账单已全额退款，无法再记退款')),
      findsOneWidget,
    );
    expect(
      tester.widget<AmountKeypad>(keypadFinder).confirmEnabled,
      isFalse,
    );
    expect(find.byKey(const Key('refund_quick_full')), findsNothing);
    expect(env.controller.activeTransactions, hasLength(3));

    await tester.tap(
      find.descendant(
        of: keypadFinder,
        matching: find.byKey(const Key('tx_save_button')),
      ),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(find.textContaining('原账单已全额退款'), findsOneWidget);
    expect(env.controller.activeTransactions, hasLength(3));

    await tester.tap(find.byKey(const Key('refund_editor_close_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(sheetFinder, findsNothing);

    // 统一删除二次确认：取消无损，确认仅删除当前所选退款记录并刷新原账单净额与部分退款标记
    final deleteBtn = find.byKey(const Key('tx_detail_delete_button'));
    await tester.ensureVisible(deleteBtn);
    await tester.pump();
    await tester.tap(deleteBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));

    expect(find.text('确认删除这笔退款记录？'), findsOneWidget);
    expect(find.textContaining('仅删除这笔退款记录，不会删除关联原账单'), findsNothing);
    await tester.tap(find.text('取消'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));
    expect(env.controller.activeTransactions, hasLength(3));
    expect(env.controller.transactionViewById(origId)!.isFullyRefunded, isTrue);

    await tester.tap(deleteBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));
    await tester.tap(find.text('确认删除'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));

    // 仅删除 refund1，原账单与第二笔退款（40元）保留；原账单回到部分退款（净支出 60.00）
    expect(env.controller.activeTransactions, hasLength(2));
    expect(
      env.controller.transactionViewById(refund1Id)!.row.isDeleted,
      isTrue,
    );
    final afterDeleteOrig = env.controller.transactionViewById(origId)!;
    expect(afterDeleteOrig.row.isDeleted, isFalse);
    expect(afterDeleteOrig.isFullyRefunded, isFalse);
    expect(afterDeleteOrig.isPartiallyRefunded, isTrue);
    expect(afterDeleteOrig.netExpenseAmount, 6000);
    expect(afterDeleteOrig.refundableRemaining, 6000);
    expect(afterDeleteOrig.refundCount, 1);
    expect(env.controller.accountBalances[cmbAccId], 94000);
    expect(
      env.controller.buildTransactionViews(filterTxType: TxType.income),
      isEmpty,
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('账单详情顶卡结构回归：左图标中一级二级右金额、无二级不造二级、移除装饰插画、保留净额与退款灰色无加号', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildController());
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    late String topOnlyTxId;
    late String twoLevelTxId;
    late String refundTxId;
    late String parentCatName;
    const leafCatName = '精品咖啡';

    await tester.runAsync(() async {
      await env.controller.createBook(
        name: '顶卡结构回归账本',
        currency: 'CNY',
        defaultAccountName: '招商银行',
        initialBalanceMinorUnits: 100000,
        autoSync: false,
      );
      final acc = env.controller.activeAccounts.first;
      final topCat = env.controller
          .topCategoriesForTxType(CategoryTxType.expense)
          .first;
      parentCatName = topCat.name;
      final leafCatId = await env.controller.createCategory(
        name: leafCatName,
        txType: CategoryTxType.expense,
        icon: topCat.icon,
        colorHex: topCat.colorHex,
        parentId: topCat.id,
      );

      final now = DateTime.now();
      topOnlyTxId = await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 4500,
        categoryId: topCat.id,
        occurredAtMs: now
            .subtract(const Duration(days: 2))
            .millisecondsSinceEpoch,
        note: '仅一级分类消费',
      );
      twoLevelTxId = await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 12000,
        categoryId: leafCatId,
        occurredAtMs: now
            .subtract(const Duration(days: 1))
            .millisecondsSinceEpoch,
        note: '两级分类消费',
      );
      refundTxId = await env.controller.createRefundTransaction(
        originalTxId: twoLevelTxId,
        amount: 3500,
        occurredAtMs: now.millisecondsSinceEpoch,
        accountId: acc.id,
        note: '咖啡杯退差价',
      );
    });

    // 1. 无二级分类账单：仅展示一级分类，绝不凭空造二级分类；横向排列且无装饰插画
    await tester.pumpWidget(
      _app(
        TransactionDetailPage(
          controller: env.controller,
          transactionId: topOnlyTxId,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    final summaryCard = find.byKey(const Key('tx_detail_summary_card'));
    expect(summaryCard, findsOneWidget);
    expect(find.byType(LuoIllustration), findsNothing);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('tx_detail_summary_category')))
          .data,
      parentCatName,
    );
    expect(
      find.byKey(const Key('tx_detail_summary_subcategory')),
      findsNothing,
    );
    final topIconRect = tester.getRect(
      find.byKey(const Key('tx_detail_summary_icon')),
    );
    final topCatRect = tester.getRect(
      find.byKey(const Key('tx_detail_summary_category')),
    );
    final topAmtRect = tester.getRect(
      find.byKey(const Key('tx_detail_amount')),
    );
    expect(topIconRect.right, lessThan(topCatRect.left));
    expect(topCatRect.right, lessThanOrEqualTo(topAmtRect.left));
    expect(
      (topIconRect.center.dy - topAmtRect.center.dy).abs(),
      lessThan(12.0),
    );
    expect(
      find.descendant(of: summaryCard, matching: find.text('仅一级分类消费')),
      findsNothing,
    );
    expect(find.text('仅一级分类消费'), findsOneWidget);
    expect(find.text('最后修改'), findsNothing);
    expect(find.text('时间'), findsOneWidget);
    expect(
      env.controller.transactionViewById(topOnlyTxId)!.row.updatedAtMs,
      greaterThan(0),
    );
    expect(tester.takeException(), isNull);

    // 2. 两级分类原支出账单（含部分退款）：中间展示一级 + 二级，右侧显示净支出 -¥ 85.00，下方保留关联退款行且无「最后修改」
    await tester.pumpWidget(
      _app(
        TransactionDetailPage(
          controller: env.controller,
          transactionId: twoLevelTxId,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byType(LuoIllustration), findsNothing);
    expect(find.text('最后修改'), findsNothing);
    expect(find.text('时间'), findsOneWidget);
    final origTimeRowFinder = find.ancestor(
      of: find.text('时间'),
      matching: find.byType(Row),
    );
    final origTimeValue = tester
        .widgetList<Text>(
          find.descendant(of: origTimeRowFinder, matching: find.byType(Text)),
        )
        .last
        .data!;
    expect(
      tester
          .widget<Text>(find.byKey(const Key('tx_detail_summary_category')))
          .data,
      parentCatName,
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key('tx_detail_summary_subcategory')))
          .data,
      leafCatName,
    );
    final twoIconRect = tester.getRect(
      find.byKey(const Key('tx_detail_summary_icon')),
    );
    final twoParentRect = tester.getRect(
      find.byKey(const Key('tx_detail_summary_category')),
    );
    final twoLeafRect = tester.getRect(
      find.byKey(const Key('tx_detail_summary_subcategory')),
    );
    final twoAmtRect = tester.getRect(
      find.byKey(const Key('tx_detail_amount')),
    );
    expect(twoIconRect.right, lessThan(twoParentRect.left));
    expect(twoParentRect.bottom, lessThanOrEqualTo(twoLeafRect.top));
    expect(twoParentRect.right, lessThanOrEqualTo(twoAmtRect.left));
    expect(twoLeafRect.right, lessThanOrEqualTo(twoAmtRect.left));
    expect(
      tester
          .widget<MoneyText>(find.byKey(const Key('tx_detail_amount')))
          .minorUnits,
      -8500,
    );
    await tester.scrollUntilVisible(
      find.byKey(Key('detail_related_tx_$refundTxId')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(Key('detail_related_tx_$refundTxId')), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 3. 退款详情页：同样为横向顶卡（一级 + 二级）、无装饰插画、无「最后修改」、右侧金额灰色无加号、原账单时间与原详情一致、下方保留关联原账单行
    await tester.pumpWidget(
      _app(
        TransactionDetailPage(
          controller: env.controller,
          transactionId: refundTxId,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byType(LuoIllustration), findsNothing);
    expect(find.text('最后修改'), findsNothing);
    expect(find.text('到账时间'), findsOneWidget);
    final refundOrigTimeRow = find.byKey(const Key('tx_detail_original_time'));
    expect(refundOrigTimeRow, findsOneWidget);
    expect(
      find.descendant(of: refundOrigTimeRow, matching: find.text('原账单时间')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: refundOrigTimeRow, matching: find.text(origTimeValue)),
      findsOneWidget,
    );
    expect(
      env.controller.transactionViewById(refundTxId)!.row.updatedAtMs,
      greaterThan(0),
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key('tx_detail_summary_category')))
          .data,
      parentCatName,
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key('tx_detail_summary_subcategory')))
          .data,
      leafCatName,
    );
    final refundAmount = tester.widget<MoneyText>(
      find.byKey(const Key('tx_detail_amount')),
    );
    expect(refundAmount.minorUnits, 3500);
    expect(refundAmount.signed, isFalse);
    expect(refundAmount.color, TreazureTheme.light.inkSoft);
    await tester.scrollUntilVisible(
      find.byKey(Key('detail_related_tx_$twoLevelTxId')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(Key('detail_related_tx_$twoLevelTxId')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('F04: 再退三段摘要、编辑原单摘要说明、退款账户余额与未找到空态卡片', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final env = (await tester.runAsync(_buildController))!;
    final c = env.controller;
    addTearDown(
      () => tester.runAsync(() async {
        c.dispose();
        await env.manager.closeAll();
        await env.dir.delete(recursive: true);
      }),
    );

    late String origId;
    late String refundId;
    await tester.runAsync(() async {
      await c.createBook(name: '退款规范测试', autoSync: false);
      final accId = c.activeAccounts.first.id;
      final now = DateTime.now();
      origId = await c.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 10000,
        occurredAtMs: DateTime(now.year, now.month, 5, 10).millisecondsSinceEpoch,
        note: '原订单',
      );
      refundId = await c.createRefundTransaction(
        originalTxId: origId,
        amount: 3000,
        occurredAtMs: DateTime(now.year, now.month, 5, 11).millisecondsSinceEpoch,
        accountId: accId,
        note: '首退',
      );
    });

    // 1. 原账单已有部分退款 -> 点击「记退款」进入再退模式，顶部展示「原额 · 已退 · 可退」三段摘要
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTreazureMaterialTheme(TreazureTheme.light),
        home: TransactionDetailPage(controller: c, transactionId: origId),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('tx_detail_refund_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('refund_three_part_summary')), findsOneWidget);
    expect(
      find.text('原额 ¥ 100.00 · 已退 ¥ 30.00 · 可退 ¥ 70.00'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('refund_note_image_button')), findsOneWidget);

    // 退款账户选择器展示余额
    await tester.tap(find.byKey(const Key('refund_account_chip')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('refund_account_picker_sheet')), findsOneWidget);
    expect(find.textContaining('余额 '), findsWidgets);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('refund_editor_close_button')));
    await tester.pumpAndSettle();

    // 2. 编辑退款模式展示原账单摘要条与说明
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTreazureMaterialTheme(TreazureTheme.light),
        home: TransactionDetailPage(controller: c, transactionId: refundId),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tx_detail_edit_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('refund_original_summary_card')), findsOneWidget);
    expect(find.text('保存只更新这笔退款，不会发起真实退款'), findsOneWidget);
    await tester.tap(find.byKey(const Key('refund_editor_close_button')));
    await tester.pumpAndSettle();

    // 3. 未找到账单态展示 TactileCard 与返回按钮
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTreazureMaterialTheme(TreazureTheme.light),
        home: TransactionDetailPage(
          controller: c,
          transactionId: 'missing-tx-id',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tx_detail_not_found_card')), findsOneWidget);
    expect(find.text('未找到该账单记录'), findsOneWidget);
    expect(
      find.byKey(const Key('tx_detail_not_found_back_button')),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
