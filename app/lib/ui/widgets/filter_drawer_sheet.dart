/// 统计页与明细搜索页共用的贴底筛选抽屉。
///
/// 设计约束：
/// - 贴底弹出（顶部圆角、底部贴边，内部 `mainAxisSize: MainAxisSize.min` + `SafeArea(top: false)`），
///   按内容自然高度收缩，避免按钮下方大块空白，同时保留底部安全区；
/// - 统计页打开时 `showTimeFilter = false`（右抽屉无时间项）；明细/搜索页打开时
///   `showTimeFilter = true`（保留明细自己的时间筛选项）；
/// - 支持记账本、账单类型、账户、成员多选；每个维度进入子选择面板勾选后点「确认」返回汇总，
///   在汇总行展示「已选 N 项」；只有点击底部「查看结果」才将筛选条件返回并应用到页面。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../data/local/registry_database.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';
import 'tactile_components.dart';
import 'treazure_plugins.dart';

/// 明细/搜索页在共用抽屉中可选的时间预设。
enum FilterTimePreset { all, thisMonth, last90Days, thisYear, custom }

String filterTimePresetLabel(FilterTimePreset preset, DateTimeRange? range) {
  return switch (preset) {
    FilterTimePreset.all => '全部时间',
    FilterTimePreset.thisMonth => '本月',
    FilterTimePreset.last90Days => '近 90 天',
    FilterTimePreset.thisYear => '今年',
    FilterTimePreset.custom =>
      range == null ? '自定义范围' : formatFullYearDateRange(range.start, range.end),
  };
}

/// 跨年/自定义日期范围完整展示起止年份。
String formatFullYearDateRange(DateTime start, DateTime end) =>
    '${start.year}年${start.month}月${start.day}日 - ${end.year}年${end.month}月${end.day}日';

/// 筛选抽屉的完整条件快照（不可变）。
class TreazureFilterSelection {
  const TreazureFilterSelection({
    required this.bookIds,
    required this.txTypes,
    required this.accountIds,
    required this.actorNames,
    this.timePreset = FilterTimePreset.all,
    this.customRange,
    this.onlyPending = false,
  });

  final Set<String> bookIds;
  final Set<int> txTypes;
  final Set<String> accountIds;
  final Set<String> actorNames;
  final FilterTimePreset timePreset;
  final DateTimeRange? customRange;
  final bool onlyPending;

  /// 汇总统计：除默认单账本/单类型外额外激活的筛选条数（供外部按钮红点提示）。
  int activeDimensionCount({
    required String? defaultBookId,
    required Set<int> defaultTxTypes,
    required bool includeTime,
  }) {
    var count = onlyPending ? 1 : 0;
    final defaultBooks = defaultBookId == null
        ? const <String>{}
        : <String>{defaultBookId};
    if (!_sameSet(bookIds, defaultBooks)) count++;
    if (!_sameSet(txTypes, defaultTxTypes)) count++;
    if (accountIds.isNotEmpty) count++;
    if (actorNames.isNotEmpty) count++;
    if (includeTime && timePreset != FilterTimePreset.all) count++;
    return count;
  }

  /// 抽屉顶部已选汇总计数（仅统计已勾选的具体条目总数）。
  int totalSelectedItemCount({required bool includeTime}) {
    var total =
        bookIds.length + txTypes.length + accountIds.length + actorNames.length;
    if (includeTime && timePreset != FilterTimePreset.all) {
      total += 1;
    }
    return onlyPending ? total + 1 : total;
  }

  TreazureFilterSelection copyWith({
    Set<String>? bookIds,
    Set<int>? txTypes,
    Set<String>? accountIds,
    Set<String>? actorNames,
    FilterTimePreset? timePreset,
    DateTimeRange? customRange,
    bool clearCustomRange = false,
    bool? onlyPending,
  }) {
    return TreazureFilterSelection(
      onlyPending: onlyPending ?? this.onlyPending,
      bookIds: bookIds ?? this.bookIds,
      txTypes: txTypes ?? this.txTypes,
      accountIds: accountIds ?? this.accountIds,
      actorNames: actorNames ?? this.actorNames,
      timePreset: timePreset ?? this.timePreset,
      customRange: clearCustomRange ? null : (customRange ?? this.customRange),
    );
  }

  static bool _sameSet<T>(Set<T> a, Set<T> b) =>
      a.length == b.length && a.containsAll(b);
}

