/// 核心-4 统计与分析页（对照正式稿 `node 3:151`：单行顶栏 + 紧凑结余卡 + 分类构成左环右明细 + 每日收支趋势 + 分类排行）。
///
/// 硬规则：
/// - 严禁跨币种直接相加，仅针对所选单一币种统计（如存在多币种则提供单选胶囊切换）；
/// - 金额与百分比全程采用纯整数计算，无收入时支出占收入比例严禁除零；
/// - 退款不计入收入，支出按净支出（原支出减已退款）统计；
/// - 多账本聚合严格复用当前用户账本目录鉴权，绝不越权读取未授权账本或伪造成功；
/// - 统计 Tab 内点击返回切回「明细」页签而非退出 App；
/// - 底部列表预留 112px 内边距以避让悬浮胶囊底栏。
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../domain/ledger/category_appearance.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/money.dart';
import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';
import '../widgets/filter_drawer_sheet.dart';
import '../widgets/luo_xiaohei_assets.dart';
import '../widgets/money_widgets.dart';
import '../widgets/tactile_components.dart';
import '../widgets/treazure_plugins.dart';
import 'search_filter_page.dart';

enum _StatsPeriod { month, year, custom }

class StatsPage extends StatefulWidget {
  const StatsPage({
    super.key,
    required this.controller,
    this.onBack,
    this.memory,
  });

  final StatsViewMemory? memory;

  final TreazureController controller;

  /// 从底部 Tab 进入统计页时的返回回调（用于回到「明细」页签而非退出 App）。
  final VoidCallback? onBack;

  @override
  State<StatsPage> createState() => _StatsPageState();
}

/// Small navigation preferences only. Never retain account payloads or aggregate
/// result objects after the secondary route is closed.
class StatsViewMemory {
  TreazureController? _controller;
  int? _session;
  String? _book;
  ({
    _StatsPeriod period,
    int year,
    int month,
    DateTimeRange? range,
    String? currency,
    int breakdown,
    Set<String> books,
    Set<int> types,
    Set<String> accounts,
    Set<String> actors,
  })?
  _saved;
}

class _StatsComputedData {
  const _StatsComputedData({
    required this.dataVersion,
    required this.cacheKey,
    required this.start,
    required this.endInclusive,
    required this.windowDays,
    required this.currencies,
    required this.activeCurrency,
    required this.expenseTotal,
    required this.incomeTotal,
    required this.balanceTotal,
    required this.expenseRatioTenths,
    required this.breakdownType,
    required this.breakdownTotal,
    required this.buckets,
    required this.defaultBucketIdx,
    required this.groups,
    required this.isBreakdownEmpty,
  });

  final int dataVersion;
  final String cacheKey;
  final DateTime start;
  final DateTime endInclusive;
  final int windowDays;
  final List<String> currencies;
  final String activeCurrency;
  final int expenseTotal;
  final int incomeTotal;
  final int balanceTotal;

  /// 支出占收入十分位纯整数百分比（如 465 表示 46.5%，400 表示 40%）；
  /// 无收入（`incomeTotal <= 0`）时为 `null`（防除零）。
  final int? expenseRatioTenths;
  final int breakdownType;
  final int breakdownTotal;
  final List<_TrendBucket> buckets;
  final int? defaultBucketIdx;
  final List<_CategoryGroupStat> groups;
  final bool isBreakdownEmpty;
}

class _StatsPageState extends State<StatsPage> {
  static const double _kTopControlHeight = 38.0;
  static const Set<int> _kDefaultTxTypes = <int>{TxType.expense, TxType.income};

  _StatsPeriod _period = _StatsPeriod.month;
  late int _year;
  late int _month;
  DateTimeRange? _customRange;
  String? _selectedCurrency;
  int _periodDirection = 1;

  /// 分类构成 / 分类排行 / 趋势主柱的当前维度（位于分类构成卡内右上角切换）。
  int _breakdownTxType = TxType.expense;

  // 多选筛选条件（仅在用户点筛选抽屉「查看结果」后应用）
  Set<String> _selectedBookIds = <String>{};
  Set<int> _selectedTxTypes = <int>{TxType.expense, TxType.income};
  Set<String> _selectedAccountIds = <String>{};
  Set<String> _selectedActorNames = <String>{};
  String? _syncedActiveBookId;
  int? _syncedWorkspaceSessionId;

  // 多账本聚合快照缓存（仅当跨账本/多账本筛选时加载）
  MultiBookFilterSnapshot? _multiBookSnapshot;
  int _multiBookSnapshotVersion = -1;
  bool _loadingMultiBook = false;
  int _multiBookRequestSeq = 0;

