import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:treazure/domain/sync/app_terminology.dart';
import 'package:treazure/ui/theme/treazure_theme.dart';
import 'package:treazure/ui/widgets/treazure_plugins.dart';

Widget _wrapPluginHost(Widget child) {
  return MaterialApp(
    scrollBehavior: const TreazureScrollBehavior(),
    theme: buildTreazureMaterialTheme(TreazureTheme.light),
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets('TreazureScrollBehavior 全局移除安卓拉伸越界与光晕效应', (tester) async {
    await tester.pumpWidget(
      _wrapPluginHost(
        ListView.builder(
          itemCount: 20,
          itemBuilder: (_, idx) => ListTile(title: Text('账单 $idx')),
        ),
      ),
    );
    expect(find.byType(StretchingOverscrollIndicator), findsNothing);
    expect(find.byType(GlowingOverscrollIndicator), findsNothing);
  });

  testWidgets('TreazureRefreshBox 下拉触发刷新且不会垂直拉伸内容卡片', (tester) async {
    var refreshed = 0;
    const cardKey = Key('probe_card');

    await tester.pumpWidget(
      _wrapPluginHost(
        TreazureRefreshBox(
          onRefresh: () async {
            refreshed += 1;
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: ClampingScrollPhysics(),
            ),
            children: const [
              SizedBox(
                key: cardKey,
                height: 120,
                child: Text('内容卡片'),
              ),
            ],
          ),
        ),
      ),
    );

    final initialHeight = tester.getSize(find.byKey(cardKey)).height;
    expect(initialHeight, 120);

    // 模拟向下拉动超过阈值并测量期间卡片高度始终保持 120（零拉伸）
    final gesture = await tester.startGesture(const Offset(200, 120));
    await gesture.moveBy(const Offset(0, 140));
    await tester.pump();
    expect(tester.getSize(find.byKey(cardKey)).height, 120);
    expect(find.textContaining('召唤嘿咻同步'), findsOneWidget);

    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();

    expect(refreshed, 1);
    expect(tester.getSize(find.byKey(cardKey)).height, 120);
  });

  testWidgets('TreazureDropdownField 弹出手账选项浮层并选中回调', (tester) async {
    var current = 'CNY';
    await tester.pumpWidget(
      _wrapPluginHost(
        StatefulBuilder(
          builder: (context, setState) => Padding(
            padding: const EdgeInsets.all(16),
            child: TreazureDropdownField<String>(
              label: '默认币种',
              sheetTitle: '选择默认币种',
              value: current,
              options: const [
                TreazureDropdownOption(value: 'CNY', label: '人民币 CNY'),
                TreazureDropdownOption(value: 'USD', label: '美元 USD'),
                TreazureDropdownOption(value: 'JPY', label: '日元 JPY'),
              ],
              onChanged: (v) => setState(() => current = v),
            ),
          ),
        ),
      ),
    );

    expect(find.text('人民币 CNY'), findsOneWidget);
    await tester.tap(find.text('人民币 CNY'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('选择默认币种'), findsOneWidget);
    await tester.tap(find.text('美元 USD'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(current, 'USD');
    expect(find.text('美元 USD'), findsOneWidget);
  });

  testWidgets('showTreazureDateTimePicker 与 showTreazureDateRangePicker 可正常选取并返回结果', (
    tester,
  ) async {
    DateTime? pickedDt;
    DateTimeRange? pickedRange;

    await tester.pumpWidget(
      _wrapPluginHost(
        Builder(
          builder: (context) => Column(
            children: [
              ElevatedButton(
                onPressed: () async {
                  pickedDt = await showTreazureDateTimePicker(
                    context,
                    initialDateTime: DateTime(2026, 12, 14, 10, 30),
                  );
                },
                child: const Text('打开日期时间'),
              ),
              ElevatedButton(
                onPressed: () async {
                  pickedRange = await showTreazureDateRangePicker(
                    context,
                    initialRange: DateTimeRange(
                      start: DateTime(2026, 12, 1),
                      end: DateTime(2026, 12, 14),
                    ),
                  );
                },
                child: const Text('打开日期区间'),
              ),
            ],
          ),
        ),
      ),
    );

    // 1. 单日时间选择：选 20 号 + 小时 +1 -> 2026-12-20 11:30
    await tester.tap(find.text('打开日期时间'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('2026年12月'), findsOneWidget);
    await tester.tap(find.text('20').last);
    await tester.pump();
    await tester.tap(find.text('+').first);
    await tester.pump();
    await tester.tap(find.byKey(const Key('treazure_date_confirm_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(pickedDt, DateTime(2026, 12, 20, 11, 30));

    // 2. 日期区间选择：点击「本月」预设
    await tester.tap(find.text('打开日期区间'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('本月'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('treazure_date_confirm_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(pickedRange, isNotNull);
    expect(pickedRange!.start.day, 1);
  });

  testWidgets('TreazureLoadingView 展示罗小黑主题加载动效且零技术术语', (tester) async {
    await tester.pumpWidget(
      _wrapPluginHost(const TreazureLoadingView(message: '正在翻开手账…')),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('正在翻开手账…'), findsOneWidget);
    for (final widget in tester.widgetList<Text>(find.byType(Text))) {
      final text = widget.data ?? '';
      expect(containsForbiddenTechnicalTerm(text), isFalse);
    }
  });
}
