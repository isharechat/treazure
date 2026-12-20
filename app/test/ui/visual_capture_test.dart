import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:treazure/data/local/app_database.dart';
import 'package:treazure/domain/ledger/ledger_rules.dart';
import 'package:treazure/ui/pages/auth_page.dart';
import 'package:treazure/ui/pages/main_shell_page.dart';
import 'package:treazure/ui/pages/profile_mine_page.dart';
import 'package:treazure/ui/pages/search_filter_page.dart';
import 'package:treazure/ui/pages/stats_page.dart';
import 'package:treazure/ui/pages/transaction_detail_page.dart';
import 'package:treazure/ui/pages/transaction_editor_page.dart';
import 'package:treazure/ui/widgets/luo_xiaohei_assets.dart';
import 'package:treazure/ui/widgets/tactile_components.dart';

import 'visual_capture_helper.dart';

void expectHeroMascotAnchor(
  WidgetTester tester,
  Key cardKey,
  String assetName,
) {
  final card = find.byKey(cardKey);
  final background = find
      .descendant(of: card, matching: find.byType(CustomPaint))
      .first;
  final mascot = find.descendant(
    of: card,
    matching: find.byWidgetPredicate((widget) {
      if (widget is! Image) return false;
      final asset = widget.image;
      return asset is AssetImage && asset.assetName == assetName;
    }),
  );
  expect(mascot, findsOneWidget);
  final backgroundRect = tester.getRect(background);
  final mascotRect = tester.getRect(mascot);
  expect(mascotRect.top - backgroundRect.top, -14.5);
  expect(backgroundRect.right - mascotRect.right, 8);
}

