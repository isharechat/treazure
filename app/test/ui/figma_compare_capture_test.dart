import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:treazure/app/treazure_controller.dart';
import 'package:treazure/domain/ledger/ledger_rules.dart';
import 'package:treazure/ui/pages/accounts_page.dart';
import 'package:treazure/ui/pages/main_shell_page.dart';
import 'package:treazure/ui/pages/stats_page.dart';
import 'package:treazure/ui/pages/transaction_detail_page.dart';

import 'visual_capture_helper.dart';

/// SHARE-30 逐页对照正式 Figma 的隔离视觉通道。
///
/// 数据复刻正式稿演示口径（明细 3:2 / 统计 3:151 / 资产 3:293 /
/// 账单详情 38:4403）：2026 年 12 月，月结余 ¥6,420.50、
/// 收入 ¥12,000.00、支出 ¥5,579.50、预算 ¥8,000.00。
/// 仅在 `--dart-define=TREAZURE_CAPTURE_SHOTS=true` 时写 PNG。
void main() {
  late VisualCaptureFontStatus fontStatus;

  setUpAll(() async {
    fontStatus = await loadVisualCaptureFonts();
  });

  /// 复刻正式稿演示数据的种子表（金额单位：分）。返回 12月15日 餐饮账单 id。
  Future<String> seedFigmaDemo(TreazureController c) async {
    await c.createBook(
      name: '小黑手账',
      currency: 'CNY',
      defaultAccountName: '',
      initialBalanceMinorUnits: 0,
      autoSync: false,
    );
    final defaultAcc = c.activeAccounts.firstWhere((a) => a.name == '默认账户');
    await c.softDeleteAccount(defaultAcc.id);

    final wechat = await c.createAccount(
      name: '微信钱包',
      accountType: 'EWALLET',
      currency: 'CNY',
    );
    final alipay = await c.createAccount(
      name: '支付宝',
      accountType: 'EWALLET',
      currency: 'CNY',
      includeInNet: false,
    );
    final transit = await c.createAccount(
      name: '交通卡',
      accountType: 'CASH',
      currency: 'CNY',
      includeInNet: false,
    );
    final credit = await c.createAccount(
      name: '招商银行信用卡',
      accountType: 'CREDIT',
      currency: 'CNY',
    );
    final debit = await c.createAccount(
      name: '招商储蓄卡',
      accountType: 'DEBIT',
      currency: 'CNY',
    );

    // 分类：与正式稿同名同色（一级 + 需要的二级）。
    Future<String> cat(
      String name,
      int txType,
      String icon,
      String color, {
      String? parentId,
    }) => c.createCategory(
      name: name,
      txType: txType,
      icon: icon,
      colorHex: color,
      parentId: parentId,
    );

    final cFood = await cat('餐饮', 1, 'restaurant', '#F4978E');
    final cCoffee = await cat(
      '咖啡奶茶',
      1,
      'local_cafe',
      '#F4978E',
      parentId: cFood,
    );
    final cDinner = await cat(
      '晚餐',
      1,
      'restaurant',
      '#F4978E',
      parentId: cFood,
    );
    final cTransit = await cat('交通', 1, 'directions_subway', '#84cce0');
    final cSubway = await cat(
      '地铁',
      1,
      'directions_subway',
      '#84cce0',
      parentId: cTransit,
    );
    final cShop = await cat('购物', 1, 'shopping_bag', '#D0C7FC');
    final cStationery = await cat(
      '文具手账',
      1,
      'shopping_bag',
      '#D0C7FC',
      parentId: cShop,
    );
    final cOther = await cat('其他', 1, 'more_horiz', '#F7D675');
    final cJob = await cat('兼职', 2, 'work', '#9EE093');
    final cDesign = await cat(
      '设计',
      2,
      'design_services',
      '#9EE093',
      parentId: cJob,
    );
    final cSalary = await cat('工资', 2, 'payments', '#9EE093');
    // 抑制未使用告警：二级分类仅用于归属。
    assert(cStationery != null && cSubway != null && cDesign != null);

    int at(int day, [int hour = 12, int minute = 0]) =>
        DateTime(2026, 12, day, hour, minute).millisecondsSinceEpoch;

    // 先记原始流水，退款流水依赖原账单 id。
    final t3 = await c.createTransaction(
      accountId: wechat,
      txType: TxType.expense,
      amount: 2850,
      categoryId: cCoffee,
      occurredAtMs: at(15, 10),
      note: '大杯少冰',
    );
    final t7 = await c.createTransaction(
      accountId: alipay,
      txType: TxType.expense,
      amount: 21800,
      categoryId: cOther,
      occurredAtMs: at(5, 9),
      note: '旧账单退款原单',
    );
    await c.createTransaction(
      accountId: debit,
      txType: TxType.income,
      amount: 320000,
      categoryId: cDesign,
      occurredAtMs: at(14, 18),
      note: '设计稿尾款',
    );
    final t2 = await c.createTransaction(
      accountId: alipay,
      txType: TxType.expense,
      amount: 18600,
      categoryId: cDinner,
      occurredAtMs: at(14, 19),
      note: '家庭晚餐',
    );
    await c.createTransaction(
      accountId: credit,
      txType: TxType.expense,
      amount: 15900,
      categoryId: cStationery,
      occurredAtMs: at(15, 12),
      note: '手账胶带',
    );
    await c.createTransaction(
      accountId: transit,
      txType: TxType.expense,
      amount: 600,
      categoryId: cSubway,
      occurredAtMs: at(15, 8),
    );

    await c.createRefundTransaction(
      originalTxId: t3,
      amount: 1000,
      occurredAtMs: at(16, 14, 20),
      accountId: wechat,
      note: '咖啡少做一份',
    );
    await c.createRefundTransaction(
      originalTxId: t7,
      amount: 21800,
      occurredAtMs: at(15, 8, 30),
      accountId: alipay,
    );
    await c.createRefundTransaction(
      originalTxId: t2,
      amount: 18600,
      occurredAtMs: at(14, 21),
      accountId: alipay,
    );

    // 填充流水：凑正式稿分类合计（餐饮 2120.20 / 购物 1450.67 /
    // 交通 781.13 / 其他 1227.50，共 28 笔支出）与收入 ¥12,000.00。
    final diningFill = <(int, int, String)>[
      (1, 21000, wechat),
      (2, 18050, debit),
      (3, 19990, wechat),
      (4, 15000, alipay),
      (6, 22030, wechat),
      (7, 16000, debit),
      (8, 18500, wechat),
      (9, 21000, alipay),
      (11, 19000, wechat),
      (12, 20000, debit),
    ];
    for (final (day, amount, acc) in diningFill) {
      await c.createTransaction(
        accountId: acc,
        txType: TxType.expense,
        amount: amount,
        categoryId: cFood,
        occurredAtMs: at(day, 12),
      );
    }
    final shopFill = <(int, int, String)>[
      (2, 32000, debit),
      (4, 40000, credit),
      (8, 25000, credit),
      (13, 32167, debit),
    ];
    for (final (day, amount, acc) in shopFill) {
      await c.createTransaction(
        accountId: acc,
        txType: TxType.expense,
        amount: amount,
        categoryId: cShop,
        occurredAtMs: at(day, 15),
      );
    }
    final transitFill = <(int, int, String)>[
      (1, 12000, transit),
      (3, 15000, transit),
      (6, 9850, transit),
      (9, 20000, transit),
      (12, 20663, transit),
    ];
    for (final (day, amount, acc) in transitFill) {
      await c.createTransaction(
        accountId: acc,
        txType: TxType.expense,
        amount: amount,
        categoryId: cSubway,
        occurredAtMs: at(day, 8),
      );
    }
    final otherFill = <(int, int, String)>[
      (2, 25000, wechat),
      (6, 27750, debit),
      (9, 25000, alipay),
      (12, 23200, credit),
    ];
    for (final (day, amount, acc) in otherFill) {
      await c.createTransaction(
        accountId: acc,
        txType: TxType.expense,
        amount: amount,
        categoryId: cOther,
        occurredAtMs: at(day, 20),
      );
    }
    await c.createTransaction(
      accountId: debit,
      txType: TxType.income,
      amount: 880000,
      categoryId: cSalary,
      occurredAtMs: at(10, 10),
      note: '十二月工资',
    );

    // 校准账户余额到正式稿口径（final = initial + flow ⇒ initial = target − flow）。
    final targets = {
      '微信钱包': 342050,
      '招商银行信用卡': -257950,
      '招商储蓄卡': 4777950,
      '支付宝': 0,
      '交通卡': 0,
    };
    for (final acc in c.activeAccounts) {
      final target = targets[acc.name];
      if (target == null) continue;
      final current = c.accountBalances[acc.id] ?? acc.initialBalance;
      final flow = current - acc.initialBalance;
      final nextInitial = target - flow;
      // 校验要求 initialBalance ≥ 0：信用卡负债口径无法用初始余额复刻，
      // 记录为数据差异，不绕过校验。
      if (nextInitial < 0) continue;
      await c.updateAccount(acc.id, initialBalance: nextInitial);
    }

    await c.setMonthlyBudget(c.activeBookId ?? '', 800000);
    return t3;
  }

  Future<void> capture(
    WidgetTester tester, {
    required Widget Function(TreazureController) page,
    required String fileName,
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(buildVisualCaptureController);
    if (env == null) fail('controller init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    await tester.runAsync(() => seedFigmaDemo(env.controller));

    const boundaryKey = Key('figma_compare_boundary');
    await tester.pumpWidget(
      buildVisualCaptureApp(
        boundaryKey: boundaryKey,
        fontStatus: fontStatus,
        home: page(env.controller),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));

    final outFile = await captureVisualPngIfEnabled(
      tester,
      boundaryKey: boundaryKey,
      fileName: fileName,
    );
    if (kVisualCaptureEnabled) {
      expect(outFile, isNotNull);
      debugPrint('[figma_compare] wrote ${outFile!.path}');
    }
    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets('figma 对照：01 明细（node 3:2）', (tester) async {
    await capture(
      tester,
      page: (c) => MainShellPage(controller: c),
      fileName: 'figma_cmp_ledger.png',
    );
  });

  testWidgets('figma 对照：02 统计（node 3:151）', (tester) async {
    await capture(
      tester,
      page: (c) => StatsPage(controller: c),
      fileName: 'figma_cmp_stats.png',
      size: const Size(390, 869),
    );
  });

  testWidgets('figma 对照：03 资产（node 3:293）', (tester) async {
    await capture(
      tester,
      page: (c) => AccountsPage(controller: c),
      fileName: 'figma_cmp_accounts.png',
      size: const Size(390, 869),
    );
  });

  testWidgets('figma 对照：账单详情（node 38:4403）', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final env = await tester.runAsync(buildVisualCaptureController);
    if (env == null) fail('controller init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });
    final t3 = await tester.runAsync(() => seedFigmaDemo(env.controller));
    if (t3 == null || t3.isEmpty) fail('seed failed');

    const boundaryKey = Key('figma_compare_detail_boundary');
    await tester.pumpWidget(
      buildVisualCaptureApp(
        boundaryKey: boundaryKey,
        fontStatus: fontStatus,
        home: TransactionDetailPage(
          controller: env.controller,
          transactionId: t3!,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    final outFile = await captureVisualPngIfEnabled(
      tester,
      boundaryKey: boundaryKey,
      fileName: 'figma_cmp_detail.png',
    );
    if (kVisualCaptureEnabled) {
      expect(outFile, isNotNull);
      debugPrint('[figma_compare] wrote ${outFile!.path}');
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });
}