enum _FilterDimension { books, types, accounts, actors, time }

/// 打开贴底共用筛选抽屉。
///
/// 返回 `null` 表示用户关闭/取消，调用方不应更改页面筛选状态；
/// 仅当用户点击「查看结果」时返回确认后的 [TreazureFilterSelection]。
Future<TreazureFilterSelection?> showTreazureFilterDrawer({
  required BuildContext context,
  required TreazureController controller,
  required TreazureFilterSelection initialSelection,
  required TreazureFilterSelection resetSelection,
  required bool showTimeFilter,
  required bool includeTransferType,
  required List<FilterAccountOption> initialAccounts,
  required List<String> initialActors,
}) {
  return showTreazureModalSheet<TreazureFilterSelection>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    builder: (sheetCtx) => _TreazureFilterDrawerSheet(
      controller: controller,
      initialSelection: initialSelection,
      resetSelection: resetSelection,
      showTimeFilter: showTimeFilter,
      includeTransferType: includeTransferType,
      initialAccounts: initialAccounts,
      initialActors: initialActors,
    ),
  );
}

class _TreazureFilterDrawerSheet extends StatefulWidget {
  const _TreazureFilterDrawerSheet({
    required this.controller,
    required this.initialSelection,
    required this.resetSelection,
    required this.showTimeFilter,
    required this.includeTransferType,
    required this.initialAccounts,
    required this.initialActors,
  });

  final TreazureController controller;
  final TreazureFilterSelection initialSelection;
  final TreazureFilterSelection resetSelection;
  final bool showTimeFilter;
  final bool includeTransferType;
  final List<FilterAccountOption> initialAccounts;
  final List<String> initialActors;

  @override
  State<_TreazureFilterDrawerSheet> createState() =>
      _TreazureFilterDrawerSheetState();
}

