/// P0-3 搜索与筛选页：探头罗小黑搜索框 + 横向筛选胶囊 + 奶油黄统计条 + 流水列表。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/money.dart';
import '../../domain/sync/app_terminology.dart';
import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';
import '../widgets/luo_xiaohei_assets.dart';
import '../widgets/money_widgets.dart';
import '../widgets/tactile_components.dart';
import 'transaction_detail_page.dart';

enum _SearchPeriod { thisMonth, last90Days, thisYear, all }

class SearchFilterPage extends StatefulWidget {
  const SearchFilterPage({
    super.key,
    required this.controller,
    this.initialCategoryId,
    this.initialAccountId,
    this.initialTxType,
  });

  final TreazureController controller;
  final String? initialCategoryId;
  final String? initialAccountId;
  final int? initialTxType;

  @override
  State<SearchFilterPage> createState() => _SearchFilterPageState();
}

class _SearchFilterCache {
  const _SearchFilterCache({
    required this.dataVersion,
    required this.bookId,
    required this.query,
    required this.period,
    required this.txType,
    required this.accountId,
    required this.categoryId,
    required this.actorName,
    required this.onlyPending,
    required this.results,
    required this.expenseByCur,
    required this.incomeByCur,
  });

  final int dataVersion;
  final String? bookId;
  final String query;
  final _SearchPeriod period;
  final int? txType;
  final String? accountId;
  final String? categoryId;
  final String? actorName;
  final bool onlyPending;
  final List<TransactionViewItem> results;
  final Map<String, int> expenseByCur;
  final Map<String, int> incomeByCur;
}

class _SearchFilterPageState extends State<SearchFilterPage> {
  final _searchCtrl = TextEditingController();
  _SearchPeriod _period = _SearchPeriod.all;
  int? _txType;
  String? _accountId;
  String? _categoryId;
  String? _actorName;
  bool _onlyPending = false;
  _SearchFilterCache? _cache;

