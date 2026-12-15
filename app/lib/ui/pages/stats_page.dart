/// 核心-4 统计与分析页（分类构成 2px 可可描边环形图 + 交互柱状趋势 + 嘿咻悬浮气泡 + 2 级分类下钻）。
///
/// 硬规则：
/// - 严禁跨币种直接相加，仅针对所选单一币种统计（如存在多币种则提供单选胶囊切换）；
/// - 金额、日均金额（`total ~/ days`）与百分比（`integerPercent`）全程采用整数计算；
/// - 底部列表预留 112px 内边距以避让悬浮胶囊底栏。
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/money.dart';
import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';
import '../widgets/luo_xiaohei_assets.dart';
import '../widgets/money_widgets.dart';
import '../widgets/tactile_components.dart';
import '../widgets/treazure_plugins.dart';
import 'search_filter_page.dart';

enum _StatsPeriod { month, year, custom }

class StatsPage extends StatefulWidget {
  const StatsPage({super.key, required this.controller});

  final TreazureController controller;

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsComputedData {
  const _StatsComputedData({
    required this.dataVersion,
    required this.bookId,
    required this.txType,
    required this.period,
    required this.year,
    required this.month,
    required this.customRange,
    required this.selectedCurrency,
    required this.start,
    required this.endInclusive,
    required this.windowDays,
    required this.currencies,
    required this.activeCurrency,
    required this.totalAmount,
    required this.dailyAverage,
    required this.buckets,
    required this.defaultBucketIdx,
    required this.groups,
    required this.isEmpty,
  });

  final int dataVersion;
  final String? bookId;
  final int txType;
  final _StatsPeriod period;
  final int year;
  final int month;
  final DateTimeRange? customRange;
  final String? selectedCurrency;
  final DateTime start;
  final DateTime endInclusive;
  final int windowDays;
  final List<String> currencies;
  final String activeCurrency;
  final int totalAmount;
  final int dailyAverage;
  final List<_TrendBucket> buckets;
  final int? defaultBucketIdx;
  final List<_CategoryGroupStat> groups;
  final bool isEmpty;
}

class _StatsPageState extends State<StatsPage> {
  int _txType = TxType.expense;
  _StatsPeriod _period = _StatsPeriod.month;
  late int _year;
  late int _month;
  DateTimeRange? _customRange;
  String? _selectedCurrency;
  int _periodDirection = 1;

  final ValueNotifier<int?> _selectedBucketNotifier = ValueNotifier<int?>(null);
  final ValueNotifier<Set<String>> _expandedGroupsNotifier =
      ValueNotifier<Set<String>>(const <String>{});
  bool _initializedExpansion = false;
  _StatsComputedData? _computedCache;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _year = now.year;
    _month = now.month;
  }

  @override
  void dispose() {
    _selectedBucketNotifier.dispose();
    _expandedGroupsNotifier.dispose();
    super.dispose();
  }

  void _resetSelectionState() {
    _selectedBucketNotifier.value = null;
    _initializedExpansion = false;
  }