class _TreazureFilterDrawerSheetState
    extends State<_TreazureFilterDrawerSheet> {
  late bool _onlyPending;
  late Set<String> _bookIds;
  late Set<int> _txTypes;
  late Set<String> _accountIds;
  late Set<String> _actorNames;
  late FilterTimePreset _timePreset;
  DateTimeRange? _customRange;

  late final int _initialSessionId;
  late List<FilterAccountOption> _availableAccounts;
  late List<String> _availableActors;
  bool _loadingOptions = false;
  String? _loadWarning;
  int _optionsRequestSeq = 0;

  // 当前正在编辑的维度（null 表示主汇总列表）
  _FilterDimension? _editingDimension;
  // 子维度编辑过程中的临时勾选态（点击「确认」才写入草稿汇总）
  Set<String> _stagedStringSet = <String>{};
  Set<int> _stagedIntSet = <int>{};
  FilterTimePreset _stagedTimePreset = FilterTimePreset.all;
  DateTimeRange? _stagedCustomRange;

  @override
  void initState() {
    super.initState();
    _initialSessionId = widget.controller.workspaceSessionId;
    _onlyPending = widget.initialSelection.onlyPending;
    _bookIds = Set<String>.from(widget.initialSelection.bookIds);
    _txTypes = Set<int>.from(widget.initialSelection.txTypes);
    _accountIds = Set<String>.from(widget.initialSelection.accountIds);
    _actorNames = Set<String>.from(widget.initialSelection.actorNames);
    _timePreset = widget.initialSelection.timePreset;
    _customRange = widget.initialSelection.customRange;
    _availableAccounts = List<FilterAccountOption>.from(widget.initialAccounts);
    _availableActors = List<String>.from(widget.initialActors);
  }

  TreazureFilterSelection _currentDraft() => TreazureFilterSelection(
    onlyPending: _onlyPending,
    bookIds: Set<String>.unmodifiable(_bookIds),
    txTypes: Set<int>.unmodifiable(_txTypes),
    accountIds: Set<String>.unmodifiable(_accountIds),
    actorNames: Set<String>.unmodifiable(_actorNames),
    timePreset: _timePreset,
    customRange: _customRange,
  );

  void _openDimension(_FilterDimension dim) {
    setState(() {
      _editingDimension = dim;
      switch (dim) {
        case _FilterDimension.books:
          _stagedStringSet = Set<String>.from(_bookIds);
        case _FilterDimension.types:
          _stagedIntSet = Set<int>.from(_txTypes);
        case _FilterDimension.accounts:
          _stagedStringSet = Set<String>.from(_accountIds);
        case _FilterDimension.actors:
          _stagedStringSet = Set<String>.from(_actorNames);
        case _FilterDimension.time:
          _stagedTimePreset = _timePreset;
          _stagedCustomRange = _customRange;
      }
    });
  }

  Future<void> _confirmDimension() async {
    final dim = _editingDimension;
    if (dim == null) return;

    if (dim == _FilterDimension.books) {
      final nextBooks = Set<String>.from(_stagedStringSet);
      setState(() {
        _bookIds = nextBooks;
        _editingDimension = null;
        _loadingOptions = true;
        _loadWarning = null;
      });
      await _reloadOptionsForBooks(nextBooks);
      return;
    }

    setState(() {
      switch (dim) {
        case _FilterDimension.types:
          _txTypes = Set<int>.from(_stagedIntSet);
        case _FilterDimension.accounts:
          _accountIds = Set<String>.from(_stagedStringSet);
        case _FilterDimension.actors:
          _actorNames = Set<String>.from(_stagedStringSet);
        case _FilterDimension.time:
          _timePreset = _stagedTimePreset;
          _customRange = _stagedTimePreset == FilterTimePreset.custom
              ? _stagedCustomRange
              : null;
        case _FilterDimension.books:
          break;
      }
      _editingDimension = null;
    });
  }

  Future<void> _reloadOptionsForBooks(Set<String> bookIds) async {
    final reqSeq = ++_optionsRequestSeq;
    final snapshot = await widget.controller.loadMultiBookFilterData(bookIds);
    if (!mounted) return;
    if (widget.controller.workspaceSessionId != _initialSessionId ||
        snapshot.abortedBySessionChange) {
      Navigator.of(context).pop();
      return;
    }
    if (reqSeq != _optionsRequestSeq) return;
    final validAccountIds = {for (final a in snapshot.accounts) a.accountId};
    final validActors = snapshot.actors.toSet();
    setState(() {
      _availableAccounts = snapshot.accounts;
      _availableActors = snapshot.actors;
      _accountIds.removeWhere((id) => !validAccountIds.contains(id));
      _actorNames.removeWhere((name) => !validActors.contains(name));
      _loadingOptions = false;
      if (snapshot.unavailableBookIds.isNotEmpty) {
        _loadWarning =
            '有 ${snapshot.unavailableBookIds.length} 本账本本地暂不可读，已仅汇总可用账本';
      } else {
        _loadWarning = null;
      }
    });
  }

  Future<void> _resetDraft() async {
    final r = widget.resetSelection;
    setState(() {
      _onlyPending = r.onlyPending;
      _bookIds = Set<String>.from(r.bookIds);
      _txTypes = Set<int>.from(r.txTypes);
      _accountIds = Set<String>.from(r.accountIds);
      _actorNames = Set<String>.from(r.actorNames);
      _timePreset = r.timePreset;
      _customRange = r.customRange;
      _editingDimension = null;
      _loadingOptions = true;
      _loadWarning = null;
    });
    await _reloadOptionsForBooks(_bookIds);
  }

  String _countSummary(int count, {required String emptyLabel}) {
    if (count <= 0) return emptyLabel;
    return '已选 $count 项';
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.82;
    final draft = _currentDraft();
    final totalSelected = draft.totalSelectedItemCount(
      includeTime: widget.showTimeFilter,
    );

    return Align(
      alignment: Alignment.bottomCenter,
      heightFactor: 1.0,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Container(
          key: const Key('treazure_filter_drawer_sheet'),
          width: double.infinity,
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(TreazureTheme.radiusXl),
            ),
            border: Border(
              top: BorderSide(color: t.ink, width: TreazureTheme.strokeRegular),
              left: BorderSide(
                color: t.ink,
                width: TreazureTheme.strokeRegular,
              ),
              right: BorderSide(
                color: t.ink,
                width: TreazureTheme.strokeRegular,
              ),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 顶部拖动把手
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: t.divider,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_editingDimension == null)
                    ..._buildSummaryView(context, t, totalSelected)
                  else
                    ..._buildDimensionEditor(context, t, _editingDimension!),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildSummaryView(
    BuildContext context,
    TreazureTheme t,
    int totalSelected,
  ) {
    return [
      Row(
        children: [
          Text('筛选账单', style: t.headlineSm),
          const SizedBox(width: 8),
          Container(
            key: const Key('filter_drawer_total_summary'),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: totalSelected > 0 ? t.butter : t.surfaceSunken,
              borderRadius: BorderRadius.circular(TreazureTheme.radiusPill),
              border: Border.all(
                color: t.ink,
                width: TreazureTheme.strokeHairline,
              ),
            ),
            child: Text(
              '已选 $totalSelected 项',
              style: t.labelSm.copyWith(
                color: totalSelected > 0 ? t.onAccentInk : t.inkSoft,
              ),
            ),
          ),
          const Spacer(),
          GestureDetector(
            key: const Key('filter_drawer_close_button'),
            onTap: () => Navigator.of(context).pop(),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: t.surfaceSunken,
                shape: BoxShape.circle,
                border: Border.all(
                  color: t.ink,
                  width: TreazureTheme.strokeHairline,
                ),
              ),
              child: Icon(Icons.close_rounded, size: 17, color: t.ink),
            ),
          ),
        ],
      ),
      if (_loadWarning != null) ...[
        const SizedBox(height: 8),
        Text(_loadWarning!, style: t.bodySm.copyWith(color: t.coralInk)),
      ],
      const SizedBox(height: 12),
      Flexible(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.showTimeFilter) ...[
                _SummaryRowTile(
                  key: const Key('filter_row_time'),
                  title: '时间',
                  summary: filterTimePresetLabel(_timePreset, _customRange),
                  highlighted: _timePreset != FilterTimePreset.all,
                  onTap: () => _openDimension(_FilterDimension.time),
                ),
                const SizedBox(height: 8),
              ],
              _SummaryRowTile(
                key: const Key('filter_row_books'),
                title: '记账本',
                summary: _countSummary(_bookIds.length, emptyLabel: '全部账本'),
                highlighted: _bookIds.isNotEmpty,
                onTap: () => _openDimension(_FilterDimension.books),
              ),
              const SizedBox(height: 8),
              _SummaryRowTile(
                key: const Key('filter_row_types'),
                title: '账单类型',
                summary: _countSummary(_txTypes.length, emptyLabel: '全部类型'),
                highlighted: _txTypes.isNotEmpty,
                onTap: () => _openDimension(_FilterDimension.types),
              ),
              const SizedBox(height: 8),
              _SummaryRowTile(
                key: const Key('filter_row_accounts'),
                title: '账户',
                summary: _loadingOptions
                    ? '加载中…'
                    : _countSummary(_accountIds.length, emptyLabel: '全部账户'),
                highlighted: _accountIds.isNotEmpty,
                onTap: _loadingOptions
                    ? null
                    : () => _openDimension(_FilterDimension.accounts),
              ),
              const SizedBox(height: 8),
              _SummaryRowTile(
                key: const Key('filter_row_actors'),
                title: '成员',
                summary: _loadingOptions
                    ? '加载中…'
                    : _countSummary(_actorNames.length, emptyLabel: '全部成员'),
                highlighted: _actorNames.isNotEmpty,
                onTap: _loadingOptions
                    ? null
                    : () => _openDimension(_FilterDimension.actors),
              ),
              if (widget.showTimeFilter &&
                  (_onlyPending ||
                      widget.controller.pendingTransactionCount > 0)) ...[
                const SizedBox(height: 8),
                _MultiSelectOptionTile(
                  key: const Key('filter_only_pending'),
                  label: '仅看待同步',
                  selected: _onlyPending,
                  onTap: () => setState(() => _onlyPending = !_onlyPending),
                ),
              ],
            ],
          ),
        ),
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(
            child: TactileButton(
              key: const Key('filter_drawer_reset_button'),
              label: '重置',
              variant: TactileButtonVariant.secondary,
              expanded: true,
              onPressed: _loadingOptions ? null : _resetDraft,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: TactileButton(
              key: const Key('filter_drawer_apply_button'),
              label: '查看结果',
              expanded: true,
              onPressed: _loadingOptions
                  ? null
                  : () {
                      if (widget.controller.workspaceSessionId !=
                          _initialSessionId) {
                        Navigator.of(context).pop();
                        return;
                      }
                      Navigator.of(context).pop(_currentDraft());
                    },
            ),
          ),
        ],
      ),
    ];
  }

  List<Widget> _buildDimensionEditor(
    BuildContext context,
    TreazureTheme t,
    _FilterDimension dim,
  ) {
    final title = switch (dim) {
      _FilterDimension.books => '选择记账本（可多选）',
      _FilterDimension.types => '选择账单类型（可多选）',
      _FilterDimension.accounts => '选择账户（可多选）',
      _FilterDimension.actors => '选择成员（可多选）',
      _FilterDimension.time => '选择时间范围',
    };

    final List<Widget> optionWidgets = switch (dim) {
      _FilterDimension.books => _buildBookOptions(t),
      _FilterDimension.types => _buildTypeOptions(t),
      _FilterDimension.accounts => _buildAccountOptions(t),
      _FilterDimension.actors => _buildActorOptions(t),
      _FilterDimension.time => _buildTimeOptions(context, t),
    };

    return [
      Row(
        children: [
          GestureDetector(
            key: const Key('filter_section_back_button'),
            onTap: () => setState(() => _editingDimension = null),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: t.surfaceSunken,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: t.ink,
                  width: TreazureTheme.strokeHairline,
                ),
              ),
              child: Icon(Icons.arrow_back_rounded, size: 17, color: t.ink),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(title, style: t.headlineSm)),
          if (dim != _FilterDimension.time)
            TextButton(
              key: const Key('filter_section_clear_button'),
              onPressed: () {
                setState(() {
                  if (dim == _FilterDimension.types) {
                    _stagedIntSet.clear();
                  } else {
                    _stagedStringSet.clear();
                  }
                });
              },
              child: const Text('清空'),
            ),
        ],
      ),
      const SizedBox(height: 10),
      Flexible(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: optionWidgets,
          ),
        ),
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(
            child: TactileButton(
              key: const Key('filter_section_cancel_button'),
              label: '返回',
              variant: TactileButtonVariant.secondary,
              expanded: true,
              onPressed: () => setState(() => _editingDimension = null),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: TactileButton(
              key: const Key('filter_section_confirm_button'),
              label: '确认',
              expanded: true,
              onPressed: _confirmDimension,
            ),
          ),
        ],
      ),
    ];
  }

  List<Widget> _buildBookOptions(TreazureTheme t) {
    final List<BookEntry> books = widget.controller.books;
    if (books.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text('暂无可用账本', style: t.bodyMd, textAlign: TextAlign.center),
        ),
      ];
    }
    return [
      for (var i = 0; i < books.length; i++) ...[
        if (i > 0) const SizedBox(height: 8),
        _MultiSelectOptionTile(
          key: Key('filter_opt_book_${books[i].bookId}'),
          label: books[i].displayName,
          subtitle: books[i].readOnly
              ? '${books[i].currency} · 只读副本'
              : books[i].currency,
          selected: _stagedStringSet.contains(books[i].bookId),
          onTap: () {
            setState(() {
              if (!_stagedStringSet.remove(books[i].bookId)) {
                _stagedStringSet.add(books[i].bookId);
              }
            });
          },
        ),
      ],
    ];
  }

  List<Widget> _buildTypeOptions(TreazureTheme t) {
    final types = <(int, String)>[
      (TxType.expense, '支出'),
      (TxType.income, '收入'),
      if (widget.includeTransferType) (TxType.transfer, '转账'),
      if (widget.showTimeFilter) (refundFilterType, '退款'),
    ];
    return [
      for (var i = 0; i < types.length; i++) ...[
        if (i > 0) const SizedBox(height: 8),
        _MultiSelectOptionTile(
          key: Key('filter_opt_type_${types[i].$1}'),
          label: types[i].$2,
          selected: _stagedIntSet.contains(types[i].$1),
          onTap: () {
            setState(() {
              if (!_stagedIntSet.remove(types[i].$1)) {
                _stagedIntSet.add(types[i].$1);
              }
            });
          },
        ),
      ],
    ];
  }

  List<Widget> _buildAccountOptions(TreazureTheme t) {
    if (_availableAccounts.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            '当前已选账本暂无账户',
            style: t.bodyMd,
            textAlign: TextAlign.center,
          ),
        ),
      ];
    }
    final multiBook = _bookIds.length > 1;
    return [
      for (var i = 0; i < _availableAccounts.length; i++) ...[
        if (i > 0) const SizedBox(height: 8),
        _MultiSelectOptionTile(
          key: Key('filter_opt_account_${_availableAccounts[i].accountId}'),
          label: _availableAccounts[i].accountName,
          subtitle: multiBook
              ? '${_availableAccounts[i].bookName} · ${_availableAccounts[i].currency}'
              : _availableAccounts[i].currency,
          selected: _stagedStringSet.contains(_availableAccounts[i].accountId),
          onTap: () {
            setState(() {
              final id = _availableAccounts[i].accountId;
              if (!_stagedStringSet.remove(id)) {
                _stagedStringSet.add(id);
              }
            });
          },
        ),
      ],
    ];
  }

  List<Widget> _buildActorOptions(TreazureTheme t) {
    if (_availableActors.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text('当前暂无成员记录', style: t.bodyMd, textAlign: TextAlign.center),
        ),
      ];
    }
    return [
      for (var i = 0; i < _availableActors.length; i++) ...[
        if (i > 0) const SizedBox(height: 8),
        _MultiSelectOptionTile(
          key: Key('filter_opt_actor_${_availableActors[i]}'),
          label: _availableActors[i],
          selected: _stagedStringSet.contains(_availableActors[i]),
          onTap: () {
            setState(() {
              final name = _availableActors[i];
              if (!_stagedStringSet.remove(name)) {
                _stagedStringSet.add(name);
              }
            });
          },
        ),
      ],
    ];
  }

  List<Widget> _buildTimeOptions(BuildContext context, TreazureTheme t) {
    final presets = <FilterTimePreset>[
      FilterTimePreset.all,
      FilterTimePreset.thisMonth,
      FilterTimePreset.last90Days,
      FilterTimePreset.thisYear,
      FilterTimePreset.custom,
    ];
    return [
      for (var i = 0; i < presets.length; i++) ...[
        if (i > 0) const SizedBox(height: 8),
        _MultiSelectOptionTile(
          key: Key('filter_opt_time_${presets[i].name}'),
          label: presets[i] == FilterTimePreset.custom
              ? '自定义范围'
              : filterTimePresetLabel(presets[i], null),
          subtitle:
              presets[i] == FilterTimePreset.custom &&
                  _stagedCustomRange != null
              ? formatFullYearDateRange(
                  _stagedCustomRange!.start,
                  _stagedCustomRange!.end,
                )
              : null,
          selected: _stagedTimePreset == presets[i],
          onTap: () async {
            if (presets[i] == FilterTimePreset.custom) {
              final now = DateTime.now();
              final picked = await showTreazureDateRangePicker(
                context,
                firstDate: DateTime(2000),
                lastDate: DateTime(now.year + 2, 12, 31),
                initialRange:
                    _stagedCustomRange ??
                    DateTimeRange(
                      start: DateTime(now.year, now.month, 1),
                      end: DateTime(now.year, now.month, now.day),
                    ),
              );
              if (picked != null && mounted) {
                setState(() {
                  _stagedTimePreset = FilterTimePreset.custom;
                  _stagedCustomRange = picked;
                });
              }
            } else {
              setState(() {
                _stagedTimePreset = presets[i];
              });
            }
          },
        ),
      ],
    ];
  }
}

