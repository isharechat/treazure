/// 账单流水主页（核心-1 / v1-01 / v1-15 / v1-21 / v1-22）。
///
/// 覆盖：
/// - 顶栏：罗小黑切账本胶囊 + 嘿咻同步状态胶囊 + 搜索圆钮
/// - 签名罗小黑黑猫耳朵月度 Hero 卡（< 月份 >、结余胶囊、喝咖啡罗小黑、月度预算进度条）
/// - 弱网退避倒计时 / 冲突常驻横幅 / 无法同步横幅 / 只读副本定格态
/// - 按本地日期分组的流水卡片（当日收支小计、糖果色圆图标、小票徽标、归属成员与同步角标）
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/money.dart';
import '../../domain/sync/pause_reason.dart';
import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';
import '../widgets/luo_xiaohei_assets.dart';
import '../widgets/money_widgets.dart';
import '../widgets/tactile_components.dart';
import '../widgets/treazure_plugins.dart';
import 'book_members_page.dart';
import 'books_management_page.dart';
import 'conflicts_page.dart';
import 'rejected_rows_page.dart';
import 'search_filter_page.dart';
import 'transaction_detail_page.dart';
import 'transaction_editor_page.dart';

class LedgerHomePage extends StatefulWidget {
  const LedgerHomePage({
    super.key,
    required this.controller,
    required this.onOpenSyncTab,
  });

  final TreazureController controller;
  final VoidCallback onOpenSyncTab;

  @override
  State<LedgerHomePage> createState() => _LedgerHomePageState();
}

class _LedgerDayGroup {
  const _LedgerDayGroup({
    required this.dateKey,
    required this.headerLabel,
    required this.items,
    required this.dayExpense,
    required this.dayIncome,
  });

  final String dateKey;
  final String headerLabel;
  final List<TransactionViewItem> items;
  final Map<String, int> dayExpense;
  final Map<String, int> dayIncome;
}

sealed class _LedgerListEntry {
  const _LedgerListEntry();
}

final class _DayCardEntry extends _LedgerListEntry {
  const _DayCardEntry(this.group);

  final _LedgerDayGroup group;
}

final class _DayHeaderEntry extends _LedgerListEntry {
  const _DayHeaderEntry(this.group);

  final _LedgerDayGroup group;
}

final class _VirtualTxRowEntry extends _LedgerListEntry {
  const _VirtualTxRowEntry({
    required this.item,
    required this.isFirst,
    required this.isLast,
  });

  final TransactionViewItem item;
  final bool isFirst;
  final bool isLast;
}

class _LedgerMonthCache {
  const _LedgerMonthCache({
    required this.dataVersion,
    required this.bookId,
    required this.year,
    required this.month,
    required this.expenseByCur,
    required this.incomeByCur,
    required this.otherCurrencies,
    required this.entries,
  });

  final int dataVersion;
  final String? bookId;
  final int year;
  final int month;
  final Map<String, int> expenseByCur;
  final Map<String, int> incomeByCur;
  final List<String> otherCurrencies;
  final List<_LedgerListEntry> entries;
}

class _LedgerHomePageState extends State<LedgerHomePage> {
  static const int _virtualizeDayThreshold = 20;

