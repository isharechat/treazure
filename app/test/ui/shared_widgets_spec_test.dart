import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:treazure/app/treazure_controller.dart';
import 'package:treazure/data/local/app_database.dart';
import 'package:treazure/domain/ledger/category_appearance.dart';
import 'package:treazure/domain/ledger/ledger_rules.dart';
import 'package:treazure/ui/theme/treazure_theme.dart';
import 'package:treazure/ui/widgets/category_appearance_picker.dart';
import 'package:treazure/ui/widgets/luo_xiaohei_assets.dart';
import 'package:treazure/ui/widgets/money_widgets.dart';
import 'package:treazure/ui/widgets/note_image_sheet.dart';
import 'package:treazure/ui/widgets/tactile_components.dart';
import 'package:treazure/ui/widgets/transaction_row.dart';
import 'package:treazure/ui/widgets/treazure_plugins.dart';

Widget _wrapApp(Widget child, {TreazureTheme theme = TreazureTheme.light}) {
  return MaterialApp(
    theme: buildTreazureMaterialTheme(theme),
    home: Scaffold(body: child),
  );
}

TransactionViewItem _sampleTxItem({
  String id = 'tx-1',
  int syncStatus = SyncStatus.synced,
  int refundedAmount = 0,
  String localDate = '2026-12-18',
  String? note = '生椰拿铁',
}) {
  return TransactionViewItem(
    row: LedgerTransaction(
      id: id,
      version: 1,
      isDeleted: false,
      createdAtMs: 1797552000000,
      updatedAtMs: 1797552000000,
      syncStatus: syncStatus,
      localRev: 1,
      missingParentAttempts: 0,
      bookId: 'book-1',
      accountId: 'acc-1',
      categoryId: 'cat-1',
      txType: TxType.expense,
      amount: 1990,
      occurredAtMs: 1797552000000,
      note: note,
      metadataJson: '{}',
    ),
    accountName: '微信钱包',
    accountCurrency: 'CNY',
    parentCategoryName: '餐饮',
    leafCategoryName: '咖啡',
    categoryName: '餐饮 · 咖啡',
    categoryIcon: 'local_cafe',
    categoryColorHex: '#F7C97E',
    localDate: localDate,
    localYear: 2026,
    localMonth: 12,
    localDay: 18,
    refundedAmount: refundedAmount,
    refundCount: refundedAmount > 0 ? 1 : 0,
  );
}