class _SummaryRowTile extends StatelessWidget {
  const _SummaryRowTile({
    super.key,
    required this.title,
    required this.summary,
    required this.highlighted,
    required this.onTap,
  });

  final String title;
  final String summary;
  final bool highlighted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: t.surfaceSunken,
          borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
          border: Border.all(
            color: highlighted ? t.ink : t.divider,
            width: highlighted
                ? TreazureTheme.strokeRegular
                : TreazureTheme.strokeHairline,
          ),
        ),
        child: Row(
          children: [
            Text(title, style: t.labelLg),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                summary,
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.labelMd.copyWith(
                  color: highlighted ? t.mintInk : t.inkSoft,
                  fontWeight: highlighted ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 18, color: t.inkSoft),
          ],
        ),
      ),
    );
  }
}

class _MultiSelectOptionTile extends StatelessWidget {
  const _MultiSelectOptionTile({
    super.key,
    required this.label,
    this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: selected ? t.mint : t.surfaceSunken,
          borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
          border: Border.all(
            color: selected ? t.ink : t.divider,
            width: TreazureTheme.strokeRegular,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: selected
                        ? t.labelLg.copyWith(color: t.mintInk)
                        : t.bodyMd.copyWith(color: t.ink),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: t.bodySm.copyWith(
                        color: selected ? t.mintInk : t.inkSoft,
                      ),
                    ),
                ],
              ),
            ),
            Icon(
              selected
                  ? Icons.check_box_rounded
                  : Icons.check_box_outline_blank_rounded,
              size: 20,
              color: selected ? t.mintInk : t.inkSoft,
            ),
          ],
        ),
      ),
    );
  }
}