void main() {
  late VisualCaptureFontStatus fontStatus;

  setUpAll(() async {
    fontStatus = await loadVisualCaptureFonts();
    if (kVisualCaptureEnabled) {
      debugPrint(
        '[visual_capture] dir=$kVisualCaptureDir '
        'textFont=${fontStatus.textFontSource ?? "Ahem(fallback)"} '
        'materialIcons=${fontStatus.materialIconsLoaded}',
      );
    }
  });

  testWidgets('隔离视觉通道（390×844）：记退款新建抽屉（对照 node 46:10361）', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(buildVisualCaptureController);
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
        name: '日常手账',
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
      final cat = env.controller.activeCategories.first;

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

    const boundaryKey = Key('visual_capture_refund_create_boundary');
    await tester.pumpWidget(
      buildVisualCaptureApp(
        boundaryKey: boundaryKey,
        fontStatus: fontStatus,
        home: TransactionDetailPage(
          controller: env.controller,
          transactionId: origId,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 280));

    // 校验背景详情页顶卡已为横向简洁卡、无装饰插画且已移除「最后修改」旧字段
    expect(find.byKey(const Key('tx_detail_summary_card')), findsOneWidget);
    expect(find.byKey(const Key('tx_detail_summary_icon')), findsOneWidget);
    expect(find.byKey(const Key('tx_detail_summary_category')), findsOneWidget);
    expect(find.byKey(const Key('tx_detail_amount')), findsOneWidget);
    expect(find.byType(LuoIllustration), findsNothing);
    expect(find.text('最后修改'), findsNothing);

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
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('refund_editor_sheet')), findsOneWidget);
    expect(find.byKey(const Key('refund_drag_handle')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('refund_editor_sheet')),
        matching: find.text('记退款'),
      ),
      findsOneWidget,
    );
    expect(find.text('剩余可退 ¥ 120.00'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final outFile = await captureVisualPngIfEnabled(
      tester,
      boundaryKey: boundaryKey,
      fileName: 'refund_create_sheet_390x844.png',
    );
    if (kVisualCaptureEnabled) {
      expect(outFile, isNotNull);
      expect(outFile!.existsSync(), isTrue);
      debugPrint('[visual_capture] wrote ${outFile.path}');
    }

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('隔离视觉通道（390×869）：统计页漏斗默认抽屉（对照 node 48:17402）', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(buildVisualCaptureController);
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
        name: '日常手账',
        currency: 'CNY',
        defaultAccountName: '微信钱包',
        initialBalanceMinorUnits: 100000,
        autoSync: false,
      );
      final acc1 = env.controller.activeAccounts.first;
      final cats1 = env.controller.topCategoriesForTxType(
        CategoryTxType.expense,
      );
      await env.controller.createTransaction(
        accountId: acc1.id,
        txType: TxType.expense,
        amount: 5800,
        categoryId: cats1.first.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          5,
          12,
          30,
        ).millisecondsSinceEpoch,
        note: '午间简餐',
      );
      await env.controller.createTransaction(
        accountId: acc1.id,
        txType: TxType.expense,
        amount: 12900,
        categoryId: cats1.length > 1 ? cats1[1].id : cats1.first.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          8,
          19,
          15,
        ).millisecondsSinceEpoch,
        note: '超市采购',
      );

      final book2 = await env.controller.createBook(
        name: '家庭共享',
        currency: 'CNY',
        defaultAccountName: '家庭卡',
        initialBalanceMinorUnits: 200000,
        autoSync: false,
      );
      final acc2 = env.controller.activeAccounts.first;
      final cat2 = env.controller
          .topCategoriesForTxType(CategoryTxType.expense)
          .first;
      final tx2Id = await env.controller.createTransaction(
        accountId: acc2.id,
        txType: TxType.expense,
        amount: 7200,
        categoryId: cat2.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          9,
          10,
          0,
        ).millisecondsSinceEpoch,
        note: '家庭日用',
      );
      final db2 = await env.manager.openBook(
        env.controller.currentUserId,
        book2,
      );
      await (db2.update(db2.transactions)..where((t) => t.id.equals(tx2Id)))
          .write(const TransactionsCompanion(createdByName: Value('小白')));

      await env.controller.switchBook(book1);
    });

    const boundaryKey = Key('visual_capture_stats_filter_boundary');
    await tester.pumpWidget(
      buildVisualCaptureApp(
        boundaryKey: boundaryKey,
        fontStatus: fontStatus,
        home: StatsPage(controller: env.controller),
      ),
    );
    await tester.pump(const Duration(milliseconds: 280));

    await tester.tap(find.byKey(const Key('stats_filter_drawer_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      find.byKey(const Key('treazure_filter_drawer_sheet')),
      findsOneWidget,
    );
    expect(find.text('筛选账单'), findsOneWidget);
    expect(find.text('筛选条件'), findsNothing);
    expect(find.byKey(const Key('filter_row_time')), findsNothing);
    expect(find.byKey(const Key('filter_row_books')), findsOneWidget);
    expect(find.byKey(const Key('filter_row_types')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('filter_row_types')),
        matching: find.text('账单类型'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('filter_row_accounts')), findsOneWidget);
    expect(find.byKey(const Key('filter_row_actors')), findsOneWidget);
    expect(tester.takeException(), isNull);

    final outFile = await captureVisualPngIfEnabled(
      tester,
      boundaryKey: boundaryKey,
      fileName: 'stats_filter_drawer_390x869.png',
    );
    if (kVisualCaptureEnabled) {
      expect(outFile, isNotNull);
      expect(outFile!.existsSync(), isTrue);
      debugPrint('[visual_capture] wrote ${outFile.path}');
    }

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('隔离视觉通道（390×869）：记一笔底部抽屉（对照 node 48:13017）', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(buildVisualCaptureController);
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
        name: '日常手账',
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
      final acc = env.controller.activeAccounts.first;
      final cat = env.controller
          .topCategoriesForTxType(CategoryTxType.expense)
          .first;
      await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 3200,
        categoryId: cat.id,
        occurredAtMs: DateTime.now().millisecondsSinceEpoch,
        note: '冰美式',
      );
    });

    const boundaryKey = Key('visual_capture_record_tx_boundary');
    await tester.pumpWidget(
      buildVisualCaptureApp(
        boundaryKey: boundaryKey,
        fontStatus: fontStatus,
        home: MainShellPage(controller: env.controller),
      ),
    );
    await tester.pump(const Duration(milliseconds: 280));

    await tester.tap(find.byKey(const Key('nav_record_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(TransactionEditorPage), findsOneWidget);
    expect(find.byKey(const Key('tx_editor_sheet')), findsOneWidget);
    expect(find.byKey(const Key('tx_editor_close_button')), findsOneWidget);
    expect(find.byKey(const Key('tx_category_grid')), findsOneWidget);
    expect(find.byKey(const Key('tx_category_more_button')), findsNothing);
    expect(find.byKey(const Key('tx_sub_category_panel')), findsOneWidget);
    expect(find.byKey(const Key('tx_sub_category_pointer')), findsOneWidget);
    expect(find.byKey(const Key('tx_bottom_selector_row')), findsOneWidget);
    expect(find.byKey(const Key('tx_selector_account')), findsOneWidget);
    expect(find.byKey(const Key('tx_selector_book')), findsOneWidget);
    expect(find.byKey(const Key('tx_selector_time')), findsOneWidget);
    expect(find.byKey(const Key('tx_note_amount_row')), findsOneWidget);
    expect(find.byKey(const Key('tx_note_receipt_button')), findsOneWidget);
    expect(find.byKey(const Key('tx_amount_keypad')), findsOneWidget);
    expect(tester.takeException(), isNull);

    final outFile = await captureVisualPngIfEnabled(
      tester,
      boundaryKey: boundaryKey,
      fileName: 'record_transaction_sheet_390x869.png',
    );
    if (kVisualCaptureEnabled) {
      expect(outFile, isNotNull);
      expect(outFile!.existsSync(), isTrue);
      debugPrint('[visual_capture] wrote ${outFile.path}');
    }

    await tester.tap(
      find.descendant(
        of: find.byType(TransactionEditorPage),
        matching: find.text('收入'),
      ),
    );
    await tester.pumpAndSettle();
    await captureVisualPngIfEnabled(
      tester,
      boundaryKey: boundaryKey,
      fileName: 'income_390x869.png',
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('隔离视觉通道（390×869）：记一笔转账抽屉（对照 node 38:5675）', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(buildVisualCaptureController);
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
        name: '日常手账',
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
      final acc = env.controller.activeAccounts.first;
      final cat = env.controller
          .topCategoriesForTxType(CategoryTxType.expense)
          .first;
      await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 3200,
        categoryId: cat.id,
        occurredAtMs: DateTime.now().millisecondsSinceEpoch,
        note: '冰美式',
      );
    });

    const boundaryKey = Key('visual_capture_record_transfer_boundary');
    await tester.pumpWidget(
      buildVisualCaptureApp(
        boundaryKey: boundaryKey,
        fontStatus: fontStatus,
        home: MainShellPage(controller: env.controller),
      ),
    );
    await tester.pump(const Duration(milliseconds: 280));

    await tester.tap(find.byKey(const Key('nav_record_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('tx_editor_sheet')),
        matching: find.text('转账'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));

    // 先核对初次未选态
    expect(find.text('转出账户'), findsOneWidget);
    expect(find.text('转入账户'), findsOneWidget);
    expect(find.byKey(const Key('tx_selector_account')), findsNothing);
    expect(find.byKey(const Key('tx_selector_book')), findsOneWidget);
    expect(find.byKey(const Key('tx_selector_time')), findsOneWidget);

    // 实点选定同币种转出/转入账户用于同尺寸比稿截图
    await tester.tap(find.byKey(const Key('tx_transfer_from_account')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));
    await tester.tap(find.text('招商银行 (CNY)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));

    await tester.tap(find.byKey(const Key('tx_transfer_to_account')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));
    await tester.tap(find.text('支付宝 (CNY)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));

    expect(find.byKey(const Key('tx_transfer_from_balance')), findsOneWidget);
    expect(find.byKey(const Key('tx_transfer_to_balance')), findsOneWidget);
    expect(find.byKey(const Key('tx_transfer_swap_icon')), findsOneWidget);
    expect(find.byKey(const Key('tx_note_amount_row')), findsOneWidget);
    expect(find.byKey(const Key('tx_amount_keypad')), findsOneWidget);
    expect(tester.takeException(), isNull);

    final outFile = await captureVisualPngIfEnabled(
      tester,
      boundaryKey: boundaryKey,
      fileName: 'record_transfer_sheet_390x869.png',
    );
    if (kVisualCaptureEnabled) {
      expect(outFile, isNotNull);
      expect(outFile!.existsSync(), isTrue);
      debugPrint('[visual_capture] wrote ${outFile.path}');
    }

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('隔离视觉通道（390×869）：统计首页（对照 node 3:151）', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(buildVisualCaptureController);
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
      await env.controller.createBook(
        name: '日常手账',
        currency: 'CNY',
        defaultAccountName: '招商银行',
        initialBalanceMinorUnits: 200000,
        autoSync: false,
      );
      final acc = env.controller.activeAccounts.first;
      final expCats = env.controller.topCategoriesForTxType(
        CategoryTxType.expense,
      );
      final incCats = env.controller.topCategoriesForTxType(
        CategoryTxType.income,
      );

      // 本期收入 ¥ 8,500.00
      await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.income,
        amount: 850000,
        categoryId: incCats.first.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          2,
          10,
          0,
        ).millisecondsSinceEpoch,
        note: '月度薪资',
      );

      // 多分类支出 + 部分退款（净支出合计 ¥ 2,860.00，占比 34%）
      final origId = await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 146000,
        categoryId: expCats.first.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          4,
          12,
          30,
        ).millisecondsSinceEpoch,
        note: '日常餐饮',
      );
      await env.controller.createRefundTransaction(
        originalTxId: origId,
        accountId: acc.id,
        amount: 20000,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          5,
          14,
          0,
        ).millisecondsSinceEpoch,
        note: '餐券退款',
      );
      await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 98000,
        categoryId: expCats.length > 1 ? expCats[1].id : expCats.first.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          7,
          19,
          15,
        ).millisecondsSinceEpoch,
        note: '超市购物',
      );
      await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 62000,
        categoryId: expCats.length > 2 ? expCats[2].id : expCats.first.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          10,
          9,
          20,
        ).millisecondsSinceEpoch,
        note: '通勤交通',
      );
    });

    const boundaryKey = Key('visual_capture_stats_home_boundary');
    await tester.pumpWidget(
      buildVisualCaptureApp(
        boundaryKey: boundaryKey,
        fontStatus: fontStatus,
        home: StatsPage(controller: env.controller),
      ),
    );
    await tester.pump(const Duration(milliseconds: 280));

    expect(find.byKey(const Key('stats_top_bar')), findsOneWidget);
    expect(find.byKey(const Key('stats_balance_card')), findsOneWidget);
    expectHeroMascotAnchor(
      tester,
      const Key('stats_balance_card'),
      'assets/theme/official/stats_peek.png',
    );
    expect(
      find.byKey(const Key('stats_category_breakdown_card')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('stats_donut_chart')), findsOneWidget);
    expect(find.byKey(const Key('stats_breakdown_legend')), findsOneWidget);
    expect(find.byKey(const Key('stats_trend_card')), findsOneWidget);
    expect(tester.takeException(), isNull);

    final outFile = await captureVisualPngIfEnabled(
      tester,
      boundaryKey: boundaryKey,
      fileName: 'stats_home_390x869.png',
    );
    if (kVisualCaptureEnabled) {
      expect(outFile, isNotNull);
      expect(outFile!.existsSync(), isTrue);
      debugPrint('[visual_capture] wrote ${outFile.path}');
    }

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('隔离视觉通道（390×844）：明细首页（对照 node 3:2）', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(buildVisualCaptureController);
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    final now = DateTime.now();
    const emptyBoundary = Key('visual_capture_empty_search_boundary');
    await tester.pumpWidget(
      buildVisualCaptureApp(
        boundaryKey: emptyBoundary,
        fontStatus: fontStatus,
        home: SearchFilterPage(controller: env.controller),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('没有找到匹配账单'), findsOneWidget);
    expect(find.textContaining('共找到'), findsNothing);
    await captureVisualPngIfEnabled(
      tester,
      boundaryKey: emptyBoundary,
      fileName: 'search_empty_ledger_390x844.png',
    );
    await tester.pumpWidget(const SizedBox.shrink());

    late String origId;
    late String refundId;
    late String noNoteId;
    late String parentCatName;
    await tester.runAsync(() async {
      final bookId = await env.controller.createBook(
        name: '日常手账',
        currency: 'CNY',
        defaultAccountName: '招商银行',
        initialBalanceMinorUnits: 200000,
        autoSync: false,
      );
      await env.controller.setMonthlyBudget(bookId, 500000);
      final acc = env.controller.activeAccounts.first;
      final expCats = env.controller.topCategoriesForTxType(
        CategoryTxType.expense,
      );
      final incCats = env.controller.topCategoriesForTxType(
        CategoryTxType.income,
      );
      parentCatName = expCats.first.name;
      final leafCatId = await env.controller.createCategory(
        name: '数码配件',
        txType: CategoryTxType.expense,
        icon: expCats.first.icon,
        colorHex: expCats.first.colorHex,
        parentId: expCats.first.id,
      );

      // 本月收入 ¥ 8,500.00
      await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.income,
        amount: 850000,
        categoryId: incCats.first.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          2,
          10,
          0,
        ).millisecondsSinceEpoch,
        note: '月度薪资',
      );

      // 两级分类原支出 ¥ 120.00 + 次日部分退款 ¥ 40.00（验证「一级·二级 + 已退标签」、备注下排、右上金额下账户及独立灰色退款行）
      origId = await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 12000,
        categoryId: leafCatId,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          5,
          12,
          30,
        ).millisecondsSinceEpoch,
        note: '降噪耳机',
      );
      refundId = await env.controller.createRefundTransaction(
        originalTxId: origId,
        accountId: acc.id,
        amount: 4000,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          6,
          15,
          20,
        ).millisecondsSinceEpoch,
        note: '价保退款',
      );

      // 当日仅一级分类且无备注支出 ¥ 58.00（验证无二级不造、无备注垂直居中不占行）
      noNoteId = await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 5800,
        categoryId: expCats.length > 1 ? expCats[1].id : expCats.first.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          6,
          18,
          45,
        ).millisecondsSinceEpoch,
      );
    });

    const boundaryKey = Key('visual_capture_ledger_home_boundary');
    await tester.pumpWidget(
      buildVisualCaptureApp(
        boundaryKey: boundaryKey,
        fontStatus: fontStatus,
        home: MainShellPage(controller: env.controller),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('ledger_top_bar')), findsOneWidget);
    expect(find.byKey(const Key('hero_month_picker')), findsOneWidget);
    expect(find.byKey(const Key('ledger_search_button')), findsOneWidget);
    expect(find.byKey(const Key('ledger_stats_button')), findsOneWidget);
    expect(find.byKey(const Key('ledger_profile_button')), findsOneWidget);
    expect(find.byKey(const Key('ledger_hero_card')), findsOneWidget);
    expect(find.byKey(const Key('ledger_book_switcher')), findsOneWidget);
    expect(find.byKey(const Key('ledger_balance_amount')), findsOneWidget);
    expect(find.byKey(const Key('ledger_income_card')), findsOneWidget);
    expect(find.byKey(const Key('ledger_expense_card')), findsOneWidget);
    expect(find.byKey(const Key('ledger_budget_bar')), findsOneWidget);
    expect(find.text('待同步'), findsNothing);
    expect(find.byKey(Key('tx_row_note_$noNoteId')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(Key('tx_row_title_$refundId'))).data,
      '退款',
    );
    expect(
      tester.widget<Text>(find.byKey(Key('tx_row_title_$origId'))).data,
      '$parentCatName·数码配件',
    );
    expect(
      tester.widget<Text>(find.byKey(Key('tx_row_account_$origId'))).data,
      '招商银行',
    );
    expect(find.textContaining('已退'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final outFile = await captureVisualPngIfEnabled(
      tester,
      boundaryKey: boundaryKey,
      fileName: 'ledger_home_390x844.png',
    );
    if (kVisualCaptureEnabled) {
      expect(outFile, isNotNull);
      expect(outFile!.existsSync(), isTrue);
      debugPrint('[visual_capture] wrote ${outFile.path}');
    }

    Future<void> tap(String key) async {
      final target = find.byKey(Key(key));
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    Future<void> back() async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    Future<void> shot(String name) async {
      await captureVisualPngIfEnabled(
        tester,
        boundaryKey: boundaryKey,
        fileName: '${name}_390x844.png',
      );
    }

    await tap('tx_row_title_$origId');
    await shot('detail');
    await tap('tx_detail_delete_button');
    expect(find.text('确认删除这条账单吗？'), findsOneWidget);
    await shot('delete_confirm');
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    await tap('tx_detail_edit_button');
    await shot('edit');
    await back();
    await tap('detail_related_tx_$refundId');
    await shot('refund_detail');
    await tap('tx_detail_edit_button');
    await shot('refund_edit');
    await back();
    await tap('detail_related_tx_$origId');
    expect(find.byKey(Key('detail_related_tx_$refundId')), findsOneWidget);
    await back();
    expect(find.byType(TransactionDetailPage), findsNothing);
    await tap('ledger_search_button');
    await tester.enterText(
      find.byKey(const Key('search_filter_input')),
      '降噪耳机',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(Key('search_tx_row_$origId')), findsOneWidget);
    expect(find.textContaining('共找到'), findsNothing);
    expect(find.textContaining('待同步 ('), findsNothing);
    await shot('search');
    await tester.enterText(
      find.byKey(const Key('search_filter_input')),
      '无匹配示例',
    );
    await tester.pumpAndSettle();
    expect(find.text('没有找到匹配账单'), findsOneWidget);
    expect(find.textContaining('换个关键词'), findsNothing);
    await shot('search_no_matches');
    await tap('search_filter_drawer_button');
    await shot('search_filter');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('隔离视觉通道（390×869）：资产首页（对照 node 3:293）', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(buildVisualCaptureController);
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
        name: '日常手账',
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
      final creditId = await env.controller.createAccount(
        name: '信用额度',
        accountType: 'CREDIT',
        currency: 'CNY',
        initialBalance: 0,
      );
      await env.controller.createTransaction(
        accountId: creditId,
        txType: TxType.expense,
        amount: 20000,
        categoryId: env.controller.activeCategories
            .firstWhere((category) => category.txType == TxType.expense)
            .id,
        occurredAtMs: DateTime.now().millisecondsSinceEpoch,
      );
      await env.controller.createAccount(
        name: '美元储蓄',
        accountType: 'DEBIT',
        currency: 'USD',
        initialBalance: 5000,
      );
    });

    const boundaryKey = Key('visual_capture_accounts_home_boundary');
    await tester.pumpWidget(
      buildVisualCaptureApp(
        boundaryKey: boundaryKey,
        fontStatus: fontStatus,
        home: MainShellPage(controller: env.controller),
      ),
    );
    await tester.pump(const Duration(milliseconds: 280));

    await tester.tap(find.byKey(const Key('nav_tab_3')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('accounts_top_bar')), findsOneWidget);
    expect(find.byKey(const Key('accounts_member_switcher')), findsOneWidget);
    expect(find.text('我的账户'), findsOneWidget);
    expect(find.byKey(const Key('accounts_sharing_button')), findsOneWidget);
    expect(find.byKey(const Key('accounts_add_button')), findsOneWidget);
    expect(find.byKey(const Key('accounts_profile_button')), findsOneWidget);
    expect(find.byKey(const Key('accounts_hero_card')), findsOneWidget);
    expectHeroMascotAnchor(
      tester,
      const Key('accounts_hero_card'),
      'assets/theme/official/accounts_peek.png',
    );
    expect(find.byKey(const Key('accounts_privacy_toggle')), findsOneWidget);
    expect(find.text('其他币种净资产（独立统计，不做汇率折算）'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final outFile = await captureVisualPngIfEnabled(
      tester,
      boundaryKey: boundaryKey,
      fileName: 'accounts_home_390x869.png',
    );
    if (kVisualCaptureEnabled) {
      expect(outFile, isNotNull);
      expect(outFile!.existsSync(), isTrue);
      debugPrint('[visual_capture] wrote ${outFile.path}');
    }

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('隔离视觉通道（390×869）：游客插画、登录注册与多账本（对照 node 38:2082）', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(buildVisualCaptureController);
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
        name: '日常手账',
        currency: 'CNY',
        defaultAccountName: '招商银行',
        initialBalanceMinorUnits: 100000,
        autoSync: false,
      );
      final acc = env.controller.activeAccounts.first;
      final cat = env.controller
          .topCategoriesForTxType(CategoryTxType.expense)
          .first;
      await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 3200,
        categoryId: cat.id,
        occurredAtMs: DateTime.now().millisecondsSinceEpoch,
        note: '日常咖啡',
      );
    });

    const boundaryKey = Key('visual_capture_profile_mine_boundary');
    await tester.pumpWidget(
      buildVisualCaptureApp(
        boundaryKey: boundaryKey,
        fontStatus: fontStatus,
        home: ProfileMinePage(controller: env.controller),
      ),
    );
    await tester.pump(const Duration(milliseconds: 280));

    final cloud = find.byType(CloudMascotIllustration);
    expect(tester.getSize(cloud).width, 116);
    expect(find.byKey(const Key('mine_space_card')), findsOneWidget);
    expect(find.byKey(const Key('mine_guest_login_button')), findsOneWidget);
    expect(find.byKey(const Key('mine_guest_register_button')), findsOneWidget);
    expect(
      find.byKey(const Key('mine_guest_server_config_button')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    final outFile = await captureVisualPngIfEnabled(
      tester,
      boundaryKey: boundaryKey,
      fileName: 'profile_mine_390x869.png',
    );
    if (kVisualCaptureEnabled) {
      expect(outFile, isNotNull);
      expect(outFile!.existsSync(), isTrue);
      debugPrint('[visual_capture] wrote ${outFile.path}');
    }

    for (final (entryKey, heading, screenshot) in [
      ('mine_guest_login_button', '登录空间账本', 'login_390x869.png'),
      ('mine_guest_register_button', '注册云端账号', 'register_390x869.png'),
    ]) {
      await tester.tap(find.byKey(Key(entryKey)));
      await tester.pumpAndSettle();
      expect(find.byType(AuthPage), findsOneWidget);
      expect(find.text(heading), findsOneWidget);
      expect(tester.getSize(cloud).width, 140);
      await captureVisualPngIfEnabled(
        tester,
        boundaryKey: boundaryKey,
        fileName: screenshot,
      );
      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();
    }

    await tester.tap(find.text('账本管理'));
    await tester.pumpAndSettle();
    final refresh = find.byTooltip('刷新本机账本');
    expect(refresh, findsOneWidget);
    await tester.runAsync(() => tester.tap(refresh));
    await tester.pumpAndSettle();
    expect(env.controller.isGuest, isTrue);
    expect(find.text('长按拖动排序'), findsOneWidget);

    await captureVisualPngIfEnabled(
      tester,
      boundaryKey: boundaryKey,
      fileName: 'books_390x869.png',
    );
    final create = find.widgetWithText(TactileButton, '新建账本');
    await tester.ensureVisible(create);
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(find.text('账本范围 · 仅自己'), findsOneWidget);
    // F14：自相矛盾的「个人账户不随账本共享」静态文案已移除。
    expect(find.text('账户归属 · 个人账户不随账本共享'), findsNothing);
    await captureVisualPngIfEnabled(
      tester,
      boundaryKey: boundaryKey,
      fileName: 'new_book_390x869.png',
    );
    await tester.tap(find.widgetWithText(TactileButton, '取消'));
    await tester.pumpAndSettle();
    expect(find.text('创建并切换'), findsNothing);
    await tester.tap(create);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('create_book_name_field')),
      '新合成账本',
    );
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('create_book_confirm_button')));
      await Future<void>.delayed(const Duration(milliseconds: 120));
    });
    await tester.pumpAndSettle();
    expect(env.controller.currentBook?.name, '新合成账本');
    expect(env.controller.activeAccounts.single.name, '日常储蓄卡');
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