  @override
  void initState() {
    super.initState();
    _txType = widget.initialTxType;
    _accountId = widget.initialAccountId;
    _categoryId = widget.initialCategoryId;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  (DateTime?, DateTime?) _dateRange() {
    final now = DateTime.now();
    switch (_period) {
      case _SearchPeriod.thisMonth:
        return (DateTime(now.year, now.month, 1), now);
      case _SearchPeriod.last90Days:
        return (now.subtract(const Duration(days: 90)), now);
      case _SearchPeriod.thisYear:
        return (DateTime(now.year, 1, 1), now);
      case _SearchPeriod.all:
        return (null, null);
    }
  }

  String _periodLabel(_SearchPeriod p) => switch (p) {
    _SearchPeriod.thisMonth => '本月',
    _SearchPeriod.last90Days => '近 90 天',
    _SearchPeriod.thisYear => '今年',
    _SearchPeriod.all => '全部时间',
  };

  _SearchFilterCache _resolveResults(TreazureController c) {
    final q = _searchCtrl.text;
    final existing = _cache;
    if (existing != null &&
        existing.dataVersion == c.dataVersion &&
        existing.bookId == c.activeBookId &&
        existing.query == q &&
        existing.period == _period &&
        existing.txType == _txType &&
        existing.accountId == _accountId &&
        existing.categoryId == _categoryId &&
        existing.actorName == _actorName &&
        existing.onlyPending == _onlyPending) {
      return existing;
    }

    final (startDate, endDate) = _dateRange();
    final results = c.buildTransactionViews(
      filterTxType: _txType,
      filterActorName: _actorName,
      searchQuery: q,
      startDate: startDate,
      endDate: endDate,
      accountId: _accountId,
      categoryId: _categoryId,
      onlyPending: _onlyPending,
    );

    final expenseByCur = <String, int>{};
    final incomeByCur = <String, int>{};
    for (final item in results) {
      if (item.row.txType == TxType.expense) {
        expenseByCur[item.accountCurrency] =
            (expenseByCur[item.accountCurrency] ?? 0) + item.row.amount;
      } else if (item.row.txType == TxType.income) {
        incomeByCur[item.accountCurrency] =
            (incomeByCur[item.accountCurrency] ?? 0) + item.row.amount;
      }
    }

    return _cache = _SearchFilterCache(
      dataVersion: c.dataVersion,
      bookId: c.activeBookId,
      query: q,
      period: _period,
      txType: _txType,
      accountId: _accountId,
      categoryId: _categoryId,
      actorName: _actorName,
      onlyPending: _onlyPending,
      results: List<TransactionViewItem>.unmodifiable(results),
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
        final cache = _resolveResults(c);
        final results = cache.results;
        final expenseByCur = cache.expenseByCur;
        final incomeByCur = cache.incomeByCur;
        final pendingTotal = c.pendingTransactionCount;
        final actors = c.activeActors;
        final selectedAccName = c.accountById(_accountId)?.name ?? '全部账户';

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
                        // 顶栏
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
                            Text('搜索与筛选', style: t.headlineMd),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // 探头罗小黑 + 搜索框
                        Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.topCenter,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 40),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: t.surface,
                                  borderRadius: BorderRadius.circular(16),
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
                        const SizedBox(height: 14),

                        // 横向筛选胶囊条
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _FilterPill(
                                label: '${_periodLabel(_period)} ▾',
                                selected: _period != _SearchPeriod.all,
                                selectedBg: t.butter,
                                onTap: () {
                                  final idx = (_period.index + 1) %
                                      _SearchPeriod.values.length;
                                  setState(
                                    () => _period = _SearchPeriod.values[idx],
                                  );
                                },
                              ),
                              const SizedBox(width: 8),
                              _FilterPill(
                                label: _txType == null
                                    ? '全部类型 ▾'
                                    : '${txTypeLabel(_txType!)} ▾',
                                selected: _txType != null,
                                selectedBg: t.mint,
                                onTap: () {
                                  setState(() {
                                    _txType = switch (_txType) {
                                      null => TxType.expense,
                                      TxType.expense => TxType.income,
                                      TxType.income => TxType.transfer,
                                      _ => null,
                                    };
                                  });
                                },
                              ),
                              const SizedBox(width: 8),
                              _FilterPill(
                                label: '$selectedAccName ▾',
                                selected: _accountId != null,
                                selectedBg: t.lavenderSoft,
                                onTap: () => _pickAccount(c),
                              ),
                              if (actors.length > 1) ...[
                                const SizedBox(width: 8),
                                _FilterPill(
                                  label: _actorName ?? '全部成员 ▾',
                                  selected: _actorName != null,
                                  selectedBg: t.lavenderSoft,
                                  onTap: () {
                                    if (_actorName == null) {
                                      setState(
                                        () => _actorName = actors.first,
                                      );
                                    } else {
                                      final idx = actors.indexOf(_actorName!);
                                      setState(() {
                                        _actorName = idx + 1 < actors.length
                                            ? actors[idx + 1]
                                            : null;
                                      });
                                    }
                                  },
                                ),
                              ],
                              if (pendingTotal > 0) ...[
                                const SizedBox(width: 8),
                                _FilterPill(
                                  label: '待同步 ($pendingTotal)',
                                  selected: _onlyPending,
                                  selectedBg: t.coralSoft,
                                  onTap: () => setState(
                                    () => _onlyPending = !_onlyPending,
                                  ),
                                ),
                              ],
                              if (_categoryId != null) ...[
                                const SizedBox(width: 8),
                                _FilterPill(
                                  label: '清除分类筛选 ✕',
                                  selected: true,
                                  selectedBg: t.butter,
                                  onTap: () =>
                                      setState(() => _categoryId = null),
                                ),
                              ],
                            ],
                          ),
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
                          ),
                          child: Row(
                            children: [
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 160),
                                child: Text(
                                  '共找到 ${results.length} 笔账单',
                                  key: ValueKey('cnt_${results.length}'),
                                  style: t.labelLg.copyWith(
                                    color: t.onAccentInk,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              if (expenseByCur.isNotEmpty)
                                Flexible(
                                  child: Text(
                                    '支出 ${expenseByCur.entries.map((e) => formatMoney(e.value, currency: e.key)).join(" · ")}',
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
                                    '收入 ${incomeByCur.entries.map((e) => formatMoney(e.value, currency: e.key)).join(" · ")}',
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
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                ),
                if (results.isEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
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
                      itemCount: results.length,
                      itemBuilder: (context, i) {
                        final item = results[i];
                        return RepaintBoundary(
                          child: TreazureCardSlice(
                            isFirst: i == 0,
                            isLast: i == results.length - 1,
                            dividerThickness: 1.2,
                            child: _SearchResultRow(
                              item: item,
                              masked: c.privacyMasked,
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => TransactionDetailPage(
                                    controller: c,
                                    transactionId: item.row.id,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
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

  Future<void> _pickAccount(TreazureController c) async {
    final accs = c.activeAccounts;
    final picked = await showTreazureModalSheet<String?>(
      context: context,
      builder: (ctx) {
        final t = TreazureTheme.of(ctx);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: TactileCard(
              radius: TreazureTheme.radiusXl,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('选择筛选账户', style: t.headlineMd),
                  const SizedBox(height: 8),
                  ListTile(
                    title: const Text('全部账户'),
                    trailing: _accountId == null
                        ? const Icon(Icons.check_rounded)
                        : null,
                    onTap: () => Navigator.of(ctx).pop('__ALL__'),
                  ),
                  for (final a in accs)
                    ListTile(
                      title: Text('${a.name} (${a.currency})'),
                      trailing: _accountId == a.id
                          ? const Icon(Icons.check_rounded)
                          : null,
                      onTap: () => Navigator.of(ctx).pop(a.id),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (picked == null || !mounted) return;
    setState(() => _accountId = picked == '__ALL__' ? null : picked);
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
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
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? selectedBg : t.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: t.ink,
            width: TreazureTheme.strokeRegular,
          ),
          boxShadow: selected ? t.hardSm : const [],
        ),
        child: Text(
          label,
          style: t.labelMd.copyWith(
            color: selected ? t.onAccentInk : t.ink,
          ),
        ),
      ),
    );
  }
}

class _SearchResultRow extends StatelessWidget {
  const _SearchResultRow({
    required this.item,
    required this.masked,
    required this.onTap,
  });

  final TransactionViewItem item;
  final bool masked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final row = item.row;
    final isExpense = row.txType == TxType.expense;
    final isIncome = row.txType == TxType.income;
    final isTransfer = row.txType == TxType.transfer;
    final candy = isTransfer
        ? t.lavenderSoft
        : categoryCandyColor(item.categoryColorHex, item.categoryIcon);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            TreazureHeroIcon(
              tag: 'tx_icon_${row.id}',
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: candy,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: t.ink,
                    width: TreazureTheme.strokeRegular,
                  ),
                ),
                child: Icon(
                  isTransfer
                      ? Icons.swap_horiz_rounded
                      : categoryIconData(item.categoryIcon ?? 'category'),
                  size: 19,
                  color: t.onAccentInk,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    row.note?.trim().isNotEmpty == true
                        ? row.note!.trim()
                        : (item.categoryName ?? '未分类'),
                    style: t.labelLg,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${formatMonthDayTime(row.occurredAtMs, tzOffsetMin: row.tzOffsetMin)} · ${item.accountName}${row.syncStatus == SyncStatus.pending ? ' · 待同步' : ''}',
                    style: t.bodySm,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            masked
                ? Text('****', style: t.amountMd)
                : MoneyText(
                    minorUnits: isExpense ? -row.amount : row.amount,
                    currency: item.accountCurrency,
                    size: MoneySize.md,
                    signed: isIncome,
                    color: isIncome ? t.income : t.ink,
                  ),
          ],
        ),
      ),
    );
  }
}