  void _stepPeriod(int delta) {
    _resetSelectionState();
    setState(() {
      _periodDirection = delta >= 0 ? 1 : -1;
      if (_period == _StatsPeriod.year) {
        _year += delta;
      } else if (_period == _StatsPeriod.month) {
        final next = DateTime(_year, _month + delta, 1);
        _year = next.year;
        _month = next.month;
      }
    });
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final initial = _customRange ??
        DateTimeRange(
          start: DateTime(now.year, now.month, 1),
          end: DateTime(now.year, now.month, now.day),
        );
    final picked = await showTreazureDateRangePicker(
      context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 2, 12, 31),
      initialRange: initial,
    );
    if (picked != null && mounted) {
      _resetSelectionState();
      setState(() {
        _periodDirection = 1;
        _period = _StatsPeriod.custom;
        _customRange = picked;
      });
    }
  }

  Future<void> _openBookSwitcher(TreazureController c) async {
    final t = TreazureTheme.of(context);
    final books = c.books;
    if (books.isEmpty) return;
    await showTreazureModalSheet<void>(
      context: context,
      builder: (sheetCtx) => Container(
        margin: const EdgeInsets.all(TreazureTheme.spaceMd),
        padding: const EdgeInsets.all(TreazureTheme.spaceLg),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(TreazureTheme.radiusXl),
          border: Border.all(color: t.ink, width: TreazureTheme.strokeRegular),
          boxShadow: t.hardLg,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('切换统计账本', style: t.headlineSm),
              const SizedBox(height: 12),
              for (final b in books)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TactileCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    backgroundColor: b.bookId == c.activeBookId
                        ? t.butter
                        : t.surface,
                    showShadow: false,
                    onTap: () async {
                      Navigator.of(sheetCtx).pop();
                      await c.switchBook(b.bookId);
                      if (mounted) {
                        _resetSelectionState();
                        setState(() {
                          _selectedCurrency = null;
                        });
                      }
                    },
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(b.displayName, style: t.labelLg),
                        ),
                        StatusPill(label: b.currency, accentColor: t.mint),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  (DateTime start, DateTime endInclusive, int totalDays) _resolveWindow() {
    switch (_period) {
      case _StatsPeriod.month:
        final start = DateTime(_year, _month, 1);
        final end = DateTime(_year, _month + 1, 0, 23, 59, 59, 999);
        return (start, end, end.day);
      case _StatsPeriod.year:
        final start = DateTime(_year, 1, 1);
        final end = DateTime(_year, 12, 31, 23, 59, 59, 999);
        final days = DateTime(_year + 1, 1, 1).difference(start).inDays;
        return (start, end, days < 1 ? 365 : days);
      case _StatsPeriod.custom:
        final now = DateTime.now();
        final range = _customRange ??
            DateTimeRange(
              start: DateTime(now.year, now.month, 1),
              end: DateTime(now.year, now.month, now.day),
            );
        final start = DateTime(
          range.start.year,
          range.start.month,
          range.start.day,
        );
        final end = DateTime(
          range.end.year,
          range.end.month,
          range.end.day,
          23,
          59,
          59,
          999,
        );
        final days = end.difference(start).inDays + 1;
        return (start, end, days < 1 ? 1 : days);
    }
  }

  _StatsComputedData _resolveStatsData(TreazureController c) {
    final cached = _computedCache;
    if (cached != null &&
        cached.dataVersion == c.dataVersion &&
        cached.bookId == c.activeBookId &&
        cached.txType == _txType &&
        cached.period == _period &&
        cached.year == _year &&
        cached.month == _month &&
        cached.customRange == _customRange &&
        cached.selectedCurrency == _selectedCurrency) {
      return cached;
    }

    final (start, endInclusive, windowDays) = _resolveWindow();
    final List<TransactionViewItem> inWindow;
    if (_period == _StatsPeriod.month) {
      inWindow = [
        for (final item in c.transactionViewsForMonth(_year, _month))
          if (item.row.txType == _txType) item,
      ];
    } else {
      inWindow = c.buildTransactionViews(
        filterTxType: _txType,
        startDate: start,
        endDate: endInclusive,
      );
    }

    final bookCurrency = c.currentBook?.currency ?? 'CNY';
    final currencySet = <String>{bookCurrency};
    for (final item in inWindow) {
      currencySet.add(item.accountCurrency);
    }
    final currencies = currencySet.toList()..sort();
    final activeCurrency =
        (_selectedCurrency != null && currencies.contains(_selectedCurrency))
        ? _selectedCurrency!
        : (currencies.contains(bookCurrency)
              ? bookCurrency
              : currencies.first);

    final items = inWindow
        .where((item) => item.accountCurrency == activeCurrency)
        .toList(growable: false);

    final totalAmount = items.fold<int>(0, (sum, e) => sum + e.row.amount);
    final dailyAverage = totalAmount ~/ windowDays;
    final buckets = _buildTrendBuckets(items, start, endInclusive);

    var maxVal = -1;
    var bestIdx = 0;
    for (var i = 0; i < buckets.length; i++) {
      if (buckets[i].amount > maxVal) {
        maxVal = buckets[i].amount;
        bestIdx = i;
      }
    }
    final defaultBucketIdx = buckets.isEmpty ? null : bestIdx;
    final groups = _buildCategoryGroups(items);

    return _computedCache = _StatsComputedData(
      dataVersion: c.dataVersion,
      bookId: c.activeBookId,
      txType: _txType,
      period: _period,
      year: _year,
      month: _month,
      customRange: _customRange,
      selectedCurrency: _selectedCurrency,
      start: start,
      endInclusive: endInclusive,
      windowDays: windowDays,
      currencies: List<String>.unmodifiable(currencies),
      activeCurrency: activeCurrency,
      totalAmount: totalAmount,
      dailyAverage: dailyAverage,
      buckets: List<_TrendBucket>.unmodifiable(buckets),
      defaultBucketIdx: defaultBucketIdx,
      groups: List<_CategoryGroupStat>.unmodifiable(groups),
      isEmpty: items.isEmpty,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        final isExpense = _txType == TxType.expense;
        final stats = _resolveStatsData(c);

        if (!_initializedExpansion && stats.groups.isNotEmpty) {
          _expandedGroupsNotifier.value = {stats.groups.first.key};
          _initializedExpansion = true;
        } else if (!_initializedExpansion) {
          _expandedGroupsNotifier.value = const <String>{};
          _initializedExpansion = true;
        }

        final periodText = switch (_period) {
          _StatsPeriod.month => '$_year年$_month月',
          _StatsPeriod.year => '$_year年',
          _StatsPeriod.custom =>
            '${stats.start.month}/${stats.start.day}-${stats.endInclusive.month}/${stats.endInclusive.day}',
        };
        final switchKey =
            '${_txType}_${_period.name}_${periodText}_${stats.activeCurrency}';

        return Scaffold(
          backgroundColor: t.canvas,
          body: SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                TreazureTheme.spaceMd,
                TreazureTheme.spaceSm,
                TreazureTheme.spaceMd,
                112,
              ),
              children: [
                // 1. 顶部栏：统计标题 + 账本胶囊 + 炭黑/奶白 支出/收入滑动分段器
                Row(
                  children: [
                    Text(
                      '统计',
                      style: t.headlineLg.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(
                            TreazureTheme.radiusPill,
                          ),
                          onTap: () => _openBookSwitcher(c),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: t.surface,
                              borderRadius: BorderRadius.circular(
                                TreazureTheme.radiusPill,
                              ),
                              border: Border.all(
                                color: t.ink,
                                width: TreazureTheme.strokeRegular,
                              ),
                              boxShadow: t.hardSm,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    c.currentBook?.name ?? '日常账本',
                                    style: t.labelMd,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.arrow_drop_down_rounded,
                                  size: 16,
                                  color: t.ink,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _StatsTypeSegmentedToggle(
                      txType: _txType,
                      onChanged: (next) {
                        if (next == _txType) return;
                        _resetSelectionState();
                        setState(() {
                          _periodDirection = next == TxType.income ? 1 : -1;
                          _txType = next;
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // 2. 周期胶囊（月 / 年 / 自定义）+ 日期步进器
                Row(
                  children: [
                    _PeriodPill(
                      label: '月',
                      selected: _period == _StatsPeriod.month,
                      onTap: () {
                        if (_period == _StatsPeriod.month) return;
                        _resetSelectionState();
                        setState(() {
                          _periodDirection = -1;
                          _period = _StatsPeriod.month;
                        });
                      },
                    ),
                    const SizedBox(width: 6),
                    _PeriodPill(
                      label: '年',
                      selected: _period == _StatsPeriod.year,
                      onTap: () {
                        if (_period == _StatsPeriod.year) return;
                        _resetSelectionState();
                        setState(() {
                          _periodDirection = _period == _StatsPeriod.month
                              ? 1
                              : -1;
                          _period = _StatsPeriod.year;
                        });
                      },
                    ),
                    const SizedBox(width: 6),
                    _PeriodPill(
                      label: '自定义',
                      selected: _period == _StatsPeriod.custom,
                      onTap: _pickCustomRange,
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: t.surface,
                        borderRadius: BorderRadius.circular(
                          TreazureTheme.radiusPill,
                        ),
                        border: Border.all(
                          color: t.ink,
                          width: TreazureTheme.strokeRegular,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_period != _StatsPeriod.custom)
                            InkWell(
                              onTap: () => _stepPeriod(-1),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                child: Icon(
                                  Icons.chevron_left_rounded,
                                  size: 18,
                                  color: t.ink,
                                ),
                              ),
                            ),
                          TreazureDirectionalSwitcher(
                            direction: _periodDirection,
                            duration: const Duration(milliseconds: 160),
                            child: Text(
                              periodText,
                              key: ValueKey('stats_period_$periodText'),
                              style: t.labelMd.copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          if (_period != _StatsPeriod.custom)
                            InkWell(
                              onTap: () => _stepPeriod(1),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                child: Icon(
                                  Icons.chevron_right_rounded,
                                  size: 18,
                                  color: t.ink,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),

                // 多币种单选胶囊（绝不跨币种相加）
                if (stats.currencies.length > 1) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final cur in stats.currencies)
                        ChoiceChip(
                          label: Text(cur),
                          selected: cur == stats.activeCurrency,
                          onSelected: (_) {
                            _resetSelectionState();
                            setState(() {
                              _selectedCurrency = cur;
                            });
                          },
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),

                // 3. 嘿咻汇总行（共支出/收入 · 日均纯整数）
                Row(
                  children: [
                    const LuoIllustration(
                      asset: LuoAsset.heixiuFront,
                      width: 24,
                      height: 20,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: TreazureDirectionalSwitcher(
                        direction: _periodDirection,
                        alignment: Alignment.centerLeft,
                        duration: const Duration(milliseconds: 170),
                        child: Text(
                          '共${isExpense ? '支出' : '收入'} '
                          '${formatMoney(stats.totalAmount, currency: stats.activeCurrency)} · '
                          '日均 ${formatMoney(stats.dailyAverage, currency: stats.activeCurrency)}',
                          key: ValueKey('stats_sum_$switchKey'),
                          style: t.bodyMd.copyWith(
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                if (stats.isEmpty)
                  TactileCard(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Row(
                        children: [
                          const LuoIllustration(
                            asset: LuoAsset.heixiuFront,
                            width: 64,
                            height: 54,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              '当前周期暂无${stats.activeCurrency} ${isExpense ? '支出' : '收入'}记录',
                              style: t.bodyMd,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else ...[
                  // 4. 交互式柱状趋势卡 + 嘿咻悬浮气泡（独立局部刷新，点击柱条零重建下方图表）
                  RepaintBoundary(
                    child: ValueListenableBuilder<int?>(
                      valueListenable: _selectedBucketNotifier,
                      builder: (context, selectedBucketIndex, _) {
                        var activeBucketIdx = selectedBucketIndex;
                        if (activeBucketIdx == null ||
                            activeBucketIdx >= stats.buckets.length) {
                          activeBucketIdx = stats.defaultBucketIdx;
                        }
                        return _TrendChartCard(
                          title: _period == _StatsPeriod.year
                              ? '每月收支趋势'
                              : '每日收支趋势',
                          currency: stats.activeCurrency,
                          buckets: stats.buckets,
                          selectedIndex: activeBucketIdx ?? 0,
                          isExpense: isExpense,
                          onSelectBucket: (idx) =>
                              _selectedBucketNotifier.value = idx,
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: TreazureTheme.spaceMd),

                  // 5. 分类构成：2px 可可描边环形图 + 二级分类折叠榜
                  TactileCard(
                    padding: const EdgeInsets.all(TreazureTheme.spaceMd),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text('分类构成', style: t.headlineSm),
                            const Spacer(),
                            Text(
                              '点击子类查看明细',
                              style: t.bodySm.copyWith(color: t.inkSoft),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Center(
                          child: RepaintBoundary(
                            child: SizedBox(
                              width: 176,
                              height: 176,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  CustomPaint(
                                    size: const Size(176, 176),
                                    painter: _TactileDonutPainter(
                                      slices: [
                                        for (final g in stats.groups)
                                          _DonutSlice(
                                            amount: g.amount,
                                            color: g.color,
                                          ),
                                      ],
                                      total: stats.totalAmount,
                                      strokeColor: t.ink,
                                      centerColor: t.surface,
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 24,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          isExpense ? '总支出' : '总收入',
                                          style: t.labelSm.copyWith(
                                            color: t.inkSoft,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        MoneyText(
                                          minorUnits: stats.totalAmount,
                                          currency: stats.activeCurrency,
                                          size: MoneySize.sm,
                                          textAlign: TextAlign.center,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        ValueListenableBuilder<Set<String>>(
                          valueListenable: _expandedGroupsNotifier,
                          builder: (context, expandedSet, _) {
                            return Column(
                              children: [
                                for (
                                  var i = 0;
                                  i < stats.groups.length;
                                  i++
                                ) ...[
                                  if (i > 0)
                                    Divider(
                                      height: 20,
                                      thickness: 1,
                                      color: t.divider,
                                    ),
                                  RepaintBoundary(
                                    child: _CategoryRankRow(
                                      group: stats.groups[i],
                                      totalAmount: stats.totalAmount,
                                      currency: stats.activeCurrency,
                                      expanded: expandedSet.contains(
                                        stats.groups[i].key,
                                      ),
                                      onToggleExpand: () {
                                        final next = Set<String>.from(
                                          _expandedGroupsNotifier.value,
                                        );
                                        if (!next.remove(stats.groups[i].key)) {
                                          next.add(stats.groups[i].key);
                                        }
                                        _expandedGroupsNotifier.value = next;
                                      },
                                      onTapCategory: (categoryId) {
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) => SearchFilterPage(
                                              controller: c,
                                              initialCategoryId: categoryId,
                                              initialTxType: _txType,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ],
                            );
                          },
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
    );
  }

  List<_TrendBucket> _buildTrendBuckets(
    List<TransactionViewItem> items,
    DateTime start,
    DateTime endInclusive,
  ) {
    if (_period == _StatsPeriod.year) {
      final monthlyTotals = List<int>.filled(12, 0);
      for (final item in items) {
        final dt = DateTime.fromMillisecondsSinceEpoch(
          item.row.occurredAtMs,
          isUtc: true,
        ).toLocal();
        final mIdx = dt.month - 1;
        if (mIdx >= 0 && mIdx < 12) {
          monthlyTotals[mIdx] += item.row.amount;
        }
      }
      return [
        for (var m = 1; m <= 12; m++)
          _TrendBucket(
            shortLabel: '$m月',
            fullLabel: '$_year年$m月',
            amount: monthlyTotals[m - 1],
          ),
      ];
    }

    // 月视图 / 自定义日期范围：按日汇总（最多 31 个日桶，超 31 日时仅按周/分段聚合）
    final totalDays = endInclusive.difference(start).inDays + 1;
    if (totalDays <= 31) {
      final daily = List<int>.filled(totalDays, 0);
      for (final item in items) {
        final dt = DateTime.fromMillisecondsSinceEpoch(
          item.row.occurredAtMs,
          isUtc: true,
        ).toLocal();
        final dayStart = DateTime(dt.year, dt.month, dt.day);
        final idx = dayStart.difference(start).inDays;
        if (idx >= 0 && idx < totalDays) {
          daily[idx] += item.row.amount;
        }
      }
      return [
        for (var i = 0; i < totalDays; i++)
          () {
            final d = start.add(Duration(days: i));
            return _TrendBucket(
              shortLabel: '${d.day}日',
              fullLabel: '${d.month}月${d.day}日',
              amount: daily[i],
            );
          }(),
      ];
    }

    // 跨度 > 31 天时切成 12 个等宽时段桶
    const slotCount = 12;
    final slotDays = (totalDays + slotCount - 1) ~/ slotCount;
    final buckets = List<int>.filled(slotCount, 0);
    for (final item in items) {
      final dt = DateTime.fromMillisecondsSinceEpoch(
        item.row.occurredAtMs,
        isUtc: true,
      ).toLocal();
      final idx =
          DateTime(dt.year, dt.month, dt.day).difference(start).inDays ~/
          slotDays;
      if (idx >= 0 && idx < slotCount) {
        buckets[idx] += item.row.amount;
      }
    }
    return [
      for (var i = 0; i < slotCount; i++)
        () {
          final slotStart = start.add(Duration(days: i * slotDays));
          return _TrendBucket(
            shortLabel: '${slotStart.month}/${slotStart.day}',
            fullLabel: '${slotStart.month}月${slotStart.day}日起',
            amount: buckets[i],
          );
        }(),
    ];
  }

  List<_CategoryGroupStat> _buildCategoryGroups(
    List<TransactionViewItem> items,
  ) {
    final map = <String, _MutableCategoryGroup>{};
    for (final item in items) {
      final parentLabel =
          item.parentCategoryName ?? item.categoryName ?? '未分类';
      final leafLabel = item.leafCategoryName ?? item.categoryName ?? '未分类';
      final groupKey = parentLabel;
      final group = map.putIfAbsent(
        groupKey,
        () => _MutableCategoryGroup(
          key: groupKey,
          name: parentLabel,
          color: categoryCandyColor(item.categoryColorHex, item.categoryIcon),
        ),
      );
      group.amount += item.row.amount;
      group.count += 1;

      final leafKey = item.row.categoryId ?? 'uncategorized:$leafLabel';
      final existingLeaf = group.leaves[leafKey];
      if (existingLeaf == null) {
        group.leaves[leafKey] = _MutableLeafStat(
          categoryId: item.row.categoryId,
          name: leafLabel,
          amount: item.row.amount,
          count: 1,
        );
      } else {
        existingLeaf.amount += item.row.amount;
        existingLeaf.count += 1;
      }
    }

    final result = [
      for (final g in map.values)
        _CategoryGroupStat(
          key: g.key,
          name: g.name,
          color: g.color,
          amount: g.amount,
          count: g.count,
          leaves: (g.leaves.values.toList()
                ..sort((a, b) => b.amount.compareTo(a.amount)))
              .map(
                (l) => _LeafStat(
                  categoryId: l.categoryId,
                  name: l.name,
                  amount: l.amount,
                  count: l.count,
                ),
              )
              .toList(growable: false),
        ),
    ]..sort((a, b) => b.amount.compareTo(a.amount));
    return result;
  }
}

class _TrendBucket {
  const _TrendBucket({
    required this.shortLabel,
    required this.fullLabel,
    required this.amount,
  });

  final String shortLabel;
  final String fullLabel;
  final int amount;
}

class _MutableCategoryGroup {
  _MutableCategoryGroup({
    required this.key,
    required this.name,
    required this.color,
  });

  final String key;
  final String name;
  final Color color;
  int amount = 0;
  int count = 0;
  final Map<String, _MutableLeafStat> leaves = {};
}

class _MutableLeafStat {
  _MutableLeafStat({
    required this.categoryId,
    required this.name,
    required this.amount,
    required this.count,
  });

  final String? categoryId;
  final String name;
  int amount;
  int count;
}

class _CategoryGroupStat {
  const _CategoryGroupStat({
    required this.key,
    required this.name,
    required this.color,
    required this.amount,
    required this.count,
    required this.leaves,
  });

  final String key;
  final String name;
  final Color color;
  final int amount;
  final int count;
  final List<_LeafStat> leaves;
}

class _LeafStat {
  const _LeafStat({
    required this.categoryId,
    required this.name,
    required this.amount,
    required this.count,
  });

  final String? categoryId;
  final String name;
  final int amount;
  final int count;
}

class _StatsTypeSegmentedToggle extends StatelessWidget {
  const _StatsTypeSegmentedToggle({
    required this.txType,
    required this.onChanged,
  });

  final int txType;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return SizedBox(
      width: 112,
      child: TreazureSlidingSegment<int>(
        value: txType,
        onChanged: onChanged,
        backgroundColor: t.surface,
        borderColor: t.ink,
        shadows: t.hardSm,
        padding: const EdgeInsets.all(2),
        itemPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        textStyle: t.labelMd,
        options: [
          TreazureSlidingSegmentOption<int>(
            value: TxType.expense,
            label: '支出',
            activeColor: t.heroBlack,
            activeTextColor: t.butter,
            inactiveTextColor: t.ink,
          ),
          TreazureSlidingSegmentOption<int>(
            value: TxType.income,
            label: '收入',
            activeColor: t.heroBlack,
            activeTextColor: t.butter,
            inactiveTextColor: t.ink,
          ),
        ],
      ),
    );
  }
}

class _PeriodPill extends StatelessWidget {
  const _PeriodPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? t.mint : t.surface,
          borderRadius: BorderRadius.circular(TreazureTheme.radiusPill),
          border: Border.all(
            color: t.ink,
            width: TreazureTheme.strokeRegular,
          ),
          boxShadow: t.hardSm,
        ),
        child: Text(
          label,
          style: t.labelMd.copyWith(
            color: selected ? const Color(0xFF3A2416) : t.ink,
          ),
        ),
      ),
    );
  }
}

class _TrendChartCard extends StatelessWidget {
  const _TrendChartCard({
    required this.title,
    required this.currency,
    required this.buckets,
    required this.selectedIndex,
    required this.isExpense,
    required this.onSelectBucket,
  });

  final String title;
  final String currency;
  final List<_TrendBucket> buckets;
  final int selectedIndex;
  final bool isExpense;
  final ValueChanged<int> onSelectBucket;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    var maxAmount = 0;
    for (final b in buckets) {
      if (b.amount > maxAmount) maxAmount = b.amount;
    }
    final activeBucket = buckets[selectedIndex];
    final xAlign = buckets.length <= 1
        ? 0.0
        : ((selectedIndex / (buckets.length - 1)) * 2 - 1).clamp(-0.85, 0.85);

    return TactileCard(
      padding: const EdgeInsets.all(TreazureTheme.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(title, style: t.headlineSm),
              const Spacer(),
              const LuoIllustration(
                asset: LuoAsset.luoXiaoheiSit,
                width: 34,
                height: 34,
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: t.surfaceSunken,
                  borderRadius: BorderRadius.circular(TreazureTheme.radiusPill),
                  border: Border.all(color: t.ink, width: 1.5),
                ),
                child: Text('币种: $currency', style: t.labelSm),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // 探头嘿咻 + 炭黑气泡悬浮提示（平滑随柱条滑行）
          AnimatedAlign(
            alignment: Alignment(xAlign, 0),
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const LuoIllustration(
                  asset: LuoAsset.heixiuPeek,
                  width: 28,
                  height: 22,
                ),
                Transform.translate(
                  offset: const Offset(0, -4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: t.heroBlack,
                      borderRadius: BorderRadius.circular(
                        TreazureTheme.radiusPill,
                      ),
                      border: Border.all(
                        color: t.ink,
                        width: TreazureTheme.strokeRegular,
                      ),
                      boxShadow: t.hardSm,
                    ),
                    child: Text(
                      '${activeBucket.fullLabel} · ${formatMoney(activeBucket.amount, currency: currency)}',
                      style: t.labelSm.copyWith(
                        color: t.butter,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),

          // 柱状图轨道（固定 118px 高，安全零溢出）
          Container(
            height: 118,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: t.ink,
                  width: TreazureTheme.strokeRegular,
                ),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < buckets.length; i++)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onSelectBucket(i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1.5),
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: AnimatedContainer(
                            duration: TreazureMotion.pressDuration,
                            height: maxAmount == 0 || buckets[i].amount == 0
                                ? 4
                                : math.max(
                                    10.0,
                                    (buckets[i].amount * 106) ~/ maxAmount * 1.0,
                                  ),
                            decoration: BoxDecoration(
                              color: i == selectedIndex
                                  ? (isExpense ? t.butterDeep : t.mintDeep)
                                  : (buckets[i].amount == 0
                                        ? t.surfaceSunken
                                        : (isExpense
                                              ? t.butter
                                              : t.mint)),
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                              border: Border.all(
                                color: t.ink,
                                width: i == selectedIndex ? 1.8 : 1.0,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(buckets.first.shortLabel, style: t.labelSm),
              Text(
                buckets[buckets.length ~/ 2].shortLabel,
                style: t.labelSm,
              ),
              Text(buckets.last.shortLabel, style: t.labelSm),
            ],
          ),
        ],
      ),
    );
  }
}

class _DonutSlice {
  const _DonutSlice({required this.amount, required this.color});

  final int amount;
  final Color color;
}

class _TactileDonutPainter extends CustomPainter {
  const _TactileDonutPainter({
    required this.slices,
    required this.total,
    required this.strokeColor,
    required this.centerColor,
  });

  final List<_DonutSlice> slices;
  final int total;
  final Color strokeColor;
  final Color centerColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = math.min(size.width, size.height) / 2 - 4;
    final innerRadius = outerRadius * 0.56;

    if (total <= 0 || slices.isEmpty) {
      final fillPaint = Paint()..color = centerColor;
      final borderPaint = Paint()
        ..color = strokeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      canvas.drawCircle(center, outerRadius, fillPaint);
      canvas.drawCircle(center, outerRadius, borderPaint);
      return;
    }

    var startAngle = -math.pi / 2;
    final rect = Rect.fromCircle(center: center, radius: outerRadius);
    final outlinePaint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeJoin = StrokeJoin.round;

    for (final slice in slices) {
      if (slice.amount <= 0) continue;
      final sweep = (slice.amount / total) * math.pi * 2;
      final paint = Paint()
        ..color = slice.color
        ..style = PaintingStyle.fill;
      canvas.drawArc(rect, startAngle, sweep, true, paint);
      if (slices.where((s) => s.amount > 0).length > 1) {
        final edgeEnd = Offset(
          center.dx + outerRadius * math.cos(startAngle),
          center.dy + outerRadius * math.sin(startAngle),
        );
        canvas.drawLine(center, edgeEnd, outlinePaint);
      }
      startAngle += sweep;
    }

    canvas.drawCircle(center, outerRadius, outlinePaint);
    canvas.drawCircle(center, innerRadius, Paint()..color = centerColor);
    canvas.drawCircle(center, innerRadius, outlinePaint);
  }

  @override
  bool shouldRepaint(covariant _TactileDonutPainter oldDelegate) {
    if (oldDelegate.total != total ||
        oldDelegate.slices.length != slices.length ||
        oldDelegate.strokeColor != strokeColor ||
        oldDelegate.centerColor != centerColor) {
      return true;
    }
    for (var i = 0; i < slices.length; i++) {
      if (oldDelegate.slices[i].amount != slices[i].amount ||
          oldDelegate.slices[i].color != slices[i].color) {
        return true;
      }
    }
    return false;
  }
}

class _CategoryRankRow extends StatelessWidget {
  const _CategoryRankRow({
    required this.group,
    required this.totalAmount,
    required this.currency,
    required this.expanded,
    required this.onToggleExpand,
    required this.onTapCategory,
  });

  final _CategoryGroupStat group;
  final int totalAmount;
  final String currency;
  final bool expanded;
  final VoidCallback onToggleExpand;
  final ValueChanged<String?> onTapCategory;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final pct = integerPercent(group.amount, totalAmount);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
          onTap: onToggleExpand,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: group.color,
                        shape: BoxShape.circle,
                        border: Border.all(color: t.ink, width: 1.8),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        group.name,
                        style: t.labelLg,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$pct% · ${group.count}笔',
                      style: t.bodySm.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const Spacer(),
                    MoneyText(
                      minorUnits: group.amount,
                      currency: currency,
                      size: MoneySize.sm,
                    ),
                    const SizedBox(width: 4),
                    AnimatedRotation(
                      turns: expanded ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        Icons.expand_more_rounded,
                        size: 18,
                        color: t.inkSoft,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  height: 10,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: t.surfaceSunken,
                    borderRadius: BorderRadius.circular(
                      TreazureTheme.radiusPill,
                    ),
                    border: Border.all(color: t.ink, width: 1.6),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(
                      TreazureTheme.radiusPill,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: AnimatedFractionallySizedBox(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        widthFactor: (pct.clamp(0, 100)) / 100.0,
                        child: Container(color: group.color),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        TreazureAnimatedCollapse(
          expanded: expanded && group.leaves.isNotEmpty,
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final leaf in group.leaves)
                  InkWell(
                    borderRadius: BorderRadius.circular(
                      TreazureTheme.radiusPill,
                    ),
                    onTap: () => onTapCategory(leaf.categoryId),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: t.butter,
                        borderRadius: BorderRadius.circular(
                          TreazureTheme.radiusPill,
                        ),
                        border: Border.all(color: t.ink, width: 1.5),
                      ),
                      child: Text(
                        '${leaf.name} ${formatMoney(leaf.amount, currency: currency)}',
                        style: t.labelSm.copyWith(
                          color: const Color(0xFF3A2416),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
