import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:treazure/domain/ledger/ledger_rules.dart';
import 'package:treazure/ui/pages/search_filter_page.dart';
import 'package:treazure/ui/pages/main_shell_page.dart';
import 'package:treazure/ui/pages/transaction_editor_page.dart';
import 'package:treazure/ui/widgets/money_widgets.dart';
import 'package:treazure/ui/widgets/filter_drawer_sheet.dart';
import 'package:treazure/ui/pages/transaction_detail_page.dart';
import 'package:treazure/ui/theme/treazure_theme.dart';

import 'visual_capture_helper.dart';

void main() {
  test('跨年按到账日筛选，退款不算收入，搜索小票号且不同字段不能串联命中', () async {
    final env = await buildVisualCaptureController();
    final c = env.controller;
    addTearDown(() async {
      c.dispose();
      await env.manager.closeAll();
      await env.dir.delete(recursive: true);
    });
    await c.createBook(name: '跨年', autoSync: false);
    final accountId = c.activeAccounts.first.id;
    final dec = DateTime(2026, 12, 31, 23, 59, 59, 999);
    final jan = DateTime(2027, 1);
    final purchase = await c.createTransaction(
      accountId: accountId,
      txType: TxType.expense,
      amount: 1005,
      occurredAtMs: dec.millisecondsSinceEpoch,
      note: '小票',
      metadataPatch: {'receipt': 'INV-0105'},
    );
    final refund = await c.createRefundTransaction(
      originalTxId: purchase,
      amount: 101,
      occurredAtMs: jan.millisecondsSinceEpoch,
    );
    expect(
      c.buildTransactionViews(startDate: dec, endDate: dec).single.row.id,
      purchase,
    );
    expect(
      c.buildTransactionViews(startDate: jan, endDate: jan).single.row.id,
      refund,
    );
    expect(
      c.buildTransactionViews(searchQuery: 'inv-0105').single.row.id,
      purchase,
    );
    expect(c.buildTransactionViews(searchQuery: '小票未分类'), isEmpty);
    expect(c.buildTransactionViews(filterTxType: TxType.income), isEmpty);
    // M6 现金口径：跨月退款不回溯净额化原月行，原行保留毛额，
    // 退款作为独立行计入退款月现金流入，且不计入收入。
    expect(c.transactionViewById(purchase)!.netExpenseAmount, 1005);
    expect(c.transactionViewById(purchase)!.refundedAmount, 101);
    expect(c.transactionViewById(refund)!.isCrossMonthRefund, isTrue);
  });

  testWidgets('搜索保留传入账户，草稿确认之前不要替换结果，退款单独筛选', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final env = (await tester.runAsync(buildVisualCaptureController))!;
    final c = env.controller;
    addTearDown(
      () => tester.runAsync(() async {
        c.dispose();
        await env.manager.closeAll();
        await env.dir.delete(recursive: true);
      }),
    );
    late String account;
    late String id;
    await tester.runAsync(() async {
      await c.createBook(name: '样本', autoSync: false);
      account = c.activeAccounts.first.id;
      final other = await c.createAccount(
        name: '零钱',
        accountType: 'CASH',
        currency: 'CNY',
      );
      final now = DateTime.now().millisecondsSinceEpoch;
      id = await c.createTransaction(
        accountId: account,
        txType: TxType.expense,
        amount: 1100,
        occurredAtMs: now,
        note: '消费',
      );
      await c.createRefundTransaction(
        originalTxId: id,
        amount: 100,
        occurredAtMs: now + 1,
        note: '已到账',
      );
      await c.createTransaction(
        accountId: other,
        txType: TxType.income,
        amount: 200,
        occurredAtMs: now + 2,
        note: '其他账户',
      );
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTreazureMaterialTheme(TreazureTheme.light),
        home: SearchFilterPage(controller: c, initialAccountId: account),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('消费'), findsOneWidget);
    expect(find.text('已到账'), findsOneWidget);
    expect(find.textContaining('共找到'), findsNothing);
    expect(find.text('其他账户'), findsNothing);
    Future<void> tapKey(String key) async {
      final f = find.byKey(Key(key));
      await tester.ensureVisible(f);
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    Future<void> stage() async {
      await tapKey('search_filter_drawer_button');
      await tapKey('filter_row_types');
      await tester.tap(find.text('退款').last);
      await tester.pumpAndSettle();
      await tapKey('filter_section_confirm_button');
    }

    await stage();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('消费'), findsOneWidget);
    expect(find.text('已到账'), findsOneWidget);
    expect(find.textContaining('共找到'), findsNothing);
    await stage();
    await tapKey('filter_drawer_apply_button');
    expect(find.text('已到账'), findsOneWidget);
    expect(find.text('消费'), findsNothing);
    await tester.tap(find.text('已到账'));
    await tester.pumpAndSettle();
    expect(find.byType(TransactionDetailPage), findsOneWidget);
    expect(find.byKey(Key('detail_related_tx_$id')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final reduced in [false, true]) {
    testWidgets('连续输入和切换、半程拖回、前后台、双击保存、编辑取消、删除撤销（减少动态效果 $reduced）', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final env = (await tester.runAsync(buildVisualCaptureController))!;
      final c = env.controller;
      addTearDown(
        () => tester.runAsync(() async {
          c.dispose();
          await env.manager.closeAll();
          await env.dir.delete(recursive: true);
        }),
      );
      await tester.runAsync(() => c.createBook(name: '离线草稿', autoSync: false));
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTreazureMaterialTheme(TreazureTheme.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
            child: child!,
          ),
          home: MainShellPage(controller: c),
        ),
      );
      await tester.pumpAndSettle();
      Finder byId(String key) => find.byKey(Key(key));
      Future<void> tapKey(String key) async {
        await tester.tap(byId(key));
        await tester.pumpAndSettle();
      }

      Future<void> flushWrites() async {
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 120));
        });
        await tester.pumpAndSettle();
      }

      await tapKey('nav_record_button');
      final editor = find.byType(TransactionEditorPage);
      final keypad = byId('tx_amount_keypad');
      for (final digit in ['1', '2', '.', '0', '7', '8']) {
        await tester.tap(
          find.descendant(of: keypad, matching: find.text(digit)),
        );
      }
      await tester.pump();
      expect(tester.widget<AmountKeypad>(keypad).rawInput, '12.07');
      for (final label in ['收入', '转账', '收入', '支出']) {
        await tester.tap(
          find.descendant(of: editor, matching: find.text(label)),
        );
        await tester.pump();
        expect(
          find.descendant(
            of: editor,
            matching: find.byType(SingleChildScrollView),
          ),
          findsOneWidget,
        );
        expect(
          byId('tx_category_grid'),
          label == '转账' ? findsNothing : findsOneWidget,
        );
      }
      final parents = c
          .topCategoriesForTxType(CategoryTxType.expense)
          .take(5)
          .where((cat) => c.subCategoriesOf(cat.id).isNotEmpty)
          .toList();
      expect(parents.length, greaterThan(1));
      for (final i in [1, 0, 1, 0]) {
        final cat = parents[i];
        await tester.tap(byId('tx_parent_cat_${cat.id}'));
        await tester.pump();
        expect(
          byId('tx_sub_cat_${c.subCategoriesOf(cat.id).first.id}'),
          findsOneWidget,
        );
        expect(
          byId('tx_sub_cat_${c.subCategoriesOf(parents[1 - i].id).first.id}'),
          findsNothing,
        );
      }
      final gesture = await tester.startGesture(
        tester.getCenter(byId('tx_editor_drag_handle')),
      );
      await gesture.moveBy(const Offset(0, 32));
      await tester.pump();
      await gesture.moveBy(const Offset(0, 300));
      await tester.pump(const Duration(milliseconds: 240));
      await gesture.moveBy(const Offset(0, -265));
      await tester.pump(const Duration(milliseconds: 200));
      await gesture.up();
      await tester.pumpAndSettle();
      for (final phase in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(phase);
      }
      await tester.pumpAndSettle();
      expect(tester.widget<AmountKeypad>(keypad).rawInput, '12.07');
      final save = byId('tx_save_button');
      await tester.tap(save);
      await tester.tap(save);
      await flushWrites();
      expect(editor, findsNothing);
      expect(c.activeTransactions.single.amount, 1207);
      final id = c.activeTransactions.single.id;
      await tapKey('tx_row_title_$id');
      await tapKey('tx_detail_edit_button');
      await tester.enterText(byId('tx_note_field'), '撤回草稿');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(c.activeTransactions.single.note, isNull);
      await tapKey('tx_detail_edit_button');
      await tester.enterText(byId('tx_note_field'), '确认新备注');
      await tester.tap(save);
      await flushWrites();
      expect(c.activeTransactions.single.note, '确认新备注');
      expect(c.activeTransactions.single.id, id);
      await tapKey('tx_detail_delete_button');
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(c.activeTransactions.single.id, id);
      await tapKey('tx_detail_delete_button');
      await tester.tap(find.text('确认删除'));
      await flushWrites();
      expect(c.activeTransactions, isEmpty);
      await tester.tap(find.text('撤销'));
      await flushWrites();
      expect(c.activeTransactions.single.id, id);
      expect(c.activeTransactions.single.amount, 1207);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('统计下钻保留日期、币种、账户及账本，跨账本打开前可取消', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final env = (await tester.runAsync(buildVisualCaptureController))!;
    final c = env.controller;
    addTearDown(
      () => tester.runAsync(() async {
        c.dispose();
        await env.manager.closeAll();
        await env.dir.delete(recursive: true);
      }),
    );
    late String source, active, account;
    final when = DateTime(2026, 12, 31, 23, 59);
    await tester.runAsync(() async {
      source = await c.createBook(name: '出差', autoSync: false);
      account = c.activeAccounts.first.id;
      for (final offset in [0, 1]) {
        await c.createTransaction(
          accountId: account,
          txType: TxType.expense,
          amount: 1234,
          occurredAtMs: when.add(Duration(days: offset)).millisecondsSinceEpoch,
          note: '报销-$offset',
        );
      }
      final other = await c.createAccount(
        name: '现金',
        currency: 'CNY',
        accountType: 'CASH',
      );
      await c.createTransaction(
        accountId: other,
        txType: TxType.expense,
        amount: 500,
        occurredAtMs: when.millisecondsSinceEpoch,
        note: '其他账户',
      );
      active = await c.createBook(name: '生活', autoSync: false);
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTreazureMaterialTheme(TreazureTheme.light),
        home: SearchFilterPage(
          controller: c,
          initialCurrency: 'CNY',
          initialSelection: TreazureFilterSelection(
            bookIds: {source, active},
            txTypes: {TxType.expense},
            accountIds: {account},
            actorNames: const {},
            timePreset: FilterTimePreset.custom,
            customRange: DateTimeRange(start: when, end: when),
          ),
        ),
      ),
    );
    Future<void> flush() async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();
    }

    await flush();
    expect(find.text('报销-0'), findsOneWidget);
    expect(find.text('报销-1'), findsNothing);
    expect(find.text('其他账户'), findsNothing);
    await tester.tap(find.text('报销-0'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(c.activeBookId, active);
    await tester.tap(find.text('报销-0'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('切换并查看'));
    await flush();
    expect(c.activeBookId, source);
    expect(find.byType(TransactionDetailPage), findsOneWidget);
    expect(find.text('出差'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await flush();
    expect(find.text('报销-0'), findsOneWidget);
    expect(find.text('报销-0'), findsOneWidget);
    expect(find.text('报销-1'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('搜索空态不显示结果数量或重复提示', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final env = (await tester.runAsync(buildVisualCaptureController))!;
    final c = env.controller;
    addTearDown(
      () => tester.runAsync(() async {
        c.dispose();
        await env.manager.closeAll();
        await env.dir.delete(recursive: true);
      }),
    );

    await tester.runAsync(() async {
      await c.createBook(name: '空账本', autoSync: false);
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTreazureMaterialTheme(TreazureTheme.light),
        home: SearchFilterPage(controller: c),
      ),
    );

    Future<void> flush() async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();
    }

    await flush();
    expect(find.text('没有找到匹配账单'), findsOneWidget);
    expect(find.textContaining('共找到'), findsNothing);
    expect(find.text('换个关键词或放宽筛选条件试试'), findsNothing);

    await tester.enterText(find.byKey(const Key('search_filter_input')), '不存在');
    await flush();
    expect(find.text('没有找到匹配账单'), findsOneWidget);
    expect(find.textContaining('共找到'), findsNothing);
    expect(find.text('换个关键词或放宽筛选条件试试'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
