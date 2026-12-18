/// 07 搜索与筛选页（对齐正式原型 390×869）：右上探头罗小黑搜索框 + 顶栏共用筛选抽屉与重置 +
/// 折行筛选胶囊（保留明细自己的时间项）+ 奶油黄统计条 + 按日期分组虚拟化流水卡片（38×38 圆角方图标）。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/money.dart';
import '../../domain/sync/app_terminology.dart';
import '../theme/treazure_theme.dart';
import '../widgets/filter_drawer_sheet.dart';
import '../widgets/luo_xiaohei_assets.dart';
import '../widgets/tactile_components.dart';
import '../widgets/transaction_row.dart';
import 'transaction_detail_page.dart';

sealed class _SearchListEntry {
  const _SearchListEntry();
}

final class _SearchDayHeaderEntry extends _SearchListEntry {
  const _SearchDayHeaderEntry({
    required this.headerLabel,
    required this.summaryLabel,
  });

  final String headerLabel;
  final String summaryLabel;
}

final class _SearchTxRowEntry extends _SearchListEntry {
  const _SearchTxRowEntry({
    required this.item,
    required this.isFirst,
    required this.isLast,
  });

  final TransactionViewItem item;
  final bool isFirst;
  final bool isLast;
}

class SearchFilterPage extends StatefulWidget {
  const SearchFilterPage({
    super.key,
    required this.controller,
    this.initialCategoryId,
    this.initialSelection,
    this.initialCurrency,
    this.initialAccountId,
    this.initialTxType,
  });

  final TreazureController controller;
  final String? initialCategoryId;
  final TreazureFilterSelection? initialSelection;
  final String? initialCurrency;
  final String? initialAccountId;
  final int? initialTxType;

  @override
  State<SearchFilterPage> createState() => _SearchFilterPageState();
}

class _SearchFilterCache {
  const _SearchFilterCache({
    required this.dataVersion,
    required this.cacheKey,
    required this.results,
    required this.entries,
    required this.expenseByCur,
    required this.incomeByCur,
  });

  final int dataVersion;
  final String cacheKey;
  final List<TransactionViewItem> results;
  final List<_SearchListEntry> entries;
  final Map<String, int> expenseByCur;
  final Map<String, int> incomeByCur;
}

class _SearchFilterPageState extends State<SearchFilterPage> {
  final _searchCtrl = TextEditingController();
  FilterTimePreset _period = FilterTimePreset.all;
  DateTimeRange? _customRange;
  Set<String> _selectedBookIds = <String>{};
  Set<int> _selectedTxTypes = <int>{};
  Set<String> _selectedAccountIds = <String>{};
  Set<String> _selectedActorNames = <String>{};
  String? _categoryId;
  String? _currency;
  bool _onlyPending = false;
  String? _syncedActiveBookId;
  int? _syncedWorkspaceSessionId;

  MultiBookFilterSnapshot? _multiBookSnapshot;
  int _multiBookSnapshotVersion = -1;
  bool _loadingMultiBook = false;
  int _multiBookRequestSeq = 0;
  _SearchFilterCache? _cache;

  @override
  void initState() {
    super.initState();
    _syncDefaultBookIfNeeded();
    final seed = widget.initialSelection;
    if (seed != null) {
      if (seed.bookIds.isNotEmpty) _selectedBookIds = Set.of(seed.bookIds);
      _selectedActorNames = Set.of(seed.actorNames);
      _selectedAccountIds = Set.of(seed.accountIds);
      _selectedTxTypes = Set.of(seed.txTypes);
      _period = seed.timePreset;
      _customRange = seed.customRange;
      _onlyPending = seed.onlyPending;
    }
    _currency = widget.initialCurrency;
    if (widget.initialTxType != null) {
      _selectedTxTypes = <int>{widget.initialTxType!};
    }
    if (widget.initialAccountId != null) {
      _selectedAccountIds = <String>{widget.initialAccountId!};
    }
    _categoryId = widget.initialCategoryId;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _syncDefaultBookIfNeeded() {
    final c = widget.controller;
    final activeId = c.activeBookId;
    if (_syncedWorkspaceSessionId != c.workspaceSessionId) {
      if (_syncedWorkspaceSessionId != null) {
        _searchCtrl.clear();
        _selectedTxTypes = {};
        _customRange = null;
        _period = FilterTimePreset.all;
        _onlyPending = false;
      }
      _syncedWorkspaceSessionId = c.workspaceSessionId;
      _syncedActiveBookId = activeId;
      _selectedBookIds = activeId == null ? <String>{} : <String>{activeId};
      _selectedAccountIds = <String>{};
      _selectedActorNames = <String>{};
      _categoryId = null;
      _currency = null;
      _multiBookSnapshot = null;
      _multiBookSnapshotVersion = -1;
      _loadingMultiBook = false;
      _multiBookRequestSeq++;
      _cache = null;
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
          _cache = null;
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
      _cache = null;
    });
  }