void main() {
  group('F21 · 设计系统 Token、字阶与键盘规格对齐 3:560', () {
    test('TreazureTheme.light 与 dark 语义色、新增 Token 与 copyWith/lerp 对齐规范', () {
      const light = TreazureTheme.light;
      const dark = TreazureTheme.dark;

      expect(light.income, const Color(0xFF2F8A35));
      expect(light.coralInk, const Color(0xFFA63832));
      expect(light.softMint, const Color(0xFFE3F4DF));
      expect(light.softButter, const Color(0xFFFBF0B2));
      expect(light.sheetCanvas, const Color(0xFFF8F6EF));
      expect(light.progressTrack, const Color(0xFFE8DCC6));
      expect(light.progressOver, const Color(0xFFD66C61));

      expect(dark.softMint, isNot(light.softMint));
      expect(dark.softButter, isNot(light.softButter));
      expect(dark.sheetCanvas, isNot(light.sheetCanvas));
      expect(dark.progressTrack, isNot(light.progressTrack));
      expect(dark.progressOver, isNot(light.progressOver));

      final copied = light.copyWith(
        softMint: const Color(0xFF112233),
        sheetCanvas: const Color(0xFF445566),
      );
      expect(copied.softMint, const Color(0xFF112233));
      expect(copied.sheetCanvas, const Color(0xFF445566));
      expect(copied.progressTrack, light.progressTrack);

      final mid = light.lerp(dark, 0.5);
      expect(
        mid.sheetCanvas,
        Color.lerp(light.sheetCanvas, dark.sheetCanvas, 0.5),
      );
      expect(
        mid.progressOver,
        Color.lerp(light.progressOver, dark.progressOver, 0.5),
      );
    });

    test('5 档新增字阶规格与字体声明对齐 34:614-631', () {
      const t = TreazureTheme.light;

      expect(t.sectionTitle.fontSize, 17);
      expect(t.sectionTitle.height, closeTo(22 / 17, 1e-6));
      expect(t.sectionTitle.fontWeight, FontWeight.w700);
      expect(t.sectionTitle.fontFamilyFallback, contains('Noto Sans SC'));

      expect(t.listTitle.fontSize, 15);
      expect(t.listTitle.height, closeTo(20 / 15, 1e-6));
      expect(t.listTitle.fontWeight, FontWeight.w700);
      expect(t.listTitle.fontFamilyFallback, contains('Noto Sans SC'));

      expect(t.controlLabel.fontSize, 13);
      expect(t.controlLabel.height, closeTo(18 / 13, 1e-6));
      expect(t.controlLabel.fontWeight, FontWeight.w700);
      expect(t.controlLabel.fontFamilyFallback, contains('Noto Sans SC'));

      expect(t.amountSub.fontSize, 19);
      expect(t.amountSub.height, closeTo(25 / 19, 1e-6));
      expect(t.amountSub.fontWeight, FontWeight.w800);
      expect(t.amountSub.fontFamily, 'PlusJakartaSans');
      expect(t.amountSub.fontFamilyFallback, contains('Plus Jakarta Sans'));

      expect(t.amountList.fontSize, 15);
      expect(t.amountList.height, closeTo(21 / 15, 1e-6));
      expect(t.amountList.fontWeight, FontWeight.w700);
      expect(t.amountList.fontFamily, 'PlusJakartaSans');
      expect(t.amountList.fontFamilyFallback, contains('Plus Jakarta Sans'));

      expect(t.amountXl.fontFamily, 'PlusJakartaSans');
      expect(t.amountXl.fontFamilyFallback, contains('Plus Jakarta Sans'));
      expect(t.amountLg.fontFamily, 'PlusJakartaSans');
      expect(t.amountLg.fontFamilyFallback, contains('Plus Jakarta Sans'));
      expect(t.amountMd.fontFamily, 'PlusJakartaSans');
      expect(t.amountMd.fontFamilyFallback, contains('Plus Jakarta Sans'));
    });

    testWidgets('AmountKeypad 按键高度 50 / 圆角 13 / 保存键 108，深色颜色选择器无硬编码纯白', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapApp(
          Column(
            children: [
              const MoneyText(minorUnits: 1990, size: MoneySize.list),
              AmountKeypad(
                rawInput: '19.9',
                currency: 'CNY',
                confirmEnabled: true,
                onChanged: (_) {},
                onConfirm: () {},
              ),
            ],
          ),
        ),
      );

      final oneContainer = tester
          .widgetList<Container>(find.byType(Container))
          .firstWhere(
            (c) =>
                c.constraints?.maxHeight == 50 &&
                c.decoration is BoxDecoration &&
                (c.decoration as BoxDecoration).borderRadius ==
                    BorderRadius.circular(13),
          );
      expect(oneContainer.constraints?.maxHeight, 50);

      final saveSize = tester.getSize(find.byKey(const Key('tx_save_button')));
      expect(saveSize.height, 108);

      final darkPreset = kCategoryPaletteColors.firstWhere((c) {
        final col = Color(0xFF000000 | int.parse(c.hex.substring(1), radix: 16));
        return col.computeLuminance() <= 0.45;
      });
      await tester.pumpWidget(
        _wrapApp(
          SingleChildScrollView(
            child: CategoryAppearancePicker(
              iconKey: 'restaurant',
              colorInput: darkPreset.hex,
              onIconSelected: (_) {},
              onColorInputChanged: (_) {},
            ),
          ),
          theme: TreazureTheme.dark,
        ),
      );
      await tester.pumpAndSettle();
      final checkIcon = tester.widget<Icon>(find.byIcon(Icons.check_rounded));
      expect(checkIcon.color, TreazureTheme.dark.surface);
    });
  });

  group('F22 · TreazureBackButton、TreazureBottomSheetShell 与统一 Toast', () {
    testWidgets('TreazureBackButton 默认 38×38 中文「返回」Tooltip 且支持自定义/默认返回回调', (
      tester,
    ) async {
      var customTapped = 0;
      await tester.pumpWidget(
        _wrapApp(
          Center(
            child: TreazureBackButton(
              onPressed: () => customTapped += 1,
            ),
          ),
        ),
      );

      final tooltip = tester.widget<Tooltip>(find.byType(Tooltip));
      expect(tooltip.message, '返回');
      final size = tester.getSize(find.byKey(const Key('treazure_back_button')));
      expect(size, const Size(38, 38));

      await tester.tap(find.byType(TreazureBackButton));
      await tester.pump();
      expect(customTapped, 1);

      // 无自定义 onPressed 时自动 maybePop 当前路由
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTreazureMaterialTheme(TreazureTheme.light),
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const Scaffold(
                      body: Center(child: TreazureBackButton()),
                    ),
                  ),
                ),
                child: const Text('进入二级页'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('进入二级页'));
      await tester.pumpAndSettle();
      expect(find.byType(TreazureBackButton), findsOneWidget);

      await tester.tap(find.byType(TreazureBackButton));
      await tester.pumpAndSettle();
      expect(find.text('进入二级页'), findsOneWidget);
    });

    testWidgets('TreazureBottomSheetShell 使用 sheetCanvas 底板、40×4 拖柄且超长内容不溢出', (
      tester,
    ) async {
      const shellKey = Key('probe_sheet_shell');
      await tester.pumpWidget(
        _wrapApp(
          TreazureBottomSheetShell(
            containerKey: shellKey,
            maxHeight: 200,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 15; i++)
                    SizedBox(height: 36, child: Text('条目 $i')),
                ],
              ),
            ),
          ),
        ),
      );

      final container = tester.widget<Container>(find.byKey(shellKey));
      final deco = container.decoration as BoxDecoration;
      expect(deco.color, TreazureTheme.light.sheetCanvas);

      final handleSize = tester.getSize(
        find.byKey(const Key('treazure_bottom_sheet_handle')),
      );
      expect(handleSize, const Size(40, 4));
      expect(tester.takeException(), isNull);
    });

    testWidgets('showTreazureSavedToast 深浅色均读取主题 Token（无硬编码色值）', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapApp(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showTreazureSavedToast(context),
              child: const Text('触发保存提示'),
            ),
          ),
          theme: TreazureTheme.dark,
        ),
      );

      await tester.tap(find.text('触发保存提示'));
      await tester.pump();
      final toastContainer = tester.widget<Container>(
        find.byKey(const Key('tx_saved_toast')),
      );
      expect(
        (toastContainer.decoration as BoxDecoration).color,
        TreazureTheme.dark.surfaceSunken,
      );
      expect(find.text('✓ 已保存'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 2400));
      expect(find.byKey(const Key('tx_saved_toast')), findsNothing);
    });
  });

  group('F23 · TreazureTransactionRow 参数生效与字阶 + NoteImageSheet 边框', () {
    testWidgets(
      'TreazureTransactionRow 支持 showFullDate / isSharedBook+actorName / showSyncBadges，并采用 15px 列表金额与 softMint 退款徽标',
      (tester) async {
        final item = _sampleTxItem(
          id: 'tx-spec',
          syncStatus: SyncStatus.conflict,
          refundedAmount: 500,
          localDate: '2026-12-18',
        );

        await tester.pumpWidget(
          _wrapApp(
            TreazureTransactionRow(
              item: item,
              readOnly: false,
              privacyMasked: false,
              actorName: '小黑',
              isSharedBook: true,
              showFullDate: true,
              showSyncBadges: true,
            ),
          ),
        );

        expect(find.byKey(const Key('tx_row_date_tx-spec')), findsOneWidget);
        expect(find.text('2026-12-18'), findsOneWidget);
        expect(find.byKey(const Key('tx_row_actor_tx-spec')), findsOneWidget);
        expect(find.text('记录人 · 小黑'), findsOneWidget);
        expect(
          find.byKey(const Key('tx_row_sync_badge_tx-spec')),
          findsOneWidget,
        );

        final money = tester.widget<MoneyText>(
          find.byKey(const Key('tx_row_amount_tx-spec')),
        );
        expect(money.size, MoneySize.list);

        final refundBadge = tester.widget<DecoratedBox>(
          find.byKey(const Key('tx_row_refund_badge_tx-spec')),
        );
        expect(
          (refundBadge.decoration as BoxDecoration).color,
          TreazureTheme.light.softMint,
        );
      },
    );

    testWidgets('NoteImageSheet 输入框禁用多余边框，且图片移除钮采用手账描边容器而非裸 CircleAvatar', (
      tester,
    ) async {
      final tmpDir = Directory.systemTemp.createTempSync('note_sheet_spec_');
      addTearDown(() {
        if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
      });
      final fakeImg = File('${tmpDir.path}/sample.jpg')
        ..writeAsBytesSync(const [0xFF, 0xD8, 0xFF, 0xD9]);

      await tester.pumpWidget(
        _wrapApp(
          NoteImageSheet(
            initialNote: '测试备注',
            initialImages: [fakeImg],
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(TreazureBottomSheetShell), findsOneWidget);
      final field = tester.widget<TextField>(
        find.byKey(const Key('note_editor_text')),
      );
      expect(field.decoration?.border, InputBorder.none);
      expect(field.decoration?.enabledBorder, InputBorder.none);
      expect(field.decoration?.focusedBorder, InputBorder.none);
      expect(field.decoration?.filled, isFalse);
      expect(find.byType(CircleAvatar), findsNothing);
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    });
  });

  group('F24 · NotchedMascotHeroCard 统一完整矩形 + 日期时间贴底抽屉快捷项与滚轮', () {
    testWidgets('NotchedMascotHeroCard 默认无缺口（notchHeight == 0）且双态均正常渲染', (
      tester,
    ) async {
      const card = NotchedMascotHeroCard(
        mascot: OfficialHeroMascot.ledger,
        child: Text('本月结余'),
      );
      expect(card.notchHeight, 0);

      await tester.pumpWidget(
        _wrapApp(
          const Column(
            children: [
              card,
              SizedBox(height: 12),
              NotchedMascotHeroCard(child: Text('无官图兜底')),
            ],
          ),
        ),
      );
      await tester.pump();
      expect(find.text('本月结余'), findsOneWidget);
      expect(find.text('无官图兜底'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'showTreazureDateTimePicker 为贴底抽屉，点击「昨天」「前天」回填日期且支持展开年月/时分滚轮',
      (tester) async {
        DateTime? picked;
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final yesterday = today.subtract(const Duration(days: 1));
        final dayBeforeYesterday = today.subtract(const Duration(days: 2));

        await tester.pumpWidget(
          _wrapApp(
            Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  picked = await showTreazureDateTimePicker(
                    context,
                    initialDateTime: DateTime(
                      today.year,
                      today.month,
                      today.day,
                      9,
                      41,
                    ),
                  );
                },
                child: const Text('打开时间抽屉'),
              ),
            ),
          ),
        );

        // 1) 点「昨天」并确认
        await tester.tap(find.text('打开时间抽屉'));
        await tester.pumpAndSettle();
        expect(find.byType(TreazureBottomSheetShell), findsOneWidget);
        expect(find.text('今天'), findsOneWidget);
        expect(find.text('昨天'), findsOneWidget);
        expect(find.text('前天'), findsOneWidget);

        await tester.tap(find.byKey(const Key('treazure_date_quick_1')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('treazure_date_confirm_button')));
        await tester.pumpAndSettle();
        expect(
          picked,
          DateTime(yesterday.year, yesterday.month, yesterday.day, 9, 41),
        );

        // 2) 点「前天」，同时展开年月滚轮与时分滚轮无布局报错
        await tester.tap(find.text('打开时间抽屉'));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('treazure_date_month_year_toggle')),
        );
        await tester.pump();
        expect(
          find.byKey(const Key('treazure_date_year_month_wheel')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('treazure_date_time_toggle')));
        await tester.pump();
        expect(
          find.byKey(const Key('treazure_time_hour_minute_wheel')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('treazure_date_quick_2')));
        await tester.pump();
        final confirmBtn = find.byKey(
          const Key('treazure_date_confirm_button'),
        );
        await tester.ensureVisible(confirmBtn);
        await tester.pump();
        await tester.tap(confirmBtn);
        await tester.pumpAndSettle();
        expect(
          picked,
          DateTime(
            dayBeforeYesterday.year,
            dayBeforeYesterday.month,
            dayBeforeYesterday.day,
            9,
            41,
          ),
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