  late DateTime _selectedMonth;
  int _monthDirection = 1;
  _LedgerMonthCache? _monthCache;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonth = DateTime(now.year, now.month);
  }

  void _stepMonth(int delta) {
    setState(() {
      _monthDirection = delta >= 0 ? 1 : -1;
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + delta,
      );
    });
  }

  _LedgerMonthCache _resolveMonthCache(
    TreazureController c,
    String? bookId,
    String bookCurrency,
  ) {
    final existing = _monthCache;
    if (existing != null &&
        existing.dataVersion == c.dataVersion &&
        existing.bookId == bookId &&
        existing.year == _selectedMonth.year &&
        existing.month == _selectedMonth.month) {
      return existing;
    }

    final views = c.transactionViewsForMonth(
      _selectedMonth.year,
      _selectedMonth.month,
    );

    final expenseByCur = <String, int>{};
    final incomeByCur = <String, int>{};
    final grouped = <String, List<TransactionViewItem>>{};

    for (final v in views) {
      if (v.row.txType == TxType.expense) {
        expenseByCur[v.accountCurrency] =
            (expenseByCur[v.accountCurrency] ?? 0) + v.row.amount;
      } else if (v.row.txType == TxType.income) {
        incomeByCur[v.accountCurrency] =
            (incomeByCur[v.accountCurrency] ?? 0) + v.row.amount;
      }
      final key = v.localDate.isNotEmpty
          ? v.localDate
          : localDateKey(v.row.occurredAtMs, v.row.tzOffsetMin);
      grouped.putIfAbsent(key, () => []).add(v);
    }

    final otherCurrencies = <String>{
      ...expenseByCur.keys,
      ...incomeByCur.keys,
    }..remove(bookCurrency);

    final entries = <_LedgerListEntry>[];
    for (final entry in grouped.entries) {
      final dayExpense = <String, int>{};
      final dayIncome = <String, int>{};
      for (final item in entry.value) {
        if (item.row.txType == TxType.expense) {
          dayExpense[item.accountCurrency] =
              (dayExpense[item.accountCurrency] ?? 0) + item.row.amount;
        } else if (item.row.txType == TxType.income) {
          dayIncome[item.accountCurrency] =
              (dayIncome[item.accountCurrency] ?? 0) + item.row.amount;
        }
      }
      final group = _LedgerDayGroup(
        dateKey: entry.key,
        headerLabel: formatDayHeaderWithWeekday(entry.key),
        items: List<TransactionViewItem>.unmodifiable(entry.value),
        dayExpense: Map<String, int>.unmodifiable(dayExpense),
        dayIncome: Map<String, int>.unmodifiable(dayIncome),
      );
      if (group.items.length <= _virtualizeDayThreshold) {
        entries.add(_DayCardEntry(group));
      } else {
        entries.add(_DayHeaderEntry(group));
        for (var i = 0; i < group.items.length; i++) {
          entries.add(
            _VirtualTxRowEntry(
              item: group.items[i],
              isFirst: i == 0,
              isLast: i == group.items.length - 1,
            ),
          );
        }
      }
    }

    return _monthCache = _LedgerMonthCache(
      dataVersion: c.dataVersion,
      bookId: bookId,
      year: _selectedMonth.year,
      month: _selectedMonth.month,
      expenseByCur: Map<String, int>.unmodifiable(expenseByCur),
      incomeByCur: Map<String, int>.unmodifiable(incomeByCur),
      otherCurrencies: otherCurrencies.toList(growable: false),
      entries: List<_LedgerListEntry>.unmodifiable(entries),
    );
  }

  Future<void> _openBudgetDialog(
    BuildContext context,
    String bookId,
    String currency,
    int? currentBudget,
  ) async {
    final ctrl = TextEditingController(
      text: currentBudget == null
          ? ''
          : minorUnitsToEditableString(currentBudget, currency: currency),
    );
    String? err;
    await showTreazureDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final t = TreazureTheme.of(ctx);
          return AlertDialog(
            backgroundColor: t.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(TreazureTheme.radiusXl),
              side: BorderSide(color: t.ink, width: TreazureTheme.strokeRegular),
            ),
            title: Text('设置月度预算', style: t.headlineMd),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '为当前账本设置本月支出参考预算（${currencySpecOf(currency).code}），用于顶部进度条展示。',
                  style: t.bodySm,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: '月度预算金额（留空即清除）',
                    prefixText: '${currencySpecOf(currency).symbol} ',
                  ),
                ),
                if (err != null) ...[
                  const SizedBox(height: 8),
                  Text(err!, style: t.bodySm.copyWith(color: t.coralInk)),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('取消'),
              ),
              TactileButton(
                label: '保存预算',
                compact: true,
                onPressed: () async {
                  final raw = ctrl.text.trim();
                  if (raw.isEmpty) {
                    await widget.controller.setMonthlyBudget(bookId, null);
                    if (ctx.mounted) Navigator.of(ctx).pop();
                    return;
                  }
                  final parsed = parseMinorUnitsInput(raw, currency: currency);
                  if (parsed == null || parsed <= 0 || parsed > kMaxAmount) {
                    setModalState(() => err = '请输入有效预算金额');
                    return;
                  }
                  await widget.controller.setMonthlyBudget(bookId, parsed);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final entry = c.activeBookEntry;
        final book = c.currentBook;
        final syncState = c.currentSyncState;
        final readOnly = c.isReadOnlyBook;

    if (book == null && entry == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(TreazureTheme.spaceLg),
          child: TactileCard(
            radius: TreazureTheme.radiusXl,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const LuoIllustration(
                  asset: LuoAsset.ledgerStackLuoXiaohei,
                  width: 140,
                  height: 96,
                ),
                const SizedBox(height: 12),
                Text('还没有打开的账本', style: t.headlineMd),
                const SizedBox(height: 6),
                Text(
                  '新建一本个人或家庭账本，离线也能立刻记账',
                  style: t.bodySm,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                TactileButton(
                  key: const Key('empty_create_book_button'),
                  label: '创建或加入账本',
                  expanded: true,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => BooksManagementPage(controller: c),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final bookId = book?.id ?? entry!.bookId;
    final bookName = book?.name ?? entry?.displayName ?? '当前账本';
    final bookCurrency = book?.currency ?? 'CNY';
    final isShared = (entry?.memberCount ?? 1) > 1;
    final cache = _resolveMonthCache(c, bookId, bookCurrency);

    final monthExpense = cache.expenseByCur[bookCurrency] ?? 0;
    final monthIncome = cache.incomeByCur[bookCurrency] ?? 0;
    final monthNet = monthIncome - monthExpense;
    final otherCurrencies = cache.otherCurrencies;

    final budget = c.monthlyBudgetFor(bookId);
    final remainingPct = (budget != null && budget > 0)
        ? integerPercent((budget - monthExpense).clamp(0, budget), budget)
        : null;

    final pendingCount = c.pendingTransactionCount;
    final monthKey =
        '${_selectedMonth.year}_${_selectedMonth.month}_${c.privacyMasked}';

    return TreazureRefreshBox(
      enabled: !readOnly && !c.isGuest,
      onRefresh: () async {
        await c.syncNow();
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: ClampingScrollPhysics(),
        ),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. 顶部账本切换 + 嘿咻同步状态胶囊 + 搜索圆钮
                  Row(
                    children: [
                      Flexible(
                        child: TactileCard(
                          key: const Key('ledger_book_switcher'),
                          radius: TreazureTheme.radiusPill,
                          padding: const EdgeInsets.fromLTRB(8, 5, 12, 5),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  BooksManagementPage(controller: c),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const LuoIllustration(
                                asset: LuoAsset.luoXiaoheiSit,
                                width: 26,
                                height: 26,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  '$bookName · $bookCurrency ▾',
                                  style: t.labelLg,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (isShared) ...[
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => BookMembersPage(controller: c),
                            ),
                          ),
                          child: StatusPill(
                            label: '${entry?.memberCount ?? 1}人',
                            accentColor: t.lavenderSoft,
                            icon: Icons.people_outline,
                            readOnly: readOnly,
                          ),
                        ),
                      ],
                      const Spacer(),
                      _SyncHeaderPill(
                        readOnly: readOnly,
                        isGuest: c.isGuest,
                        pendingCount: pendingCount,
                        pauseReason: syncState?.pauseReason,
                        onTap: widget.onOpenSyncTab,
                      ),
                      const SizedBox(width: 8),
                      TactileCard(
                        key: const Key('ledger_search_button'),
                        radius: TreazureTheme.radiusPill,
                        padding: const EdgeInsets.all(8),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => SearchFilterPage(controller: c),
                          ),
                        ),
                        child: Icon(Icons.search_rounded, size: 20, color: t.ink),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // 弱网退避 / 软校准状态条
                  _buildSyncStrip(
                    context,
                    pendingCount: pendingCount,
                    readOnly: readOnly,
                    syncState: syncState,
                  ),

                  // 待确认冲突常驻横幅（v1-01 / v1-11）
                  if (c.openConflicts.isNotEmpty)
                    StickyBanner(
                      title: '有 ${c.openConflicts.length} 笔账单有两个版本，需要你确认合并',
                      subtitle: '其余正常账单和日常记账不受影响，点此并排查看双方修改。',
                      accentColor: t.butter,
                      icon: Icons.compare_arrows_rounded,
                      actionLabel: '查看待处理冲突',
                      onAction: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ConflictsPage(controller: c),
                        ),
                      ),
                    ),

                  // 无法同步记录常驻横幅（v1-19）
                  if (c.totalRejectedCount > 0)
                    StickyBanner(
                      title: '有 ${c.totalRejectedCount} 条记录暂时无法上传，需要修正',
                      subtitle: '不会阻塞其余正常账单同步，点此一键定位并修正。',
                      accentColor: t.coralSoft,
                      icon: Icons.build_circle_outlined,
                      actionLabel: '去定位修正',
                      onAction: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => RejectedRowsPage(controller: c),
                        ),
                      ),
                    ),

                  // 2. 签名罗小黑黑猫耳朵月度 Hero 卡
                  CatEarHeroCard(
                    readOnly: readOnly,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 顶行：< 月份 > + 小罗小黑 & 结余胶囊
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: readOnly
                                    ? t.readOnlyInk.withValues(alpha: 0.14)
                                    : const Color(0xFFFFF8C8).withValues(
                                        alpha: 0.12,
                                      ),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: readOnly
                                      ? t.readOnlyInk.withValues(alpha: 0.4)
                                      : const Color(0xFFCEC89B).withValues(
                                          alpha: 0.4,
                                        ),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  GestureDetector(
                                    key: const Key('hero_prev_month'),
                                    onTap: () => _stepMonth(-1),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                      ),
                                      child: Text(
                                        '<',
                                        style: t.labelMd.copyWith(
                                          color: readOnly
                                              ? t.readOnlyInk
                                              : const Color(0xFFFFDEA2),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    child: TreazureDirectionalSwitcher(
                                      direction: _monthDirection,
                                      duration: const Duration(
                                        milliseconds: 160,
                                      ),
                                      child: Text(
                                        '${_selectedMonth.year}年${_selectedMonth.month}月',
                                        key: ValueKey(
                                          'hero_m_${_selectedMonth.year}_${_selectedMonth.month}',
                                        ),
                                        style: t.labelMd.copyWith(
                                          color: readOnly
                                              ? t.readOnlyInk
                                              : const Color(0xFFFFFFFF),
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  GestureDetector(
                                    key: const Key('hero_next_month'),
                                    onTap: () => _stepMonth(1),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                      ),
                                      child: Text(
                                        '>',
                                        style: t.labelMd.copyWith(
                                          color: readOnly
                                              ? t.readOnlyInk
                                              : const Color(0xFFFFDEA2),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  const LuoIllustration(
                                    asset: LuoAsset.luoXiaoheiSit,
                                    width: 26,
                                    height: 26,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: readOnly
                                            ? t.readOnlySurface
                                            : t.mint,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        border: Border.all(
                                          color: readOnly
                                              ? t.readOnlyInk
                                              : t.ink,
                                        ),
                                      ),
                                      child: TreazureDirectionalSwitcher(
                                        direction: _monthDirection,
                                        duration: const Duration(
                                          milliseconds: 160,
                                        ),
                                        child: c.privacyMasked
                                            ? Text(
                                                '结余 ****',
                                                key: const ValueKey(
                                                  'net_masked',
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: t.labelMd.copyWith(
                                                  color: readOnly
                                                      ? t.readOnlyInk
                                                      : t.onAccentInk,
                                                ),
                                              )
                                            : Text(
                                                '结余 ${formatMoney(monthNet, currency: bookCurrency, signed: true)}',
                                                key: ValueKey('net_$monthKey'),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: t.labelMd.copyWith(
                                                  color: readOnly
                                                      ? t.readOnlyInk
                                                      : t.onAccentInk,
                                                  fontFeatures: const [
                                                    FontFeature.tabularFigures(),
                                                  ],
                                                ),
                                              ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // 主指标：本月支出 + 喝咖啡罗小黑（严格并排不遮挡数字）
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    readOnly ? '副本定格本月支出' : '本月支出',
                                    style: t.labelMd.copyWith(
                                      color: readOnly
                                          ? t.readOnlyInk
                                          : const Color(0xFFFFF8C8),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  TreazureDirectionalSwitcher(
                                    direction: _monthDirection,
                                    alignment: Alignment.centerLeft,
                                    duration: const Duration(milliseconds: 160),
                                    child: c.privacyMasked
                                        ? Text(
                                            '****',
                                            key: const ValueKey('exp_masked'),
                                            style: t.amountXl.copyWith(
                                              color: readOnly
                                                  ? t.readOnlyInk
                                                  : Colors.white,
                                            ),
                                          )
                                        : MoneyText(
                                            key: ValueKey('exp_$monthKey'),
                                            minorUnits: monthExpense,
                                            currency: bookCurrency,
                                            size: MoneySize.xl,
                                            color: readOnly
                                                ? t.readOnlyInk
                                                : Colors.white,
                                          ),
                                  ),
                                  if (otherCurrencies.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: [
                                        for (final cur in otherCurrencies)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.white.withValues(
                                                alpha: 0.12,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              c.privacyMasked
                                                  ? '$cur ****'
                                                  : '支 ${formatMoney(cache.expenseByCur[cur] ?? 0, currency: cur)} · 收 ${formatMoney(cache.incomeByCur[cur] ?? 0, currency: cur)}',
                                              style: t.labelSm.copyWith(
                                                color: const Color(0xFFFFF8C8),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            const LuoIllustration(
                              asset: LuoAsset.luoXiaoheiCoffee,
                              width: 86,
                              height: 86,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // 底部：本月收入 + 预算进度条
                        Container(
                          padding: const EdgeInsets.only(top: 12),
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(
                                color: (readOnly
                                        ? t.readOnlyInk
                                        : const Color(0xFFCEC89B))
                                    .withValues(alpha: 0.25),
                              ),
                            ),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      c.privacyMasked
                                          ? '本月收入 ****'
                                          : '本月收入 ${formatMoney(monthIncome, currency: bookCurrency)}',
                                      style: t.labelMd.copyWith(
                                        color: readOnly
                                            ? t.readOnlyInk
                                            : const Color(0xFFA3E496),
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: readOnly
                                        ? null
                                        : () => _openBudgetDialog(
                                            context,
                                            bookId,
                                            bookCurrency,
                                            budget,
                                          ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (!readOnly) ...[
                                          const TwinkleStar(size: 11),
                                          const SizedBox(width: 4),
                                        ],
                                        Text(
                                          remainingPct == null
                                              ? (readOnly
                                                    ? '只读副本'
                                                    : '设置月度预算 ▾')
                                              : (monthExpense > budget!
                                                    ? '已超本月预算'
                                                    : '预算充裕 · 剩余 $remainingPct%'),
                                          style: t.labelSm.copyWith(
                                            color: readOnly
                                                ? t.readOnlyInk
                                                : const Color(0xFFFFF8C8),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Container(
                                height: 10,
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  color: (readOnly
                                          ? t.readOnlyInk
                                          : const Color(0xFFFFF8C8))
                                      .withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: AnimatedFractionallySizedBox(
                                    duration: const Duration(
                                      milliseconds: 200,
                                    ),
                                    curve: Curves.easeOutCubic,
                                    widthFactor: remainingPct == null
                                        ? 0.57
                                        : (remainingPct / 100.0).clamp(
                                            0.05,
                                            1.0,
                                          ),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: readOnly
                                              ? [
                                                  t.readOnlyInk,
                                                  t.readOnlySurface,
                                                ]
                                              : const [
                                                  Color(0xFFA3E496),
                                                  Color(0xFFFFF8C8),
                                                ],
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),

          // 3. 按本地日期分组的虚拟化流水列表
          if (cache.entries.isEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 112),
              sliver: SliverToBoxAdapter(
                child: TactileCard(
                  readOnly: readOnly,
                  radius: TreazureTheme.radiusXl,
                  child: Column(
                    children: [
                      const LuoIllustration(
                        asset: LuoAsset.luoXiaoheiSit,
                        width: 82,
                        height: 82,
                      ),
                      const SizedBox(height: 8),
                      Text('本月还没有账单', style: t.headlineSm),
                      const SizedBox(height: 4),
                      Text(
                        readOnly
                            ? '这本只读副本在 ${_selectedMonth.year}年${_selectedMonth.month}月 暂无记录'
                            : '点下方中间的罗小黑「记一笔」，三秒就能记完',
                        style: t.bodySm,
                        textAlign: TextAlign.center,
                      ),
                      if (!readOnly) ...[
                        const SizedBox(height: 12),
                        TactileButton(
                          label: '记一笔',
                          expanded: true,
                          onPressed: () => Navigator.of(context).push(
                            TreazureModalPageRoute(
                              builder: (_) =>
                                  TransactionEditorPage(controller: c),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 112),
              sliver: SliverList.builder(
                itemCount: cache.entries.length,
                itemBuilder: (context, index) {
                  final entryItem = cache.entries[index];
                  switch (entryItem) {
                    case _DayCardEntry(:final group):
                      return RepaintBoundary(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: _buildDaySection(context, group, readOnly),
                        ),
                      );
                    case _DayHeaderEntry(:final group):
                      return _buildDayHeader(context, group);
                    case _VirtualTxRowEntry(
                      :final item,
                      :final isFirst,
                      :final isLast,
                    ):
                      return RepaintBoundary(
                        child: _buildVirtualizedTxRow(
                          context,
                          item: item,
                          readOnly: readOnly,
                          isFirst: isFirst,
                          isLast: isLast,
                        ),
                      );
                  }
                },
              ),
            ),
        ],
      ),
    );
      },
    );
  }

  Widget _buildDayHeader(BuildContext context, _LedgerDayGroup group) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;
    final summaryParts = <String>[
      for (final e in group.dayIncome.entries)
        '收 ${c.privacyMasked ? '****' : formatMoney(e.value, currency: e.key)}',
      for (final e in group.dayExpense.entries)
        '支 ${c.privacyMasked ? '****' : formatMoney(e.value, currency: e.key)}',
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: Row(
        children: [
          Text(group.headerLabel, style: t.labelLg),
          const Spacer(),
          if (summaryParts.isNotEmpty)
            Flexible(
              child: Text(
                summaryParts.join('  '),
                style: t.labelMd.copyWith(
                  color: t.inkSoft,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                textAlign: TextAlign.right,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildVirtualizedTxRow(
    BuildContext context, {
    required TransactionViewItem item,
    required bool readOnly,
    required bool isFirst,
    required bool isLast,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 14 : 0),
      child: TreazureCardSlice(
        isFirst: isFirst,
        isLast: isLast,
        readOnly: readOnly,
        dividerThickness: 1.5,
        child: _buildTxRow(context, item, readOnly),
      ),
    );
  }

  Widget _buildDaySection(
    BuildContext context,
    _LedgerDayGroup group,
    bool readOnly,
  ) {
    final t = TreazureTheme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildDayHeader(context, group),
        TactileCard(
          readOnly: readOnly,
          radius: TreazureTheme.radiusXl,
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < group.items.length; i++) ...[
                if (i > 0) Divider(height: 1, thickness: 1.5, color: t.divider),
                _buildTxRow(context, group.items[i], readOnly),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSyncStrip(
    BuildContext context, {
    required int pendingCount,
    required bool readOnly,
    required dynamic syncState,
  }) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;
    if (readOnly) return const SizedBox.shrink();

    final backoffSec = c.backoffRemainingSeconds;
    if (backoffSec != null) {
      return StickyBanner(
        title: '网络较慢，将在 $backoffSec 秒后自动重试；待同步 $pendingCount 笔',
        subtitle: '可继续安心记账，不会卡住。',
        accentColor: t.butter,
        actionLabel: '立即重试',
        onAction: c.syncNow,
      );
    }

    final pauseReason = syncState?.pauseReason as String?;
    if (pauseReason == PauseReason.resettingSoft) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TactileCard(
          backgroundColor: t.butter,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  '检测到长时间未同步，正在为您校准账本数据；本机未上传的账单已安全保留，校准后自动上传',
                ),
              ),
              const SizedBox(width: 8),
              StatusPill(label: '校准中', accentColor: t.surface),
            ],
          ),
        ),
      );
    }
    return const SizedBox.shrink();
  }

  Widget _buildTxRow(
    BuildContext context,
    TransactionViewItem item,
    bool readOnly,
  ) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;
    final row = item.row;
    final isExpense = row.txType == TxType.expense;
    final isIncome = row.txType == TxType.income;
    final isTransfer = row.txType == TxType.transfer;
    final actorName = row.createdByName ?? c.currentDisplayName;
    final isSharedBook = (c.activeBookEntry?.memberCount ?? 1) > 1;

    final candyBg = isTransfer
        ? t.lavender
        : categoryCandyColor(item.categoryColorHex, item.categoryIcon);

    final subtitleParts = <String>[
      if (isTransfer)
        '${item.accountName} → ${item.toAccountName ?? ''}'
      else
        item.accountName,
      if (row.note != null && row.note!.trim().isNotEmpty) row.note!.trim(),
    ];

    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => TransactionDetailPage(
            controller: c,
            transactionId: row.id,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            TreazureHeroIcon(
              tag: 'tx_icon_${row.id}',
              child: Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: readOnly ? t.readOnlySurface : candyBg,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: readOnly ? t.readOnlyInk : t.ink,
                    width: TreazureTheme.strokeRegular,
                  ),
                ),
                child: Icon(
                  isTransfer
                      ? Icons.currency_exchange_rounded
                      : categoryIconData(item.categoryIcon ?? 'category'),
                  size: 20,
                  color: readOnly ? t.readOnlyInk : t.onAccentInk,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.categoryName ?? '未分类',
                    style: t.labelLg.copyWith(
                      color: readOnly ? t.readOnlyInk : t.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          subtitleParts.join(' · '),
                          style: t.bodySm.copyWith(
                            color: readOnly ? t.readOnlyInk : t.inkSoft,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (item.receiptText != null) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: t.coral,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: t.ink),
                          ),
                          child: Text(
                            '小票',
                            style: t.labelSm.copyWith(
                              fontSize: 10,
                              color: t.onAccentInk,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (isSharedBook ||
                      row.syncStatus != SyncStatus.synced) ...[
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (isSharedBook)
                          Text(
                            '由 $actorName 记录',
                            style: t.labelSm.copyWith(color: t.inkSoft),
                          ),
                        if (row.syncStatus == SyncStatus.pending)
                          StatusPill(
                            label: '待同步',
                            accentColor: t.butter,
                            readOnly: readOnly,
                          ),
                        if (row.syncStatus == SyncStatus.conflict)
                          StatusPill(
                            label: '有两个版本待合并',
                            accentColor: t.butter,
                            icon: Icons.warning_amber_rounded,
                          ),
                        if (row.syncStatus == SyncStatus.rejected)
                          StatusPill(
                            label: '无法同步需修正',
                            accentColor: t.coralSoft,
                            icon: Icons.error_outline,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (c.privacyMasked)
                  Text('****', style: t.labelLg)
                else if (isTransfer && row.toAmount != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MoneyText(
                        minorUnits: row.amount,
                        currency: item.accountCurrency,
                        size: MoneySize.sm,
                      ),
                      Text(' → ', style: t.labelSm),
                      MoneyText(
                        minorUnits: row.toAmount!,
                        currency: item.toAccountCurrency ?? item.accountCurrency,
                        size: MoneySize.sm,
                      ),
                    ],
                  )
                else
                  MoneyText(
                    minorUnits: isExpense ? -row.amount : row.amount,
                    currency: item.accountCurrency,
                    size: MoneySize.md,
                    signed: isIncome,
                    color: readOnly
                        ? t.readOnlyInk
                        : (isIncome ? t.income : t.ink),
                  ),
                if (!isSharedBook)
                  Text(
                    actorName,
                    style: t.labelSm.copyWith(color: t.inkFaint, fontSize: 10),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SyncHeaderPill extends StatelessWidget {
  const _SyncHeaderPill({
    required this.readOnly,
    required this.isGuest,
    required this.pendingCount,
    required this.pauseReason,
    required this.onTap,
  });

  final bool readOnly;
  final bool isGuest;
  final int pendingCount;
  final String? pauseReason;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final Color dotColor;
    final String label;
    if (readOnly) {
      dotColor = t.readOnlyInk;
      label = '只读副本';
    } else if (isGuest) {
      dotColor = t.butterDeep;
      label = '本机离线';
    } else if (pauseReason != null) {
      dotColor = t.coral;
      label = '待处理';
    } else if (pendingCount > 0) {
      dotColor = t.butterDeep;
      label = '待同步 $pendingCount';
    } else {
      dotColor = t.mint;
      label = '已同步';
    }

    return TactileCard(
      radius: TreazureTheme.radiusPill,
      padding: const EdgeInsets.fromLTRB(8, 5, 10, 5),
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const LuoIllustration(
            asset: LuoAsset.heixiuPeek,
            width: 22,
            height: 18,
          ),
          const SizedBox(width: 4),
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
              border: Border.all(color: t.ink),
            ),
          ),
          const SizedBox(width: 4),
          Text(label, style: t.labelSm.copyWith(color: t.ink)),
        ],
      ),
    );
  }
}
