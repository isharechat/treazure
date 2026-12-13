/// 收支统计页（整本账本口径，按币种分组，纯整数聚合与整数百分比）。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/money.dart';
import '../theme/treazure_theme.dart';
import '../widgets/money_widgets.dart';
import '../widgets/tactile_components.dart';
import '../widgets/yaya_illustrations.dart';

class StatsPage extends StatefulWidget {
  const StatsPage({super.key, required this.controller});

  final TreazureController controller;

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  int _txType = TxType.expense;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;
    final views = c.buildTransactionViews();

    // 按币种聚合收支
    final expenseByCurrency = <String, int>{};
    final incomeByCurrency = <String, int>{};
    final categoryTotals = <String, Map<String, int>>{};

    for (final item in views) {
      final tx = item.row;
      if (tx.txType == TxType.expense) {
        expenseByCurrency[item.accountCurrency] =
            (expenseByCurrency[item.accountCurrency] ?? 0) + tx.amount;
      } else if (tx.txType == TxType.income) {
        incomeByCurrency[item.accountCurrency] =
            (incomeByCurrency[item.accountCurrency] ?? 0) + tx.amount;
      }
      if (tx.txType == _txType) {
        final curMap = categoryTotals.putIfAbsent(
          item.accountCurrency,
          () => <String, int>{},
        );
        final catName = item.categoryName ?? '未分类';
        curMap[catName] = (curMap[catName] ?? 0) + tx.amount;
      }
    }

    final currencies = <String>{
      ...expenseByCurrency.keys,
      ...incomeByCurrency.keys,
    }.toList()..sort();

    return ListView(
      padding: const EdgeInsets.all(TreazureTheme.spaceMd),
      children: [
        Row(
          children: [
            Text('收支分析', style: t.headlineLg),
            const Spacer(),
            StatusPill(label: '整本账本口径', accentColor: t.lavenderSoft),
          ],
        ),
        const SizedBox(height: TreazureTheme.spaceMd),
        if (currencies.isEmpty)
          TactileCard(
            child: Row(
              children: [
                const Expanded(child: Text('记下第一笔支出或收入后，这里会自动按币种统计分析')),
                const YayaGuardIllustration(
                  scene: YayaScene.calmEmpty,
                  width: 66,
                  height: 50,
                ),
              ],
            ),
          )
        else ...[
          for (final cur in currencies) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TactileCard(
                backgroundColor: t.heroNight,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$cur 收支结余',
                      style: t.labelLg.copyWith(color: t.butter),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '总支出',
                                style: t.bodySm.copyWith(
                                  color: const Color(0xFFC4B49F),
                                ),
                              ),
                              MoneyText(
                                minorUnits: expenseByCurrency[cur] ?? 0,
                                currency: cur,
                                size: MoneySize.md,
                                color: const Color(0xFFFAF9F3),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '总收入',
                                style: t.bodySm.copyWith(
                                  color: const Color(0xFFC4B49F),
                                ),
                              ),
                              MoneyText(
                                minorUnits: incomeByCurrency[cur] ?? 0,
                                currency: cur,
                                size: MoneySize.md,
                                color: t.income,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 6),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: TxType.expense, label: Text('支出分类占比')),
              ButtonSegment(value: TxType.income, label: Text('收入分类占比')),
            ],
            selected: {_txType},
            onSelectionChanged: (s) => setState(() => _txType = s.first),
          ),
          const SizedBox(height: TreazureTheme.spaceSm),
          for (final curEntry in categoryTotals.entries) ...[
            Builder(
              builder: (context) {
                final total = curEntry.value.values.fold(0, (a, b) => a + b);
                final sorted = curEntry.value.entries.toList()
                  ..sort((a, b) => b.value.compareTo(a.value));
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TactileCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${curEntry.key} 分类构成', style: t.headlineSm),
                        const SizedBox(height: 10),
                        for (final cat in sorted) ...[
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(cat.key, style: t.labelMd),
                                    ),
                                    Text(
                                      '${integerPercent(cat.value, total)}%',
                                      style: t.labelMd.copyWith(
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    MoneyText(
                                      minorUnits: cat.value,
                                      currency: curEntry.key,
                                      size: MoneySize.sm,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    minHeight: 8,
                                    value: total == 0 ? 0 : cat.value / total,
                                    backgroundColor: t.surfaceSunken,
                                    valueColor: AlwaysStoppedAnimation(
                                      _txType == TxType.expense
                                          ? t.butterDeep
                                          : t.mintDeep,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ],
    );
  }
}