  bool _openingResult = false;

  Future<void> _openResult(TransactionViewItem item) async {
    if (_openingResult || ModalRoute.isCurrentOf(context) == false) return;
    final c = widget.controller;
    final session = c.workspaceSessionId;
    final id = item.row.bookId;
    _openingResult = true;
    try {
      if (c.activeBookId != id) {
        final book = c.books.where((b) => b.bookId == id).firstOrNull;
        if (book == null) {
          await _refreshMultiBookSnapshot();
          return;
        }
        final allowed = await showCriticalConfirmDialog(
          context,
          title: '切换到「${book.displayName}」？',
          body: const Text('这笔账单属于另一本账本。切换后可以查看详情，返回时保留搜索条件。'),
          dangerous: false,
          confirmLabel: '切换并查看',
          cancelLabel: '取消',
        );
        if (!allowed ||
            !mounted ||
            session != c.workspaceSessionId ||
            !c.books.any((b) => b.bookId == id)) {
          return;
        }
        await c.switchBook(id);
      }
      if (!mounted ||
          session != c.workspaceSessionId ||
          ModalRoute.isCurrentOf(context) == false) {
        return;
      }
      if (c.activeBookId != id ||
          c.transactionViewById(item.row.id)?.row.isDeleted != false) {
        throw StateError('record no longer active');
      }
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              TransactionDetailPage(controller: c, transactionId: item.row.id),
        ),
      );
    } on Object {
      if (mounted && session == c.workspaceSessionId) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('暂时无法打开这笔记录，请检查账本或访问权限')));
      }
    } finally {
      _openingResult = false;
    }
  }

  void _resetFilters() {
    final activeId = widget.controller.activeBookId;
    setState(() {
      _multiBookRequestSeq++;
      _loadingMultiBook = false;
      _searchCtrl.clear();
      _period = FilterTimePreset.all;
      _customRange = null;
      _selectedBookIds = activeId == null ? <String>{} : <String>{activeId};
      _selectedTxTypes = <int>{};
      _selectedAccountIds = <String>{};
      _selectedActorNames = <String>{};
      _categoryId = null;
      _currency = null;
      _onlyPending = false;
      _multiBookSnapshot = null;
      _multiBookSnapshotVersion = -1;
      _cache = null;
    });
  }

  bool _openingFilters = false;

  Future<void> _openFilterDrawer(TreazureController c) async {
    if (_openingFilters || ModalRoute.isCurrentOf(context) == false) return;
    _openingFilters = true;
    FocusScope.of(context).unfocus();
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
        onlyPending: _onlyPending,
        timePreset: _period,
        customRange: _customRange,
      ),
      resetSelection: TreazureFilterSelection(
        bookIds: activeId == null ? const <String>{} : <String>{activeId},
        txTypes: const <int>{},
        accountIds: const <String>{},
        actorNames: const <String>{},
        timePreset: FilterTimePreset.all,
      ),
      showTimeFilter: true,
      includeTransferType: true,
      initialAccounts: initialSnapshot.accounts,
      initialActors: initialSnapshot.actors,
    );

    if (result == null || !mounted || c.workspaceSessionId != sessionId) return;

    final effectiveBooks = result.bookIds.isEmpty && activeId != null
        ? <String>{activeId}
        : Set<String>.from(result.bookIds);

    setState(() {
      _multiBookSnapshot = null;
      _multiBookSnapshotVersion = -1;
      _selectedBookIds = effectiveBooks;
      _selectedTxTypes = Set<int>.from(result.txTypes);
      _selectedAccountIds = Set<String>.from(result.accountIds);
      _selectedActorNames = Set<String>.from(result.actorNames);
      _onlyPending = result.onlyPending;
      _period = result.timePreset;
      _customRange = result.timePreset == FilterTimePreset.custom
          ? result.customRange
          : null;
      _cache = null;
    });

    await _refreshMultiBookSnapshot();
  }

  (DateTime?, DateTime?) _dateRange() {
    final now = DateTime.now();
    switch (_period) {
      case FilterTimePreset.thisMonth:
        return (DateTime(now.year, now.month, 1), now);
      case FilterTimePreset.last90Days:
        return (now.subtract(const Duration(days: 90)), now);
      case FilterTimePreset.thisYear:
        return (DateTime(now.year, 1, 1), now);
      case FilterTimePreset.custom:
        if (_customRange == null) return (null, null);
        return (_customRange!.start, _customRange!.end);
      case FilterTimePreset.all:
        return (null, null);
    }
  }

  _SearchFilterCache _resolveResults(TreazureController c) {
    final q = _searchCtrl.text;
    final sortedBooks = _selectedBookIds.toList()..sort();
    final sortedTypes = _selectedTxTypes.toList()..sort();
    final sortedAccounts = _selectedAccountIds.toList()..sort();
    final sortedActors = _selectedActorNames.toList()..sort();
    final cacheKey =
        '${c.activeBookId}|$q|${_period.name}|$_customRange|'
        '${sortedBooks.join(",")}|${sortedTypes.join(",")}|'
        '${sortedAccounts.join(",")}|${sortedActors.join(",")}|'
        '$_categoryId|$_currency|$_onlyPending|${_multiBookSnapshot?.transactions.length ?? -1}';

    final existing = _cache;
    if (existing != null &&
        existing.dataVersion == c.dataVersion &&
        existing.cacheKey == cacheKey) {
      return existing;
    }

    final (startDate, endDate) = _dateRange();
    List<TransactionViewItem> results;
    if (_usesMultiBookSnapshot(c)) {
      results = c.filterTransactionViews(
        _multiBookSnapshot?.transactions ?? const [],
        filterTxTypes: _selectedTxTypes.isEmpty ? null : _selectedTxTypes,
        filterAccountIds: _selectedAccountIds.isEmpty
            ? null
            : _selectedAccountIds,
        filterActorNames: _selectedActorNames.isEmpty
            ? null
            : _selectedActorNames,
        searchQuery: q,
        startDate: startDate,
        endDate: endDate,
        categoryId: _categoryId,
        onlyPending: _onlyPending,
        categoryParentsByBook: _multiBookSnapshot?.categoryParentsByBook,
      );
    } else {
      final base = c.buildTransactionViews(
        searchQuery: q,
        startDate: startDate,
        endDate: endDate,
        categoryId: _categoryId,
        onlyPending: _onlyPending,
      );
      if (_selectedTxTypes.isEmpty &&
          _selectedAccountIds.isEmpty &&
          _selectedActorNames.isEmpty) {
        results = base;
      } else {
        results = c.filterTransactionViews(
          base,
          filterTxTypes: _selectedTxTypes.isEmpty ? null : _selectedTxTypes,
          filterAccountIds: _selectedAccountIds.isEmpty
              ? null
              : _selectedAccountIds,
          filterActorNames: _selectedActorNames.isEmpty
              ? null
              : _selectedActorNames,
        );
      }
    }

    if (_currency != null) {
      results = results
          .where((item) => item.accountCurrency == _currency)
          .toList(growable: false);
    }
    final expenseByCur = <String, int>{};
    final incomeByCur = <String, int>{};
    final grouped = <String, List<TransactionViewItem>>{};
    for (final item in results) {
      if (item.row.txType == TxType.expense) {
        expenseByCur[item.accountCurrency] =
            (expenseByCur[item.accountCurrency] ?? 0) + item.netExpenseAmount;
      } else if (item.row.txType == TxType.income && !item.isRefund) {
        incomeByCur[item.accountCurrency] =
            (incomeByCur[item.accountCurrency] ?? 0) + item.row.amount;
      }
      final dayKey = item.localDate.isNotEmpty
          ? item.localDate
          : localDateKey(item.row.occurredAtMs, item.row.tzOffsetMin);
      grouped.putIfAbsent(dayKey, () => []).add(item);
    }

    final entries = <_SearchListEntry>[];
    for (final entry in grouped.entries) {
      final dayExp = <String, int>{};
      final dayInc = <String, int>{};
      final refunds = <String, int>{};
      for (final item in entry.value) {
        if (item.row.txType == TxType.expense) {
          dayExp[item.accountCurrency] =
              (dayExp[item.accountCurrency] ?? 0) + item.netExpenseAmount;
        } else if (item.isRefund) {
          refunds[item.accountCurrency] =
              (refunds[item.accountCurrency] ?? 0) + item.row.amount;
        } else if (item.row.txType == TxType.income) {
          dayInc[item.accountCurrency] =
              (dayInc[item.accountCurrency] ?? 0) + item.row.amount;
        }
      }
      final parts = <String>[
        if (dayExp.isNotEmpty)
          '支出 ${dayExp.entries.map((e) => formatMoney(e.value, currency: e.key)).join(" · ")}',
        if (dayInc.isNotEmpty)
          '收入 ${dayInc.entries.map((e) => formatMoney(e.value, currency: e.key)).join(" · ")}',
        for (final e in refunds.entries)
          '退款 ${formatMoney(e.value, currency: e.key)}',
      ];
      entries.add(
        _SearchDayHeaderEntry(
          headerLabel: formatDayHeaderWithWeekday(entry.key),
          summaryLabel: parts.join(' · '),
        ),
      );
      for (var i = 0; i < entry.value.length; i++) {
        entries.add(
          _SearchTxRowEntry(
            item: entry.value[i],
            isFirst: i == 0,
            isLast: i == entry.value.length - 1,
          ),
        );
      }
    }

    return _cache = _SearchFilterCache(
      dataVersion: c.dataVersion,
      cacheKey: cacheKey,
      results: List<TransactionViewItem>.unmodifiable(results),
      entries: List<_SearchListEntry>.unmodifiable(entries),
      expenseByCur: Map<String, int>.unmodifiable(expenseByCur),
      incomeByCur: Map<String, int>.unmodifiable(incomeByCur),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;

    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        _syncDefaultBookIfNeeded();
        if (_usesMultiBookSnapshot(c) &&
            !_loadingMultiBook &&
            _multiBookSnapshotVersion != c.dataVersion) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted &&
                !_loadingMultiBook &&
                _multiBookSnapshotVersion != c.dataVersion) {
              _refreshMultiBookSnapshot();
            }
          });
        }

        final cache = _resolveResults(c);
        final results = cache.results;
        final entries = cache.entries;
        final expenseByCur = cache.expenseByCur;
        final incomeByCur = cache.incomeByCur;
        final pendingTotal = c.pendingTransactionCount;
        final actors = _multiBookSnapshot?.actors ?? c.activeActors;

        final typeLabel = _selectedTxTypes.isEmpty
            ? '全部类型 ▾'
            : (_selectedTxTypes.length == 1
                  ? '${_selectedTxTypes.first == refundFilterType ? '退款' : txTypeLabel(_selectedTxTypes.first)} ▾'
                  : '类型 ${_selectedTxTypes.length} 项 ▾');
        final accountLabel = _selectedAccountIds.isEmpty
            ? '全部账户 ▾'
            : (_selectedAccountIds.length == 1
                  ? '${c.accountById(_selectedAccountIds.first)?.name ?? '已选账户'} ▾'
                  : '账户 ${_selectedAccountIds.length} 项 ▾');
        final actorLabel = _selectedActorNames.isEmpty
            ? '全部成员 ▾'
            : (_selectedActorNames.length == 1
                  ? _selectedActorNames.first
                  : '成员 ${_selectedActorNames.length} 项');

        final filterSelection = TreazureFilterSelection(
          bookIds: _selectedBookIds,
          txTypes: _selectedTxTypes,
          accountIds: _selectedAccountIds,
          actorNames: _selectedActorNames,
          onlyPending: _onlyPending,
          timePreset: _period,
          customRange: _customRange,
        );
        final activeFilterCount = filterSelection.activeDimensionCount(
          defaultBookId: c.activeBookId,
          defaultTxTypes: const <int>{},
          includeTime: true,
        );

        return Scaffold(
          body: SafeArea(
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 顶栏：返回方钮 + 标题 + 共用筛选漏斗圆钮 + 右侧重置胶囊
                        Row(
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => Navigator.of(context).pop(),
                              child: Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: t.surface,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: t.ink,
                                    width: TreazureTheme.strokeRegular,
                                  ),
                                  boxShadow: t.hardSm,
                                ),
                                child: Icon(
                                  Icons.arrow_back_rounded,
                                  size: 20,
                                  color: t.ink,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(child: Text('搜索与筛选', style: t.headlineMd)),
                            SizedBox(
                              width: 38,
                              height: 38,
                              child: TactileCard(
                                key: const Key('search_filter_drawer_button'),
                                radius: TreazureTheme.radiusPill,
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
                            const SizedBox(width: 8),
                            TactileButton(
                              key: const Key('search_reset_button'),
                              label: '重置',
                              compact: true,
                              variant: TactileButtonVariant.secondary,
                              onPressed: _resetFilters,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),

                        // 右上角探头罗小黑与嘿咻 + 搜索框（对齐 07 正式原型）
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 42),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: t.surface,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: t.ink,
                                    width: TreazureTheme.strokeRegular,
                                  ),
                                  boxShadow: t.hardMd,
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.search_rounded, color: t.ink),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: TextField(
                                        key: const Key('search_filter_input'),
                                        controller: _searchCtrl,
                                        onChanged: (_) => setState(() {}),
                                        decoration: const InputDecoration(
                                          border: InputBorder.none,
                                          enabledBorder: InputBorder.none,
                                          focusedBorder: InputBorder.none,
                                          filled: false,
                                          hintText: '搜索备注、分类、账户、标签或成员…',
                                        ),
                                      ),
                                    ),
                                    if (_searchCtrl.text.isNotEmpty)
                                      GestureDetector(
                                        onTap: () =>
                                            setState(() => _searchCtrl.clear()),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: t.surfaceSunken,
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                          ),
                                          child: Text('清除', style: t.labelSm),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            const Positioned(
                              top: 0,
                              right: 10,
                              child: IgnorePointer(
                                child: LuoIllustration(
                                  asset: LuoAsset.luoXiaoheiSearchPeek,
                                  width: 108,
                                  height: 62,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // 折行筛选胶囊组（保留明细自己的时间项，点击筛选条件亦可呼出共用抽屉）
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _FilterPill(
                              key: const Key('search_time_filter_pill'),
                              label:
                                  '${filterTimePresetLabel(_period, _customRange)} ▾',
                              selected: _period != FilterTimePreset.all,
                              selectedBg: t.butter,
                              onTap: () => _openFilterDrawer(c),
                            ),
                            if (_selectedBookIds.length > 1 ||
                                (_selectedBookIds.length == 1 &&
                                    !_selectedBookIds.contains(c.activeBookId)))
                              _FilterPill(
                                label: '记账本 ${_selectedBookIds.length} 项 ▾',
                                selected: true,
                                selectedBg: t.butter,
                                onTap: () => _openFilterDrawer(c),
                              ),
                            _FilterPill(
                              label: typeLabel,
                              selected: _selectedTxTypes.isNotEmpty,
                              selectedBg: t.mint,
                              onTap: () => _openFilterDrawer(c),
                            ),
                            _FilterPill(
                              label: accountLabel,
                              selected: _selectedAccountIds.isNotEmpty,
                              selectedBg: t.lavenderSoft,
                              onTap: () => _openFilterDrawer(c),
                            ),
                            if (actors.length > 1 ||
                                _selectedActorNames.isNotEmpty)
                              _FilterPill(
                                label: actorLabel,
                                selected: _selectedActorNames.isNotEmpty,
                                selectedBg: t.lavenderSoft,
                                onTap: () => _openFilterDrawer(c),
                              ),
                            if (_onlyPending || pendingTotal > 0)
                              _FilterPill(
                                label: '待同步 ($pendingTotal)',
                                selected: _onlyPending,
                                selectedBg: t.coralSoft,
                                onTap: () => _openFilterDrawer(c),
                              ),
                            if (_currency != null)
                              _FilterPill(
                                label: '$_currency ✕',
                                selected: true,
                                selectedBg: t.butter,
                                onTap: () => setState(() => _currency = null),
                              ),
                            if (_categoryId != null)
                              _FilterPill(
                                label: '清除分类筛选 ✕',
                                selected: true,
                                selectedBg: t.butter,
                                onTap: () => setState(() => _categoryId = null),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // 奶油黄统计摘要条
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: t.butter,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: t.ink,
                              width: TreazureTheme.strokeRegular,
                            ),
                            boxShadow: t.hardSm,
                          ),
                          child: Row(
                            children: [
                              Text(
                                '共找到 ${results.length} 笔账单',
                                style: t.labelLg.copyWith(color: t.onAccentInk),
                              ),
                              const Spacer(),
                              if (expenseByCur.isNotEmpty)
                                Flexible(
                                  child: Text(
                                    c.privacyMasked
                                        ? '支出 ****'
                                        : '支出 ${expenseByCur.entries.map((e) => formatMoney(e.value, currency: e.key)).join(" · ")}',
                                    style: t.labelMd.copyWith(
                                      color: t.onAccentInk,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                    textAlign: TextAlign.right,
                                  ),
                                )
                              else if (incomeByCur.isNotEmpty)
                                Flexible(
                                  child: Text(
                                    c.privacyMasked
                                        ? '收入 ****'
                                        : '收入 ${incomeByCur.entries.map((e) => formatMoney(e.value, currency: e.key)).join(" · ")}',
                                    style: t.labelMd.copyWith(
                                      color: t.onAccentInk,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                    textAlign: TextAlign.right,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ),
                  ),
                ),
                if ((_multiBookSnapshot?.rejectedBookIds.isNotEmpty ?? false) ||
                    (_multiBookSnapshot?.unavailableBookIds.isNotEmpty ??
                        false))
                  SliverToBoxAdapter(
                    child: TextButton(
                      onPressed: _loadingMultiBook
                          ? null
                          : _refreshMultiBookSnapshot,
                      child: const Text('部分账本无权访问或本地不可用，点此重试'),
                    ),
                  ),
                if (_loadingMultiBook && _multiBookSnapshot == null)
                  const SliverToBoxAdapter(child: LinearProgressIndicator())
                else if (results.isEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                    sliver: SliverToBoxAdapter(
                      child: TactileCard(
                        child: Column(
                          children: [
                            const LuoIllustration(
                              asset: LuoAsset.luoXiaoheiSit,
                              width: 72,
                              height: 72,
                            ),
                            const SizedBox(height: 8),
                            Text('没有找到匹配的账单', style: t.headlineSm),
                            const SizedBox(height: 4),
                            Text('换个关键词或放宽筛选条件试试', style: t.bodySm),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                    sliver: SliverList.builder(
                      itemCount: entries.length,
                      itemBuilder: (context, i) {
                        final entry = entries[i];
                        switch (entry) {
                          case _SearchDayHeaderEntry(
                            :final headerLabel,
                            :final summaryLabel,
                          ):
                            return Padding(
                              padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
                              child: Row(
                                children: [
                                  Text(headerLabel, style: t.labelLg),
                                  const SizedBox(width: 8),
                                  if (summaryLabel.isNotEmpty)
                                    Expanded(
                                      child: Text(
                                        c.privacyMasked ? '****' : summaryLabel,
                                        style: t.labelSm.copyWith(
                                          color: t.inkSoft,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                        textAlign: TextAlign.right,
                                      ),
                                    ),
                                ],
                              ),
                            );
                          case _SearchTxRowEntry(
                            :final item,
                            :final isFirst,
                            :final isLast,
                          ):
                            return RepaintBoundary(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  bottom: isLast ? 10 : 0,
                                ),
                                child: TreazureCardSlice(
                                  isFirst: isFirst,
                                  isLast: isLast,
                                  readOnly: c.isReadOnlyBook,
                                  dividerThickness: 1.2,
                                  child: TreazureTransactionRow(
                                    key: Key('search_tx_row_${item.row.id}'),
                                    item: item,
                                    readOnly: c.isReadOnlyBook,
                                    privacyMasked: c.privacyMasked,
                                    actorName:
                                        item.row.createdByName ??
                                        c.currentDisplayName,
                                    isSharedBook:
                                        (c.activeBookEntry?.memberCount ?? 1) >
                                        1,
                                    showFullDate: true,
                                    showSyncBadges: false,
                                    onTap: () => _openResult(item),
                                  ),
                                ),
                              ),
                            );
                        }
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.selectedBg,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color selectedBg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? selectedBg : t.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: t.ink, width: TreazureTheme.strokeRegular),
          boxShadow: selected ? t.hardSm : const [],
        ),
        child: Text(
          label,
          style: t.labelMd.copyWith(color: selected ? t.onAccentInk : t.ink),
        ),
      ),
    );
  }
}