  final ValueNotifier<int?> _selectedBucketNotifier = ValueNotifier<int?>(null);
  final ValueNotifier<Set<String>> _expandedGroupsNotifier =
      ValueNotifier<Set<String>>(const <String>{});
  final _rankingAnchor = GlobalKey();
  _StatsComputedData? _computedCache;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _year = now.year;
    _month = now.month;
    _syncDefaultBookIfNeeded();
    final memory = widget.memory;
    if (memory?._controller == widget.controller &&
        memory?._session == widget.controller.workspaceSessionId &&
        memory?._book == widget.controller.activeBookId) {
      final saved = memory?._saved;
      if (saved != null) {
        _period = saved.period;
        _year = saved.year;
        _month = saved.month;
        _customRange = saved.range;
        _selectedCurrency = saved.currency;
        _breakdownTxType = saved.breakdown;
        _selectedBookIds = Set.of(saved.books);
        _selectedTxTypes = Set.of(saved.types);
        _selectedAccountIds = Set.of(saved.accounts);
        _selectedActorNames = Set.of(saved.actors);
      }
    }
  }

  @override
  void dispose() {
    final memory = widget.memory;
    if (memory != null) {
      memory
        .._controller = widget.controller
        .._session = _syncedWorkspaceSessionId
        .._book = _syncedActiveBookId
        .._saved = (
          period: _period,
          year: _year,
          month: _month,
          range: _customRange,
          currency: _selectedCurrency,
          breakdown: _breakdownTxType,
          books: Set.of(_selectedBookIds),
          types: Set.of(_selectedTxTypes),
          accounts: Set.of(_selectedAccountIds),
          actors: Set.of(_selectedActorNames),
        );
    }
    _selectedBucketNotifier.dispose();
    _expandedGroupsNotifier.dispose();
    super.dispose();
  }

  void _handleBack() {
    if (widget.onBack != null) {
      widget.onBack!();
      return;
    }
    final nav = Navigator.maybeOf(context);
    if (nav != null && nav.canPop()) {
      nav.pop();
    }
  }

  void _syncDefaultBookIfNeeded() {
    final c = widget.controller;
    final activeId = c.activeBookId;
    if (_syncedWorkspaceSessionId != c.workspaceSessionId) {
      _syncedWorkspaceSessionId = c.workspaceSessionId;
      _syncedActiveBookId = activeId;
      _selectedBookIds = activeId == null ? <String>{} : <String>{activeId};
      _selectedTxTypes = Set<int>.from(_kDefaultTxTypes);
      _breakdownTxType = TxType.expense;
      _selectedAccountIds = <String>{};
      _selectedActorNames = <String>{};
      _selectedCurrency = null;
      _multiBookSnapshot = null;
      _multiBookSnapshotVersion = -1;
      _loadingMultiBook = false;
      _multiBookRequestSeq++;
      _computedCache = null;
      _resetSelectionState();
      return;
    }
    if (activeId == null) return;
    if (_syncedActiveBookId == null) {
      _syncedActiveBookId = activeId;
      if (_selectedBookIds.isEmpty) {
        _selectedBookIds = <String>{activeId};
      }
      return;
    }
    if (_syncedActiveBookId != activeId) {
      final wasOnlyPrevious =
          _selectedBookIds.length == 1 &&
          _selectedBookIds.contains(_syncedActiveBookId);
      _syncedActiveBookId = activeId;
      if (wasOnlyPrevious || _selectedBookIds.isEmpty) {
        _selectedBookIds = <String>{activeId};
        _multiBookSnapshot = null;
        _multiBookSnapshotVersion = -1;
        _selectedAccountIds = <String>{};
        _selectedActorNames = <String>{};
      }
    }
  }

  bool _usesMultiBookSnapshot(TreazureController c) {
    final activeId = c.activeBookId;
    if (_selectedBookIds.isEmpty) return false;
    if (_selectedBookIds.length == 1 &&
        activeId != null &&
        _selectedBookIds.contains(activeId)) {
      return false;
    }
    return true;
  }

  Future<void> _refreshMultiBookSnapshot() async {
    final c = widget.controller;
    if (!_usesMultiBookSnapshot(c)) {
      _multiBookRequestSeq++;
      if ((_multiBookSnapshot != null || _loadingMultiBook) && mounted) {
        setState(() {
          _multiBookSnapshot = null;
          _multiBookSnapshotVersion = -1;
          _loadingMultiBook = false;
        });
      }
      return;
    }
    final sessionId = c.workspaceSessionId;
    final reqSeq = ++_multiBookRequestSeq;
    final requestedBooks = Set<String>.from(_selectedBookIds);
    if (mounted) {
      setState(() => _loadingMultiBook = true);
    }
    final version = c.dataVersion;
    final snapshot = await c.loadMultiBookFilterData(requestedBooks);
    if (!mounted) return;
    if (c.workspaceSessionId != sessionId ||
        snapshot.abortedBySessionChange ||
        reqSeq != _multiBookRequestSeq) {
      if (_loadingMultiBook && reqSeq == _multiBookRequestSeq) {
        setState(() => _loadingMultiBook = false);
      }
      return;
    }
    setState(() {
      _multiBookSnapshot = snapshot;
      _multiBookSnapshotVersion = version;
      _loadingMultiBook = false;
      _computedCache = null;
    });
  }

  void _resetSelectionState() {
    _selectedBucketNotifier.value = null;
    _expandedGroupsNotifier.value = const <String>{};
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final initial =
        _customRange ??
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

  Future<void> _openDateFilterSheet() async {
    var sheetMode = _period;
    var pickingYear = _year;

    final openCalendarAfter = await showTreazureModalSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final t = TreazureTheme.of(ctx);
          final now = DateTime.now();
          final maxHeight = MediaQuery.sizeOf(ctx).height * 0.8;
          return TreazureBottomSheetShell(
            containerKey: const Key('stats_date_mode_sheet'),
            maxHeight: maxHeight,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text('选择统计时间', style: t.headlineSm),
                      const Spacer(),
                      TextButton(
                        key: const Key('stats_date_back_this_month'),
                        onPressed: () {
                          _resetSelectionState();
                          setState(() {
                            _period = _StatsPeriod.month;
                            _year = now.year;
                            _month = now.month;
                          });
                          Navigator.of(ctx).pop(false);
                        },
                        child: const Text('回到本月'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _PeriodModeButton(
                          key: const Key('stats_date_mode_month'),
                          label: '按月',
                          selected: sheetMode == _StatsPeriod.month,
                          onTap: () => setSheetState(
                            () => sheetMode = _StatsPeriod.month,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _PeriodModeButton(
                          key: const Key('stats_date_mode_year'),
                          label: '按年',
                          selected: sheetMode == _StatsPeriod.year,
                          onTap: () => setSheetState(
                            () => sheetMode = _StatsPeriod.year,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _PeriodModeButton(
                          key: const Key('stats_date_mode_custom'),
                          label: '日期范围',
                          selected: sheetMode == _StatsPeriod.custom,
                          onTap: () => Navigator.of(ctx).pop(true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (sheetMode == _StatsPeriod.custom && _customRange != null)
                    TactileButton(
                      key: const Key('stats_date_current_range'),
                      label: formatFullYearDateRange(
                        _customRange!.start,
                        _customRange!.end,
                      ),
                      variant: TactileButtonVariant.secondary,
                      onPressed: () => Navigator.of(ctx).pop(true),
                    )
                  else
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          key: const Key('stats_date_prev_year'),
                          onPressed: () => setSheetState(() => pickingYear--),
                          icon: Icon(Icons.chevron_left_rounded, color: t.ink),
                        ),
                        Text(
                          '$pickingYear 年',
                          style: t.headlineSm.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        IconButton(
                          key: const Key('stats_date_next_year'),
                          onPressed: () => setSheetState(() => pickingYear++),
                          icon: Icon(Icons.chevron_right_rounded, color: t.ink),
                        ),
                      ],
                    ),
                  if (sheetMode == _StatsPeriod.month) ...[
                    const SizedBox(height: 6),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: 12,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 4,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            mainAxisExtent: 40,
                          ),
                      itemBuilder: (ctx, index) {
                        final m = index + 1;
                        final isSelected =
                            _period == _StatsPeriod.month &&
                            pickingYear == _year &&
                            m == _month;
                        return GestureDetector(
                          key: Key('stats_month_opt_$m'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            _resetSelectionState();
                            setState(() {
                              _period = _StatsPeriod.month;
                              _year = pickingYear;
                              _month = m;
                            });
                            Navigator.of(ctx).pop(false);
                          },
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isSelected ? t.mint : t.surfaceSunken,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: t.ink,
                                width: TreazureTheme.strokeHairline,
                              ),
                            ),
                            child: Text(
                              '$m月',
                              style: t.labelMd.copyWith(
                                color: isSelected ? t.onAccentInk : t.ink,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ] else if (sheetMode == _StatsPeriod.year) ...[
                    const SizedBox(height: 10),
                    TactileButton(
                      key: const Key('stats_date_confirm_year'),
                      label: '查看 $pickingYear 年统计',
                      expanded: true,
                      onPressed: () {
                        _resetSelectionState();
                        setState(() {
                          _period = _StatsPeriod.year;
                          _year = pickingYear;
                        });
                        Navigator.of(ctx).pop(false);
                      },
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );

    if (openCalendarAfter == true && mounted) {
      await _pickCustomRange();
    }
  }

  bool _openingFilters = false;

  Future<void> _openFilterDrawer(TreazureController c) async {
    if (_openingFilters || ModalRoute.isCurrentOf(context) == false) return;
    _openingFilters = true;
    try {
      await _editFilters(c);
    } finally {
      _openingFilters = false;
    }
  }

  Future<void> _editFilters(TreazureController c) async {
    final sessionId = c.workspaceSessionId;
    final activeId = c.activeBookId;
    final currentBooks = _selectedBookIds.isEmpty && activeId != null
        ? <String>{activeId}
        : Set<String>.from(_selectedBookIds);

    final initialSnapshot = await c.loadMultiBookFilterData(currentBooks);
    if (!mounted ||
        ModalRoute.isCurrentOf(context) == false ||
        c.workspaceSessionId != sessionId ||
        initialSnapshot.abortedBySessionChange) {
      return;
    }

    final result = await showTreazureFilterDrawer(
      context: context,
      controller: c,
      initialSelection: TreazureFilterSelection(
        bookIds: currentBooks,
        txTypes: Set<int>.from(_selectedTxTypes),
        accountIds: Set<String>.from(_selectedAccountIds),
        actorNames: Set<String>.from(_selectedActorNames),
      ),
      resetSelection: TreazureFilterSelection(
        bookIds: activeId == null ? const <String>{} : <String>{activeId},
        txTypes: _kDefaultTxTypes,
        accountIds: const <String>{},
        actorNames: const <String>{},
      ),
      showTimeFilter: false,
      includeTransferType: false,
      initialAccounts: initialSnapshot.accounts,
      initialActors: initialSnapshot.actors,
    );

    if (result == null || !mounted || c.workspaceSessionId != sessionId) return;

    final effectiveBooks = result.bookIds.isEmpty && activeId != null
        ? <String>{activeId}
        : Set<String>.from(result.bookIds);
    final effectiveTypes = result.txTypes.isEmpty
        ? Set<int>.from(_kDefaultTxTypes)
        : Set<int>.from(result.txTypes);

    _resetSelectionState();
    setState(() {
      _multiBookSnapshot = null;
      _multiBookSnapshotVersion = -1;
      _selectedBookIds = effectiveBooks;
      _selectedTxTypes = effectiveTypes;
      if (effectiveTypes.length == 1) {
        _breakdownTxType = effectiveTypes.first;
      }
      _selectedAccountIds = Set<String>.from(result.accountIds);
      _selectedActorNames = Set<String>.from(result.actorNames);
      _selectedCurrency = null;
      _computedCache = null;
    });

    await _refreshMultiBookSnapshot();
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
        final range =
            _customRange ??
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

  String _resolveBookSummaryLabel(TreazureController c) {
    final activeBookName =
        c.currentBook?.name ?? c.activeBookEntry?.displayName ?? '当前账本';
    if (_selectedBookIds.isEmpty) return activeBookName;
    if (_selectedBookIds.length == 1) {
      final onlyId = _selectedBookIds.first;
      for (final b in c.books) {
        if (b.bookId == onlyId) return b.displayName;
      }
      return activeBookName;
    }
    final firstSelectedName = c.books
        .where((b) => _selectedBookIds.contains(b.bookId))
        .map((b) => b.displayName)
        .firstOrNull;
    if (firstSelectedName != null) {
      return '$firstSelectedName 等 ${_selectedBookIds.length} 本账本';
    }
    return '已选 ${_selectedBookIds.length} 本账本';
  }

  _StatsComputedData _resolveStatsData(TreazureController c) {
    final sortedBooks = _selectedBookIds.toList()..sort();
    final sortedTypes = _selectedTxTypes.toList()..sort();
    final sortedAccounts = _selectedAccountIds.toList()..sort();
    final sortedActors = _selectedActorNames.toList()..sort();
    final effectiveBreakdownType = _selectedTxTypes.length == 1
        ? _selectedTxTypes.first
        : _breakdownTxType;
    final cacheKey =
        '${c.activeBookId}|${sortedBooks.join(",")}|${sortedTypes.join(",")}|'
        '$effectiveBreakdownType|${sortedAccounts.join(",")}|'
        '${sortedActors.join(",")}|${_period.name}|$_year|$_month|'
        '$_customRange|$_selectedCurrency|'
        '${_multiBookSnapshot?.transactions.length ?? -1}';

    final cached = _computedCache;
    if (cached != null &&
        cached.dataVersion == c.dataVersion &&
        cached.cacheKey == cacheKey) {
      return cached;
    }

    final (start, endInclusive, windowDays) = _resolveWindow();
    final useMultiBook = _usesMultiBookSnapshot(c);
    final List<TransactionViewItem> source;
    if (useMultiBook) {
      source = _multiBookSnapshot?.transactions ?? const [];
    } else if (_period == _StatsPeriod.month) {
      source = c.transactionViewsForMonth(_year, _month);
    } else {
      source = c.buildTransactionViews(startDate: start, endDate: endInclusive);
    }

    final effectiveTypes = _selectedTxTypes.isEmpty
        ? _kDefaultTxTypes
        : _selectedTxTypes;

    final inWindow = c.filterTransactionViews(
      source,
      filterTxTypes: effectiveTypes,
      filterAccountIds: _selectedAccountIds.isEmpty
          ? null
          : _selectedAccountIds,
      filterActorNames: _selectedActorNames.isEmpty
          ? null
          : _selectedActorNames,
      startDate: start,
      endDate: endInclusive,
      categoryParentsByBook: _multiBookSnapshot?.categoryParentsByBook,
    );

    final bookCurrency = c.currentBook?.currency ?? 'CNY';
    final currencySet = <String>{bookCurrency};
    for (final item in inWindow) {
      currencySet.add(item.accountCurrency);
    }
    final currencies = currencySet.toList()..sort();
    final activeCurrency =
        (_selectedCurrency != null && currencies.contains(_selectedCurrency))
        ? _selectedCurrency!
        : (currencies.contains(bookCurrency) ? bookCurrency : currencies.first);

    // 退款行 filterType=refundFilterType，默认 _kDefaultTxTypes 会将其丢弃，
    // 但结余卡需冲减跨月退款、趋势卡同口径（SHARE-30 QA 回归缺陷）。
    // 退款行按同账户/操作者/日期过滤单独取数（不加类型过滤），
    // currencyItems 统一排除退款行，避免与 refundItems 双计。
    final refundItems = c.filterTransactionViews(
      source,
      filterTxTypes: const {refundFilterType},
      filterAccountIds: _selectedAccountIds.isEmpty
          ? null
          : _selectedAccountIds,
      filterActorNames: _selectedActorNames.isEmpty
          ? null
          : _selectedActorNames,
      startDate: start,
      endDate: endInclusive,
      categoryParentsByBook: _multiBookSnapshot?.categoryParentsByBook,
    );

    final currencyItems = inWindow
        .where((item) => !item.isRefund && item.accountCurrency == activeCurrency)
        .toList(growable: false);

    // 退款严禁计入收入；支出采用净支出（扣除同月退款），
    // 跨月退款作为退款月现金流入冲减当月净支出（SHARE-30 M6）。
    var expenseTotal = 0;
    var incomeTotal = 0;
    for (final e in currencyItems) {
      if (e.row.txType == TxType.expense) {
        expenseTotal += e.netExpenseAmount;
      } else if (e.row.txType == TxType.income) {
        incomeTotal += e.row.amount;
      }
    }
    for (final e in refundItems) {
      if (e.accountCurrency != activeCurrency) continue;
      if (e.isCrossMonthRefund) expenseTotal -= e.row.amount;
    }
    final refundActiveItems = refundItems
        .where((item) => item.accountCurrency == activeCurrency)
        .toList(growable: false);
    final balanceTotal = incomeTotal - expenseTotal;
    final int? expenseRatioTenths = incomeTotal <= 0
        ? null
        : (expenseTotal <= 0
              ? 0
              : ((expenseTotal * 1000 + incomeTotal ~/ 2) ~/ incomeTotal));

    final breakdownItems = currencyItems
        .where((item) {
          if (effectiveBreakdownType == TxType.expense) {
            return item.row.txType == TxType.expense &&
                item.netExpenseAmount > 0;
          }
          return item.row.txType == TxType.income &&
              !item.isRefund &&
              item.row.amount > 0;
        })
        .toList(growable: false);

    final breakdownTotal = effectiveBreakdownType == TxType.expense
        ? expenseTotal
        : incomeTotal;

    final buckets = _buildTrendBuckets(
      [...currencyItems, ...refundActiveItems],
      start,
      endInclusive,
      effectiveBreakdownType,
    );

    var maxVal = -1;
    var bestIdx = 0;
    for (var i = 0; i < buckets.length; i++) {
      if (buckets[i].primaryAmount > maxVal) {
        maxVal = buckets[i].primaryAmount;
        bestIdx = i;
      }
    }
    final defaultBucketIdx = buckets.isEmpty ? null : bestIdx;
    final groups = _buildCategoryGroups(breakdownItems);

    return _computedCache = _StatsComputedData(
      dataVersion: c.dataVersion,
      cacheKey: cacheKey,
      start: start,
      endInclusive: endInclusive,
      windowDays: windowDays,
      currencies: List<String>.unmodifiable(currencies),
      activeCurrency: activeCurrency,
      expenseTotal: expenseTotal,
      incomeTotal: incomeTotal,
      balanceTotal: balanceTotal,
      expenseRatioTenths: expenseRatioTenths,
      breakdownType: effectiveBreakdownType,
      breakdownTotal: breakdownTotal,
      buckets: List<_TrendBucket>.unmodifiable(buckets),
      defaultBucketIdx: defaultBucketIdx,
      groups: List<_CategoryGroupStat>.unmodifiable(groups),
      isBreakdownEmpty: breakdownItems.isEmpty,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        _syncDefaultBookIfNeeded();
        if (_usesMultiBookSnapshot(c) &&
            !_loadingMultiBook &&
            _multiBookSnapshotVersion != c.dataVersion) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _refreshMultiBookSnapshot();
          });
        }

        final stats = _resolveStatsData(c);
        final masked = c.privacyMasked;
        final readOnly = c.isReadOnlyBook;
        final isBreakdownExpense = stats.breakdownType == TxType.expense;

        final periodSummaryText = switch (_period) {
          _StatsPeriod.month => '$_year年$_month月',
          _StatsPeriod.year => '$_year年',
          _StatsPeriod.custom => formatFullYearDateRange(
            stats.start,
            stats.endInclusive,
          ),
        };
        final filterSelection = TreazureFilterSelection(
          bookIds: _selectedBookIds,
          txTypes: _selectedTxTypes,
          accountIds: _selectedAccountIds,
          actorNames: _selectedActorNames,
        );
        final activeFilterCount = filterSelection.activeDimensionCount(
          defaultBookId: c.activeBookId,
          defaultTxTypes: _kDefaultTxTypes,
          includeTime: false,
        );
        final isSingleTypeFilter = _selectedTxTypes.length == 1;
        final bookSummaryLabel = _resolveBookSummaryLabel(c);
        final switchKey =
            '${stats.breakdownType}_${_period.name}_${periodSummaryText}_${stats.activeCurrency}';
        final hasAnyTrendActivity = stats.buckets.any(
          (b) => b.expenseAmount > 0 || b.incomeAmount > 0,
        );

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
                // 1. 单行顶栏：左返回 + 中日期胶囊（保留月/年/范围抽屉）+ 右等高纯漏斗按钮（无第二排重复控制）
                Row(
                  key: const Key('stats_top_bar'),
                  children: [
                    Semantics(
                      button: true,
                      label: '返回明细',
                      child: Tooltip(
                        message: '返回明细',
                        child: SizedBox(
                          width: _kTopControlHeight,
                          height: _kTopControlHeight,
                          child: TactileCard(
                            key: const Key('stats_back_button'),
                            radius: TreazureTheme.radiusPill,
                            borderWidth: TreazureTheme.strokeHairline,
                            showShadow: false,
                            padding: EdgeInsets.zero,
                            onTap: _handleBack,
                            child: Center(
                              child: Icon(
                                Icons.arrow_back_rounded,
                                size: 19,
                                color: t.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          width: _period == _StatsPeriod.custom
                              ? double.infinity
                              : 142,
                          height: _kTopControlHeight,
                          child: TactileCard(
                            key: const Key('stats_date_filter_button'),
                            radius: TreazureTheme.radiusPill,
                            borderWidth: TreazureTheme.strokeHairline,
                            showShadow: false,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            onTap: _openDateFilterSheet,
                            child: Row(
                              children: [
                                Icon(
                                  Icons.calendar_month_rounded,
                                  size: 17,
                                  color: t.ink,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: TreazureDirectionalSwitcher(
                                    direction: _periodDirection,
                                    alignment: Alignment.centerLeft,
                                    duration: const Duration(milliseconds: 160),
                                    child: Text(
                                      periodSummaryText,
                                      key: ValueKey(
                                        'stats_period_$periodSummaryText',
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: t.labelMd.copyWith(
                                        color: t.ink,
                                        fontWeight: FontWeight.w800,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.arrow_drop_down_rounded,
                                  size: 18,
                                  color: t.ink,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Semantics(
                      button: true,
                      label: '筛选账单',
                      child: Tooltip(
                        message: '筛选账单',
                        child: SizedBox(
                          width: _kTopControlHeight,
                          height: _kTopControlHeight,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Positioned.fill(
                                child: TactileCard(
                                  key: const Key('stats_filter_drawer_button'),
                                  radius: TreazureTheme.radiusPill,
                                  borderWidth: TreazureTheme.strokeHairline,
                                  showShadow: false,
                                  backgroundColor: activeFilterCount > 0
                                      ? t.mint
                                      : t.surface,
                                  padding: EdgeInsets.zero,
                                  onTap: () => _openFilterDrawer(c),
                                  child: Center(
                                    child: Icon(
                                      Icons.filter_alt_outlined,
                                      size: 19,
                                      color: activeFilterCount > 0
                                          ? t.onAccentInk
                                          : t.ink,
                                    ),
                                  ),
                                ),
                              ),
                              if (activeFilterCount > 0)
                                Positioned(
                                  top: -2,
                                  right: -2,
                                  child: IgnorePointer(
                                    child: Container(
                                      key: const Key('stats_filter_active_dot'),
                                      width: 10,
                                      height: 10,
                                      decoration: BoxDecoration(
                                        color: t.coral,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: t.ink,
                                          width: 1.4,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                // 生效中的筛选条件摘要条（多账本/单类型/账户/成员）
                if (activeFilterCount > 0) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (_selectedBookIds.length > 1 ||
                          (_selectedBookIds.length == 1 &&
                              !_selectedBookIds.contains(c.activeBookId)))
                        StatusPill(
                          label: '记账本 ${_selectedBookIds.length} 项',
                          accentColor: t.butter,
                        ),
                      if (isSingleTypeFilter)
                        StatusPill(
                          label: _selectedTxTypes.contains(TxType.expense)
                              ? '仅支出'
                              : '仅收入',
                          accentColor: t.mint,
                        ),
                      if (_selectedAccountIds.isNotEmpty)
                        StatusPill(
                          label: '账户 ${_selectedAccountIds.length} 项',
                          accentColor: t.lavenderSoft,
                        ),
                      if (_selectedActorNames.isNotEmpty)
                        StatusPill(
                          label: '成员 ${_selectedActorNames.length} 项',
                          accentColor: t.lavenderSoft,
                        ),
                    ],
                  ),
                ],

                if (_multiBookSnapshot != null &&
                    _multiBookSnapshot!.unavailableBookIds.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  TactileCard(
                    backgroundColor: t.coralSoft,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Text(
                      '有 ${_multiBookSnapshot!.unavailableBookIds.length} 本账本本地暂不可读，当前统计仅汇总可用账本。',
                      style: t.bodySm.copyWith(color: t.coralInk),
                    ),
                  ),
                ],

                // 多币种单选胶囊（严禁跨币种相加）
                if (stats.currencies.length > 1) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    key: const Key('stats_currency_selector'),
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final cur in stats.currencies)
                        ChoiceChip(
                          key: Key('stats_currency_$cur'),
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
                const SizedBox(height: 12),

                if (c.activeBookId == null) ...[
                  TactileCard(
                    key: const Key('stats_empty_book_card'),
                    padding: const EdgeInsets.all(TreazureTheme.spaceLg),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const LuoIllustration(
                          asset: LuoAsset.luoXiaoheiSit,
                          width: 72,
                          height: 72,
                        ),
                        const SizedBox(height: 12),
                        Text('还没有可用的记账本', style: t.headlineSm),
                        const SizedBox(height: 6),
                        Text(
                          '创建或加入记账本并记录收支后，这里会自动展示结余、分类占比与趋势统计。',
                          textAlign: TextAlign.center,
                          style: t.bodySm.copyWith(color: t.inkSoft),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  // 2. 紧凑结余卡（账本摘要、当前期间结余、本期收入、净支出、支出占收入比例 6 态）
                  _CompactBalanceSummaryCard(
                    key: const Key('stats_balance_card'),
                    bookSummary: bookSummaryLabel,
                    onSelectBooks: () => _openFilterDrawer(c),
                    currency: stats.activeCurrency,
                    balanceTotal: stats.balanceTotal,
                    incomeTotal: stats.incomeTotal,
                    expenseTotal: stats.expenseTotal,
                    expenseRatioTenths: stats.expenseRatioTenths,
                    masked: masked,
                    readOnly: readOnly,
                    direction: _periodDirection,
                    switchKey: switchKey,
                    balanceLabel: _period == _StatsPeriod.month
                        ? '本月结余'
                        : '本期结余',
                  ),
                  const SizedBox(height: 12),

                  // 3. 分类构成卡（左环图 + 右明细，支出/收入切换位于卡内右上角）
                  _CategoryBreakdownCard(
                    key: const Key('stats_category_breakdown_card'),
                    breakdownType: stats.breakdownType,
                    breakdownTotal: stats.breakdownTotal,
                    currency: stats.activeCurrency,
                    groups: stats.groups,
                    isEmpty: stats.isBreakdownEmpty,
                    masked: masked,
                    onSelectGroup: (group) {
                      _expandedGroupsNotifier.value = {
                        ..._expandedGroupsNotifier.value,
                        group.key,
                      };
                      final rankContext = _rankingAnchor.currentContext;
                      if (rankContext != null) {
                        Scrollable.ensureVisible(
                          rankContext,
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 180),
                        );
                      }
                    },
                    onToggleType: (nextType) {
                      if (stats.breakdownType == nextType) return;
                      _resetSelectionState();
                      setState(() {
                        _periodDirection = nextType == TxType.income ? 1 : -1;
                        _breakdownTxType = nextType;
                        if (_selectedTxTypes.length == 1 &&
                            !_selectedTxTypes.contains(nextType)) {
                          _selectedTxTypes = <int>{nextType};
                        }
                        _computedCache = null;
                      });
                    },
                  ),
                  const SizedBox(height: 12),

                  // 4. 每日/每月真实收支趋势卡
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
                          key: const Key('stats_trend_card'),
                          title: _period == _StatsPeriod.year
                              ? '每月收支趋势'
                              : '每日收支趋势',
                          currency: stats.activeCurrency,
                          buckets: stats.buckets,
                          selectedIndex: activeBucketIdx ?? 0,
                          hasAnyActivity: hasAnyTrendActivity,
                          masked: masked,
                          onSelectBucket: (idx) =>
                              _selectedBucketNotifier.value = idx,
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 5. 分类排行卡（支持展开二级子类并点击下钻到明细筛选页）
                  TactileCard(
                    key: const Key('stats_category_ranking_card'),
                    padding: const EdgeInsets.all(TreazureTheme.spaceMd),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('分类排行', key: _rankingAnchor, style: t.headlineSm),
                        const SizedBox(height: 12),
                        if (stats.groups.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              '暂无${stats.activeCurrency} ${isBreakdownExpense ? '支出' : '收入'}分类排行',
                              style: t.bodySm.copyWith(color: t.inkSoft),
                            ),
                          )
                        else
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
                                        key: Key(
                                          'stats_rank_row_${stats.groups[i].key}',
                                        ),
                                        group: stats.groups[i],
                                        totalAmount: stats.breakdownTotal,
                                        currency: stats.activeCurrency,
                                        masked: masked,
                                        expanded: expandedSet.contains(
                                          stats.groups[i].key,
                                        ),
                                        onToggleExpand: () {
                                          final next = Set<String>.from(
                                            _expandedGroupsNotifier.value,
                                          );
                                          if (!next.remove(
                                            stats.groups[i].key,
                                          )) {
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
                                                initialCurrency:
                                                    stats.activeCurrency,
                                                initialSelection:
                                                    TreazureFilterSelection(
                                                      bookIds: Set.of(
                                                        _selectedBookIds,
                                                      ),
                                                      txTypes: {
                                                        stats.breakdownType,
                                                      },
                                                      accountIds: Set.of(
                                                        _selectedAccountIds,
                                                      ),
                                                      actorNames: Set.of(
                                                        _selectedActorNames,
                                                      ),
                                                      timePreset:
                                                          FilterTimePreset
                                                              .custom,
                                                      customRange:
                                                          DateTimeRange(
                                                            start: stats.start,
                                                            end: stats
                                                                .endInclusive,
                                                          ),
                                                    ),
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

  int _effectiveStatsAmount(TransactionViewItem item) =>
      item.row.txType == TxType.expense
      ? item.netExpenseAmount
      : (item.isRefund ? 0 : item.row.amount);

  List<_TrendBucket> _buildTrendBuckets(
    List<TransactionViewItem> items,
    DateTime start,
    DateTime endInclusive,
    int breakdownType,
  ) {
    if (_period == _StatsPeriod.year) {
      final expTotals = List<int>.filled(12, 0);
      final incTotals = List<int>.filled(12, 0);
      for (final item in items) {
        final dt = DateTime.fromMillisecondsSinceEpoch(
          item.row.occurredAtMs,
          isUtc: true,
        ).toLocal();
        final mIdx = dt.month - 1;
        if (mIdx >= 0 && mIdx < 12) {
          if (item.isRefund) {
            // 跨月退款冲减退款月支出桶，与结余卡同口径（M6）。
            if (item.isCrossMonthRefund) {
              expTotals[mIdx] -= item.row.amount;
            }
          } else if (item.row.txType == TxType.expense) {
            expTotals[mIdx] += item.netExpenseAmount;
          } else if (item.row.txType == TxType.income) {
            incTotals[mIdx] += item.row.amount;
          }
        }
      }
      return [
        for (var m = 1; m <= 12; m++)
          _TrendBucket(
            shortLabel: '$m月',
            fullLabel: '$_year年$m月',
            expenseAmount: expTotals[m - 1],
            incomeAmount: incTotals[m - 1],
            primaryAmount: breakdownType == TxType.expense
                ? expTotals[m - 1]
                : incTotals[m - 1],
          ),
      ];
    }

    // 月视图 / 自定义日期范围：按日汇总（最多 31 个日桶，超 31 日时按分段聚合）
    final totalDays = endInclusive.difference(start).inDays + 1;
    if (totalDays <= 31) {
      final dailyExp = List<int>.filled(totalDays, 0);
      final dailyInc = List<int>.filled(totalDays, 0);
      for (final item in items) {
        final dt = DateTime.fromMillisecondsSinceEpoch(
          item.row.occurredAtMs,
          isUtc: true,
        ).toLocal();
        final dayStart = DateTime(dt.year, dt.month, dt.day);
        final idx = dayStart.difference(start).inDays;
        if (idx >= 0 && idx < totalDays) {
          if (item.isRefund) {
            if (item.isCrossMonthRefund) {
              dailyExp[idx] -= item.row.amount;
            }
          } else if (item.row.txType == TxType.expense) {
            dailyExp[idx] += item.netExpenseAmount;
          } else if (item.row.txType == TxType.income) {
            dailyInc[idx] += item.row.amount;
          }
        }
      }
      return [
        for (var i = 0; i < totalDays; i++)
          () {
            final d = start.add(Duration(days: i));
            return _TrendBucket(
              shortLabel: '${d.day}日',
              fullLabel: '${d.year}年${d.month}月${d.day}日',
              expenseAmount: dailyExp[i],
              incomeAmount: dailyInc[i],
              primaryAmount: breakdownType == TxType.expense
                  ? dailyExp[i]
                  : dailyInc[i],
            );
          }(),
      ];
    }

    // 跨度 > 31 天时切成 12 个等宽时段桶
    const slotCount = 12;
    final slotDays = (totalDays + slotCount - 1) ~/ slotCount;
    final slotExp = List<int>.filled(slotCount, 0);
    final slotInc = List<int>.filled(slotCount, 0);
    for (final item in items) {
      final dt = DateTime.fromMillisecondsSinceEpoch(
        item.row.occurredAtMs,
        isUtc: true,
      ).toLocal();
      final idx =
          DateTime(dt.year, dt.month, dt.day).difference(start).inDays ~/
          slotDays;
      if (idx >= 0 && idx < slotCount) {
        if (item.isRefund) {
          if (item.isCrossMonthRefund) {
            slotExp[idx] -= item.row.amount;
          }
        } else if (item.row.txType == TxType.expense) {
          slotExp[idx] += item.netExpenseAmount;
        } else if (item.row.txType == TxType.income) {
          slotInc[idx] += item.row.amount;
        }
      }
    }
    return [
      for (var i = 0; i < slotCount; i++)
        () {
          final slotStart = start.add(Duration(days: i * slotDays));
          return _TrendBucket(
            shortLabel: '${slotStart.month}/${slotStart.day}',
            fullLabel:
                '${slotStart.year}年${slotStart.month}月${slotStart.day}日起',
            expenseAmount: slotExp[i],
            incomeAmount: slotInc[i],
            primaryAmount: breakdownType == TxType.expense
                ? slotExp[i]
                : slotInc[i],
          );
        }(),
    ];
  }

  List<_CategoryGroupStat> _buildCategoryGroups(
    List<TransactionViewItem> items,
  ) {
    final map = <String, _MutableCategoryGroup>{};
    for (final item in items) {
      final amt = _effectiveStatsAmount(item);
      if (amt <= 0) continue;
      final parentLabel = item.parentCategoryName ?? item.categoryName ?? '未分类';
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
      group.amount += amt;
      group.count += 1;

      final leafKey = item.row.categoryId ?? 'uncategorized:$leafLabel';
      final existingLeaf = group.leaves[leafKey];
      if (existingLeaf == null) {
        group.leaves[leafKey] = _MutableLeafStat(
          categoryId: item.row.categoryId,
          name: leafLabel,
          amount: amt,
          count: 1,
        );
      } else {
        existingLeaf.amount += amt;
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
          leaves:
              (g.leaves.values.toList()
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

/// 统计页「已用本期收入」6 态计算结果（纯整数十分位百分比，无收入防除零）。
@visibleForTesting
class StatsExpenseRatioDisplay {
  const StatsExpenseRatioDisplay({
    required this.showBar,
    required this.barFactor,
    required this.isOverIncome,
    required this.leadingText,
    required this.labelText,
  });

  final bool showBar;
  final double barFactor;
  final bool isOverIncome;
  final String? leadingText;
  final String labelText;

  static String formatTenthsPercent(int tenths) {
    if (tenths % 10 == 0) {
      return '${tenths ~/ 10}%';
    }
    return '${tenths ~/ 10}.${tenths % 10}%';
  }

  static StatsExpenseRatioDisplay compute({
    required int incomeTotal,
    required int expenseTotal,
    required String currency,
    required bool masked,
    int? precomputedTenths,
  }) {
    if (incomeTotal <= 0) {
      if (expenseTotal > 0) {
        final amt = masked
            ? '****'
            : formatMoney(expenseTotal, currency: currency);
        return StatsExpenseRatioDisplay(
          showBar: false,
          barFactor: 0.0,
          isOverIncome: false,
          leadingText: null,
          labelText: '本期支出 $amt',
        );
      }
      return const StatsExpenseRatioDisplay(
        showBar: false,
        barFactor: 0.0,
        isOverIncome: false,
        leadingText: null,
        labelText: '本期暂无收支',
      );
    }

    if (expenseTotal <= 0) {
      return const StatsExpenseRatioDisplay(
        showBar: true,
        barFactor: 0.0,
        isOverIncome: false,
        leadingText: '已用本期收入',
        labelText: '0%',
      );
    }

    if (expenseTotal > incomeTotal) {
      final overAmt = masked
          ? '****'
          : formatMoney(expenseTotal - incomeTotal, currency: currency);
      return StatsExpenseRatioDisplay(
        showBar: true,
        barFactor: 1.0,
        isOverIncome: true,
        leadingText: null,
        labelText: '支出超出收入 $overAmt',
      );
    }

    final tenths =
        precomputedTenths ??
        ((expenseTotal * 1000 + incomeTotal ~/ 2) ~/ incomeTotal);
    return StatsExpenseRatioDisplay(
      showBar: true,
      barFactor: (expenseTotal / incomeTotal).clamp(0.0, 1.0),
      isOverIncome: false,
      leadingText: '已用本期收入',
      labelText: formatTenthsPercent(tenths),
    );
  }
}

/// 紧凑结余卡：账本摘要、当前期间结余、本期收入、净支出与「已用本期收入」6 态规范。
class _CompactBalanceSummaryCard extends StatelessWidget {
  const _CompactBalanceSummaryCard({
    super.key,
    required this.bookSummary,
    required this.onSelectBooks,
    required this.currency,
    required this.balanceTotal,
    required this.incomeTotal,
    required this.expenseTotal,
    required this.expenseRatioTenths,
    required this.masked,
    required this.readOnly,
    required this.direction,
    required this.switchKey,
    required this.balanceLabel,
  });

  final String bookSummary;
  final VoidCallback onSelectBooks;
  final String currency;
  final int balanceTotal;
  final int incomeTotal;
  final int expenseTotal;
  final int? expenseRatioTenths;
  final bool masked;
  final bool readOnly;
  final int direction;
  final String switchKey;
  final String balanceLabel;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final heroInk = readOnly ? t.readOnlyInk : t.onAccentInk;
    final ratio = StatsExpenseRatioDisplay.compute(
      incomeTotal: incomeTotal,
      expenseTotal: expenseTotal,
      currency: currency,
      masked: masked,
      precomputedTenths: expenseRatioTenths,
    );
    return NotchedMascotHeroCard(
      mascot: OfficialHeroMascot.stats,
      readOnly: readOnly,
      backgroundColor: t.butter,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: 0.64,
              alignment: Alignment.centerLeft,
              child: Align(
                alignment: Alignment.centerLeft,
                child: TactileCard(
                  radius: TreazureTheme.radiusPill,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  onTap: onSelectBooks,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const LuoIllustration(
                        asset: LuoAsset.luoXiaoheiSit,
                        width: 18,
                        height: 18,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          bookSummary,
                          key: const Key('stats_book_summary'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.labelMd,
                        ),
                      ),
                      const SizedBox(width: 3),
                      const Icon(Icons.arrow_drop_down_rounded, size: 14),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            balanceLabel,
            textAlign: TextAlign.center,
            style: t.labelSm.copyWith(color: heroInk.withValues(alpha: 0.72)),
          ),
          const SizedBox(height: 2),
          TreazureDirectionalSwitcher(
            direction: direction,
            alignment: Alignment.center,
            duration: const Duration(milliseconds: 170),
            child: FittedBox(
              key: ValueKey('stats_balance_${switchKey}_$masked'),
              fit: BoxFit.scaleDown,
              alignment: Alignment.center,
              child: masked
                  ? Text(
                      '****',
                      key: const Key('stats_balance_amount'),
                      style: t.amountXl.copyWith(color: heroInk),
                    )
                  : MoneyText(
                      key: const Key('stats_balance_amount'),
                      minorUnits: balanceTotal,
                      currency: currency,
                      signed: false,
                      size: MoneySize.xl,
                      color: heroInk,
                    ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SummaryMoneyCell(
                  label: '收入',
                  fill: readOnly
                      ? t.surface
                      : Color.alphaBlend(
                          t.mint.withValues(alpha: 0.32),
                          t.butter,
                        ),
                  amountKey: const Key('stats_income_amount'),
                  masked: masked,
                  minorUnits: incomeTotal,
                  currency: currency,
                  labelColor: heroInk.withValues(alpha: 0.72),
                  valueColor: heroInk,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SummaryMoneyCell(
                  label: '支出',
                  fill: readOnly
                      ? t.surface
                      : Color.alphaBlend(
                          t.coralSoft.withValues(alpha: 0.57),
                          t.butter,
                        ),
                  amountKey: const Key('stats_expense_amount'),
                  masked: masked,
                  minorUnits: expenseTotal,
                  currency: currency,
                  labelColor: heroInk.withValues(alpha: 0.72),
                  valueColor: heroInk,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Column(
            key: const Key('stats_expense_ratio_row'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (ratio.leadingText != null)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        ratio.leadingText!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.labelMd.copyWith(
                          color: heroInk.withValues(alpha: 0.78),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      ratio.labelText,
                      key: const Key('stats_expense_ratio_label'),
                      style: t.labelMd.copyWith(
                        color: heroInk,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                )
              else
                Text(
                  ratio.labelText,
                  key: const Key('stats_expense_ratio_label'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.labelMd.copyWith(
                    color: ratio.isOverIncome && !readOnly
                        ? t.coralInk
                        : heroInk,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              if (ratio.showBar) ...[
                const SizedBox(height: 5),
                Container(
                  key: const Key('stats_expense_ratio_bar'),
                  height: 8,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: readOnly ? t.surface : t.progressTrack,
                    borderRadius: BorderRadius.circular(
                      TreazureTheme.radiusPill,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(
                      TreazureTheme.radiusPill,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: AnimatedFractionallySizedBox(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        widthFactor: ratio.barFactor,
                        child: Container(
                          color: readOnly
                              ? t.readOnlyInk
                              : (ratio.isOverIncome ? t.progressOver : t.coral),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// 分类构成卡：左环图 + 右明细，支出/收入切换位于卡内右上角。
class _CategoryBreakdownCard extends StatelessWidget {
  const _CategoryBreakdownCard({
    super.key,
    required this.breakdownType,
    required this.breakdownTotal,
    required this.currency,
    required this.groups,
    required this.isEmpty,
    required this.masked,
    required this.onToggleType,
    required this.onSelectGroup,
  });

  final int breakdownType;
  final int breakdownTotal;
  final String currency;
  final List<_CategoryGroupStat> groups;
  final bool isEmpty;
  final bool masked;
  final ValueChanged<int> onToggleType;
  final ValueChanged<_CategoryGroupStat> onSelectGroup;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final isExpense = breakdownType == TxType.expense;
    final centerTitle = isExpense ? '总支出' : '总收入';
    final emptyLabel = isExpense ? '支出' : '收入';

    return TactileCard(
      padding: const EdgeInsets.all(TreazureTheme.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '分类构成',
                  style: t.headlineSm,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              _StatsTypeSegmentedToggle(
                key: const Key('stats_breakdown_type_toggle'),
                txType: breakdownType,
                onChanged: onToggleType,
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (isEmpty || groups.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  const LuoIllustration(
                    asset: LuoAsset.heixiuFront,
                    width: 56,
                    height: 48,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '当前周期暂无$currency $emptyLabel记录',
                      style: t.bodyMd,
                    ),
                  ),
                ],
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final donutSize = constraints.maxWidth < 290 ? 104.0 : 128.0;
                final previewGroups = groups.take(5).toList(growable: false);
                final remainingCount = groups.length - previewGroups.length;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    RepaintBoundary(
                      child: SizedBox(
                        key: const Key('stats_donut_chart'),
                        width: donutSize,
                        height: donutSize,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            CustomPaint(
                              size: Size(donutSize, donutSize),
                              painter: _TactileDonutPainter(
                                slices: [
                                  for (final g in groups)
                                    _DonutSlice(
                                      amount: g.amount,
                                      color: g.color,
                                    ),
                                ],
                                total: breakdownTotal,
                                strokeColor: t.ink,
                                centerColor: t.surface,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    centerTitle,
                                    style: t.labelSm.copyWith(
                                      fontSize: 10,
                                      color: t.inkSoft,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: masked
                                        ? Text(
                                            '****',
                                            style: t.amountList,
                                            textAlign: TextAlign.center,
                                          )
                                        : MoneyText(
                                            minorUnits: breakdownTotal,
                                            currency: currency,
                                            size: MoneySize.sm,
                                            textAlign: TextAlign.center,
                                          ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        key: const Key('stats_breakdown_legend'),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < previewGroups.length; i++) ...[
                            if (i > 0) const SizedBox(height: 8),
                            _BreakdownLegendItem(
                              group: previewGroups[i],
                              totalAmount: breakdownTotal,
                              onTap: () => onSelectGroup(previewGroups[i]),
                            ),
                          ],
                          if (remainingCount > 0) ...[
                            const SizedBox(height: 6),
                            Text(
                              '其余 $remainingCount 项见下方排行',
                              style: t.labelSm.copyWith(color: t.inkSoft),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _BreakdownLegendItem extends StatelessWidget {
  const _BreakdownLegendItem({
    required this.group,
    required this.totalAmount,
    required this.onTap,
  });

  final _CategoryGroupStat group;
  final int totalAmount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final pct = integerPercent(group.amount, totalAmount);
    return InkWell(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: group.color,
              shape: BoxShape.circle,
              border: Border.all(color: t.ink),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              group.name,
              style: t.labelMd,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text('$pct%', style: t.labelMd),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right_rounded, size: 14, color: t.inkSoft),
        ],
      ),
    );
  }
}

class _PeriodModeButton extends StatelessWidget {
  const _PeriodModeButton({
    super.key,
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
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? t.mint : t.surfaceSunken,
          borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
          border: Border.all(
            color: selected ? t.ink : t.divider,
            width: TreazureTheme.strokeRegular,
          ),
        ),
        child: Text(
          label,
          style: t.labelMd.copyWith(color: selected ? t.onAccentInk : t.ink),
        ),
      ),
    );
  }
}

/// 正式稿 3:151 每日收支趋势的双柱单柱（支出珊瑚/收入薄荷，墨色描边）。
class _TrendBar extends StatelessWidget {
  const _TrendBar({
    required this.amount,
    required this.maxAmount,
    required this.selected,
    required this.color,
  });

  final int amount;
  final int maxAmount;
  final bool selected;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return AnimatedContainer(
      duration: TreazureMotion.pressDuration,
      width: double.infinity,
      height: maxAmount == 0 || amount == 0
          ? 0
          : math.max(10.0, (amount * 98) ~/ maxAmount * 1.0),
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
        border: selected && amount != 0 ? Border.all(color: t.inkSoft) : null,
      ),
    );
  }
}

/// 趋势卡右上角图例点（正式稿：收入绿点 + 支出珊瑚点）。
class _TrendLegendDot extends StatelessWidget {
  const _TrendLegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 6,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        const SizedBox(width: 4),
        Text(label, style: t.labelSm),
      ],
    );
  }
}

class _TrendBucket {
  const _TrendBucket({
    required this.shortLabel,
    required this.fullLabel,
    required this.expenseAmount,
    required this.incomeAmount,
    required this.primaryAmount,
  });

  final String shortLabel;
  final String fullLabel;
  final int expenseAmount;
  final int incomeAmount;
  final int primaryAmount;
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
    super.key,
    required this.txType,
    required this.onChanged,
  });

  final int txType;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return SizedBox(
      width: 104,
      child: TreazureSlidingSegment<int>(
        value: txType,
        onChanged: onChanged,
        backgroundColor: t.surfaceSunken,
        borderColor: t.ink,
        shadows: const [],
        padding: const EdgeInsets.all(2),
        itemPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        textStyle: t.labelSm.copyWith(fontWeight: FontWeight.w700),
        options: [
          TreazureSlidingSegmentOption<int>(
            value: TxType.expense,
            label: '支出',
            activeColor: t.butter,
            activeTextColor: t.onAccentInk,
            inactiveTextColor: t.inkSoft,
          ),
          TreazureSlidingSegmentOption<int>(
            value: TxType.income,
            label: '收入',
            activeColor: t.butter,
            activeTextColor: t.onAccentInk,
            inactiveTextColor: t.inkSoft,
          ),
        ],
      ),
    );
  }
}

class _TrendChartCard extends StatelessWidget {
  const _TrendChartCard({
    super.key,
    required this.title,
    required this.currency,
    required this.buckets,
    required this.selectedIndex,
    required this.hasAnyActivity,
    required this.masked,
    required this.onSelectBucket,
  });

  final String title;
  final String currency;
  final List<_TrendBucket> buckets;
  final int selectedIndex;
  final bool hasAnyActivity;
  final bool masked;
  final ValueChanged<int> onSelectBucket;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    // 日视图最多 31 个桶：柱宽由槽位自适应，仅间隙随桶数收紧。
    final barGap = buckets.length >= 24 ? 1.0 : 3.0;
    final slotPad = buckets.length >= 24 ? 0.5 : 2.0;
    var maxAmount = 0;
    for (final b in buckets) {
      if (b.expenseAmount > maxAmount) maxAmount = b.expenseAmount;
      if (b.incomeAmount > maxAmount) maxAmount = b.incomeAmount;
    }
    final activeBucket = buckets.isEmpty
        ? null
        : buckets[selectedIndex.clamp(0, buckets.length - 1)];

    return Semantics(
      label: masked ? '$title（金额已隐藏）' : title,
      child: TactileCard(
        padding: const EdgeInsets.all(TreazureTheme.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: t.headlineSm,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _TrendLegendDot(color: t.mint, label: '收入'),
                  const SizedBox(width: 8),
                  _TrendLegendDot(color: t.coral, label: '支出'),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (!hasAnyActivity || activeBucket == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                '当前周期暂无$currency 收支趋势数据',
                style: t.bodySm.copyWith(color: t.inkSoft),
              ),
            )
          else ...[
            // 柱状图轨道（固定 110px 高，安全零溢出）；正式稿为支出/收入双柱并列。
            Container(
              height: 110,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: t.divider)),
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
                          padding: EdgeInsets.symmetric(horizontal: slotPad),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: _TrendBar(
                                  amount: buckets[i].expenseAmount,
                                  maxAmount: maxAmount,
                                  selected: i == selectedIndex,
                                  color: t.coral,
                                ),
                              ),
                              SizedBox(width: barGap),
                              Expanded(
                                child: _TrendBar(
                                  amount: buckets[i].incomeAmount,
                                  maxAmount: maxAmount,
                                  selected: i == selectedIndex,
                                  color: t.mint,
                                ),
                              ),
                            ],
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
                Text(buckets[buckets.length ~/ 2].shortLabel, style: t.labelSm),
                Text(buckets.last.shortLabel, style: t.labelSm),
              ],
            ),
          ],
        ],
      ),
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
    super.key,
    required this.group,
    required this.totalAmount,
    required this.currency,
    required this.masked,
    required this.expanded,
    required this.onToggleExpand,
    required this.onTapCategory,
  });

  final _CategoryGroupStat group;
  final int totalAmount;
  final String currency;
  final bool masked;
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
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: group.color,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: t.ink),
                  ),
                  child: Text(
                    group.name.characters.take(1).toString(),
                    style: t.labelSm.copyWith(color: t.onAccentInk),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        group.name,
                        style: t.labelLg,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text('$pct%', style: t.bodySm),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 115),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: masked
                        ? Text('****', style: t.amountList)
                        : MoneyText(
                            minorUnits: group.amount,
                            currency: currency,
                            size: MoneySize.sm,
                          ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  expanded
                      ? Icons.keyboard_arrow_down_rounded
                      : Icons.chevron_right_rounded,
                  size: 18,
                  color: t.inkSoft,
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
                        masked
                            ? '${leaf.name} ****'
                            : '${leaf.name} ${formatMoney(leaf.amount, currency: currency)}',
                        style: t.labelSm.copyWith(
                          color: t.onAccentInk,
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
