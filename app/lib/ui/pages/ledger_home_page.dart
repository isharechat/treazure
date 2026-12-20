/// 账单流水主页（01 明细 · 对齐最新正式稿 `node 3:2`）。
///
/// 覆盖：
/// - 固定顶栏：左侧日期胶囊 + 右侧同高 38×38 搜索 / 统计 / 个人入口（滚动列表时常驻可点）
/// - 右上角缺口异形月度 Hero 卡（奶油黄底 + 罗小黑与嘿咻坐姿、左上角账本切换、居中月结余、等宽浅绿月收入/浅杏月支出、月度预算条，无同步或笔数噪音）
/// - 互动月历收支弹窗（收纳于月份选择弹层内，保留单日筛选能力）
/// - 弱网退避倒计时 / 冲突常驻横幅 / 无法同步横幅 / 只读副本定格态
/// - 按本地日期分组的流水卡片（含按到账时间独立灰色退款流水、原支出净支出与退款标签）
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
import '../widgets/transaction_row.dart';
import '../widgets/treazure_plugins.dart';
import 'books_management_page.dart';
import 'conflicts_page.dart';
import 'profile_mine_page.dart';
import 'rejected_rows_page.dart';
import 'search_filter_page.dart';
import 'stats_page.dart';
import 'transaction_detail_page.dart';
import 'transaction_editor_page.dart';

class LedgerHomePage extends StatefulWidget {
  const LedgerHomePage({
    super.key,
    required this.controller,
    required this.onOpenSyncTab,
    this.onOpenStatsTab,
    this.onOpenProfileTab,
  });

  final TreazureController controller;
  final VoidCallback onOpenSyncTab;
  final VoidCallback? onOpenStatsTab;
  final VoidCallback? onOpenProfileTab;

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
    required this.dayRefund,
  });

  final String dateKey;
  final String headerLabel;
  final List<TransactionViewItem> items;
  final Map<String, int> dayExpense;
  final Map<String, int> dayIncome;
  final Map<String, int> dayRefund;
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
    required this.isYearMode,
    required this.expenseByCur,
    required this.incomeByCur,
    required this.otherCurrencies,
    required this.entries,
  });

  final int dataVersion;
  final String? bookId;
  final int year;
  final int month;
  final bool isYearMode;
  final Map<String, int> expenseByCur;
  final Map<String, int> incomeByCur;
  final List<String> otherCurrencies;
  final List<_LedgerListEntry> entries;
}

class _LedgerHomePageState extends State<LedgerHomePage> {
  static const int _virtualizeDayThreshold = 20;

  late DateTime _selectedMonth;
  bool _isYearMode = false;
  int _monthDirection = 1;
  String? _selectedDateKey;
  _LedgerMonthCache? _monthCache;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonth = DateTime(now.year, now.month);
  }

  void _commitPeriod(int year, int month, {required bool isYearMode}) {
    final next = DateTime(year, month);
    final current = DateTime(_selectedMonth.year, _selectedMonth.month);
    if (next == current && isYearMode == _isYearMode) return;
    setState(() {
      _monthDirection = next.isBefore(current) ? -1 : 1;
      _selectedMonth = next;
      _isYearMode = isYearMode;
      _selectedDateKey = null;
      _monthCache = null;
    });
  }

  Future<void> _openBookSwitcherSheet(
    BuildContext context,
    TreazureController c,
  ) async {
    final books = c.books;
    final activeBookId = c.activeBookId;
    final openManagement = await showTreazureModalSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      builder: (ctx) {
        final t = TreazureTheme.of(ctx);
        final maxHeight = MediaQuery.sizeOf(ctx).height * 0.72;
        return TreazureBottomSheetShell(
          containerKey: const Key('ledger_book_switcher_sheet'),
          maxHeight: maxHeight,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('切换账本', style: t.headlineMd),
              const SizedBox(height: 10),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: books.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (ctx, index) {
                    final item = books[index];
                    final isCurrent = item.bookId == activeBookId;
                    final subtitle = isCurrent
                        ? '当前使用'
                        : (item.readOnly
                              ? '只读副本'
                              : (item.memberCount > 1 ? '共享账本' : '个人账本'));
                    return TactileCard(
                      key: Key('book_switcher_item_${item.bookId}'),
                      radius: TreazureTheme.radiusMd,
                      showShadow: false,
                      borderWidth: TreazureTheme.strokeHairline,
                      backgroundColor: isCurrent ? t.softMint : t.surface,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      onTap: () async {
                        Navigator.of(ctx).pop(false);
                        if (!isCurrent) {
                          await c.switchBook(item.bookId);
                        }
                      },
                      child: Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: isCurrent ? t.mint : t.surfaceSunken,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: t.ink,
                                width: TreazureTheme.strokeHairline,
                              ),
                            ),
                            child: Icon(
                              item.readOnly
                                  ? Icons.lock_outline_rounded
                                  : (item.memberCount > 1
                                        ? Icons.group_outlined
                                        : Icons.menu_book_rounded),
                              size: 17,
                              color: isCurrent ? t.onAccentInk : t.ink,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  item.displayName,
                                  style: t.listTitle.copyWith(
                                    color: isCurrent && !t.isDark
                                        ? t.onAccentInk
                                        : t.ink,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '$subtitle · ${item.currency}',
                                  style: t.bodySm.copyWith(
                                    color: isCurrent && !t.isDark
                                        ? t.onAccentInk.withValues(alpha: 0.72)
                                        : t.inkSoft,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isCurrent)
                            Icon(
                              Icons.check_circle_rounded,
                              size: 20,
                              color: t.mintInk,
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TactileButton(
                      key: const Key('book_switcher_cancel_button'),
                      label: '取消',
                      variant: TactileButtonVariant.secondary,
                      expanded: true,
                      onPressed: () => Navigator.of(ctx).pop(false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TactileButton(
                      key: const Key('book_switcher_manage_button'),
                      label: '管理账本',
                      expanded: true,
                      onPressed: () => Navigator.of(ctx).pop(true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
    if (openManagement == true && context.mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => BooksManagementPage(controller: c)),
      );
    }
  }

  Future<void> _openMonthPicker(
    BuildContext context, {
    required _LedgerMonthCache cache,
    required String bookCurrency,
  }) async {
    var draftYearMode = _isYearMode;
    var draftYear = _selectedMonth.year;
    var draftMonth = _selectedMonth.month;
    var pickingYear = _selectedMonth.year;
    var yearGridStart = (_selectedMonth.year - 6).clamp(1970, 2090);
    final openCalendarAfter = await showTreazureModalSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final t = TreazureTheme.of(ctx);
          final now = DateTime.now();
          final maxHeight = MediaQuery.sizeOf(ctx).height * 0.82;
          return TreazureBottomSheetShell(
            containerKey: const Key('ledger_month_picker_sheet'),
            maxHeight: maxHeight,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text('选择周期', style: t.sectionTitle),
                      const Spacer(),
                      if (!draftYearMode)
                        TextButton(
                          key: const Key('ledger_calendar_button'),
                          onPressed: () => Navigator.of(ctx).pop(true),
                          child: const Text('按日筛选'),
                        ),
                      TextButton(
                        onPressed: () {
                          _commitPeriod(now.year, now.month, isYearMode: false);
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
                        child: GestureDetector(
                          key: const Key('month_picker_mode_month'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setSheetState(() {
                            draftYearMode = false;
                            pickingYear = draftYear;
                          }),
                          child: Container(
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: !draftYearMode ? t.mint : t.surface,
                              borderRadius: BorderRadius.circular(
                                TreazureTheme.radiusMd,
                              ),
                              border: Border.all(
                                color: t.ink,
                                width: TreazureTheme.strokeHairline,
                              ),
                            ),
                            child: Text(
                              '按月',
                              style: t.controlLabel.copyWith(
                                color: !draftYearMode ? t.onAccentInk : t.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GestureDetector(
                          key: const Key('month_picker_mode_year'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setSheetState(() {
                            draftYearMode = true;
                            if (draftYear < yearGridStart ||
                                draftYear >= yearGridStart + 12) {
                              yearGridStart = (draftYear - 6).clamp(1970, 2090);
                            }
                          }),
                          child: Container(
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: draftYearMode ? t.mint : t.surface,
                              borderRadius: BorderRadius.circular(
                                TreazureTheme.radiusMd,
                              ),
                              border: Border.all(
                                color: t.ink,
                                width: TreazureTheme.strokeHairline,
                              ),
                            ),
                            child: Text(
                              '按年',
                              style: t.controlLabel.copyWith(
                                color: draftYearMode ? t.onAccentInk : t.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (!draftYearMode) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          key: const Key('month_picker_prev_year'),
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
                          key: const Key('month_picker_next_year'),
                          onPressed: () => setSheetState(() => pickingYear++),
                          icon: Icon(Icons.chevron_right_rounded, color: t.ink),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: 12,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 4,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            mainAxisExtent: 42,
                          ),
                      itemBuilder: (ctx, index) {
                        final m = index + 1;
                        final isSelected =
                            pickingYear == draftYear && m == draftMonth;
                        return GestureDetector(
                          key: Key('month_picker_m_$m'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setSheetState(() {
                            draftYear = pickingYear;
                            draftMonth = m;
                          }),
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isSelected ? t.mint : t.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: t.ink,
                                width: TreazureTheme.strokeHairline,
                              ),
                            ),
                            child: Text(
                              '$m月',
                              style: t.controlLabel.copyWith(
                                color: isSelected ? t.onAccentInk : t.ink,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ] else ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          key: const Key('year_picker_prev_page'),
                          onPressed: () => setSheetState(() {
                            yearGridStart = (yearGridStart - 12).clamp(
                              1970,
                              2090,
                            );
                          }),
                          icon: Icon(Icons.chevron_left_rounded, color: t.ink),
                        ),
                        Text('选择年份', style: t.headlineSm),
                        IconButton(
                          key: const Key('year_picker_next_page'),
                          onPressed: () => setSheetState(() {
                            yearGridStart = (yearGridStart + 12).clamp(
                              1970,
                              2090,
                            );
                          }),
                          icon: Icon(Icons.chevron_right_rounded, color: t.ink),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: 12,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            mainAxisExtent: 42,
                          ),
                      itemBuilder: (ctx, index) {
                        final y = yearGridStart + index;
                        final isSelected = y == draftYear;
                        return GestureDetector(
                          key: Key('month_picker_y_$y'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setSheetState(() {
                            draftYear = y;
                            pickingYear = y;
                          }),
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isSelected ? t.mint : t.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: t.ink,
                                width: TreazureTheme.strokeHairline,
                              ),
                            ),
                            child: Text(
                              '$y年',
                              style: t.controlLabel.copyWith(
                                color: isSelected ? t.onAccentInk : t.ink,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TactileButton(
                          key: const Key('month_picker_cancel'),
                          label: '取消',
                          variant: TactileButtonVariant.secondary,
                          expanded: true,
                          onPressed: () => Navigator.of(ctx).pop(false),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TactileButton(
                          key: const Key('month_picker_confirm'),
                          label: '确定',
                          expanded: true,
                          onPressed: () {
                            _commitPeriod(
                              draftYear,
                              draftMonth,
                              isYearMode: draftYearMode,
                            );
                            Navigator.of(ctx).pop(false);
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (openCalendarAfter == true && context.mounted) {
      await _openCalendarSheet(context, cache, bookCurrency);
    }
  }

  Future<void> _openCalendarSheet(
    BuildContext context,
    _LedgerMonthCache cache,
    String bookCurrency,
  ) async {
    final c = widget.controller;
    final year = _selectedMonth.year;
    final month = _selectedMonth.month;
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final firstWeekday = DateTime(year, month, 1).weekday;
    final leadingBlanks = firstWeekday - 1;

    final dayGroups = <String, _LedgerDayGroup>{};
    for (final entry in cache.entries) {
      if (entry is _DayCardEntry) {
        dayGroups[entry.group.dateKey] = entry.group;
      } else if (entry is _DayHeaderEntry) {
        dayGroups[entry.group.dateKey] = entry.group;
      }
    }

    await showTreazureModalSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        final t = TreazureTheme.of(ctx);
        final maxHeight = MediaQuery.sizeOf(ctx).height * 0.85;
        const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Center(
              heightFactor: 1.0,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 420,
                  maxHeight: maxHeight,
                ),
                child: TactileCard(
                  key: const Key('ledger_calendar_sheet'),
                  radius: TreazureTheme.radiusXl,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Text('$year年$month月 · 每日收支日历', style: t.headlineSm),
                            const Spacer(),
                            if (_selectedDateKey != null)
                              TextButton(
                                onPressed: () {
                                  setState(() => _selectedDateKey = null);
                                  Navigator.of(ctx).pop();
                                },
                                child: const Text('看全月'),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            for (final w in weekdays)
                              Expanded(
                                child: Center(child: Text(w, style: t.labelSm)),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: leadingBlanks + daysInMonth,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 7,
                                mainAxisSpacing: 6,
                                crossAxisSpacing: 4,
                                mainAxisExtent: 48,
                              ),
                          itemBuilder: (ctx, index) {
                            if (index < leadingBlanks) {
                              return const SizedBox.shrink();
                            }
                            final day = index - leadingBlanks + 1;
                            final keyStr =
                                '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
                            final group = dayGroups[keyStr];
                            final hasData = group != null;
                            final isSelected = _selectedDateKey == keyStr;
                            final exp = group?.dayExpense[bookCurrency] ?? 0;
                            final inc = group?.dayIncome[bookCurrency] ?? 0;

                            return GestureDetector(
                              key: Key('calendar_day_$day'),
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                setState(() {
                                  _selectedDateKey = isSelected ? null : keyStr;
                                });
                                Navigator.of(ctx).pop();
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? t.mint
                                      : (hasData ? t.butter : t.surfaceSunken),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isSelected || hasData
                                        ? t.ink
                                        : t.divider,
                                    width: isSelected
                                        ? TreazureTheme.strokeRegular
                                        : 1.0,
                                  ),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      '$day',
                                      style: t.labelMd.copyWith(
                                        color: isSelected || hasData
                                            ? t.onAccentInk
                                            : t.inkSoft,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    if (hasData)
                                      Text(
                                        c.privacyMasked
                                            ? '•'
                                            : (exp > 0
                                                  ? formatMoney(
                                                      -exp,
                                                      currency: bookCurrency,
                                                    )
                                                  : (inc > 0
                                                        ? formatMoney(
                                                            inc,
                                                            currency:
                                                                bookCurrency,
                                                            signed: true,
                                                          )
                                                        : '${group.items.length}笔')),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: t.labelSm.copyWith(
                                          fontSize: 8.5,
                                          color: exp > 0
                                              ? t.onAccentInk
                                              : t.mintInk,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '点击任意日期可筛选当日账单，再次点击或点「看全月」恢复整月视图。',
                          style: t.bodySm,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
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
        existing.month == _selectedMonth.month &&
        existing.isYearMode == _isYearMode) {
      return existing;
    }

    final views = _isYearMode
        ? <TransactionViewItem>[
            for (var m = 12; m >= 1; m--)
              ...c.transactionViewsForMonth(_selectedMonth.year, m),
          ]
        : c.transactionViewsForMonth(_selectedMonth.year, _selectedMonth.month);

    final expenseByCur = <String, int>{};
    final incomeByCur = <String, int>{};
    final grouped = <String, List<TransactionViewItem>>{};

    for (final v in views) {
      if (v.row.txType == TxType.expense) {
        expenseByCur[v.accountCurrency] =
            (expenseByCur[v.accountCurrency] ?? 0) + v.netExpenseAmount;
      } else if (v.row.txType == TxType.income && !v.isRefund) {
        incomeByCur[v.accountCurrency] =
            (incomeByCur[v.accountCurrency] ?? 0) + v.row.amount;
      } else if (v.isRefund && v.isCrossMonthRefund) {
        // 跨月退款：现金流入记入退款所属月，冲减当月净支出（M6）。
        expenseByCur[v.accountCurrency] =
            (expenseByCur[v.accountCurrency] ?? 0) - v.row.amount;
      }
      final key = v.localDate.isNotEmpty
          ? v.localDate
          : localDateKey(v.row.occurredAtMs, v.row.tzOffsetMin);
      grouped.putIfAbsent(key, () => []).add(v);
    }

    final otherCurrencies = <String>{...expenseByCur.keys, ...incomeByCur.keys}
      ..remove(bookCurrency);

    final entries = <_LedgerListEntry>[];
    for (final entry in grouped.entries) {
      final dayExpense = <String, int>{};
      final dayIncome = <String, int>{};
      final dayRefund = <String, int>{};
      for (final item in entry.value) {
        if (item.row.txType == TxType.expense) {
          dayExpense[item.accountCurrency] =
              (dayExpense[item.accountCurrency] ?? 0) + item.netExpenseAmount;
        } else if (item.isRefund) {
          dayRefund[item.accountCurrency] =
              (dayRefund[item.accountCurrency] ?? 0) + item.row.amount;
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
        dayRefund: Map<String, int>.unmodifiable(dayRefund),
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
      isYearMode: _isYearMode,
      expenseByCur: Map<String, int>.unmodifiable(expenseByCur),
      incomeByCur: Map<String, int>.unmodifiable(incomeByCur),
      otherCurrencies: otherCurrencies.toList(growable: false),
      entries: List<_LedgerListEntry>.unmodifiable(entries),
    );
  }

  Future<void> _openBudgetDialog(
    BuildContext context, {
    required String bookId,
    required String bookName,
    required String currency,
    required String yearMonth,
    required int? currentBudget,
  }) async {
    await showTreazureModalSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      builder: (_) => _BudgetEditorSheet(
        controller: widget.controller,
        bookId: bookId,
        bookName: bookName,
        currency: currency,
        yearMonth: yearMonth,
        selectedMonth: _selectedMonth,
        currentBudget: currentBudget,
      ),
    );
  }

  List<Widget> _ledgerActions(
    BuildContext context,
    TreazureController c,
    TreazureTheme t,
  ) => [
    Semantics(
      button: true,
      label: '搜索账单',
      child: Tooltip(
        message: '搜索账单',
        child: SizedBox(
          width: 38,
          height: 38,
          child: TactileCard(
            key: const Key('ledger_search_button'),
            radius: TreazureTheme.radiusPill,
            borderWidth: TreazureTheme.strokeHairline,
            showShadow: false,
            padding: EdgeInsets.zero,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => SearchFilterPage(controller: c),
              ),
            ),
            child: Center(
              child: Icon(Icons.search_rounded, size: 19, color: t.ink),
            ),
          ),
        ),
      ),
    ),
    const SizedBox(width: 8),
    Semantics(
      button: true,
      label: '统计分析',
      child: Tooltip(
        message: '统计分析',
        child: SizedBox(
          width: 38,
          height: 38,
          child: TactileCard(
            key: const Key('ledger_stats_button'),
            radius: TreazureTheme.radiusPill,
            borderWidth: TreazureTheme.strokeHairline,
            showShadow: false,
            padding: EdgeInsets.zero,
            onTap: () {
              final onStats = widget.onOpenStatsTab;
              if (onStats != null) {
                onStats();
              } else {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => StatsPage(controller: c)),
                );
              }
            },
            child: Center(
              child: Icon(Icons.bar_chart_rounded, size: 19, color: t.ink),
            ),
          ),
        ),
      ),
    ),
    const SizedBox(width: 8),
    Semantics(
      button: true,
      label: '个人中心',
      child: Tooltip(
        message: '个人中心',
        child: SizedBox(
          width: 38,
          height: 38,
          child: TactileCard(
            key: const Key('ledger_profile_button'),
            radius: TreazureTheme.radiusPill,
            borderWidth: TreazureTheme.strokeHairline,
            showShadow: false,
            padding: EdgeInsets.zero,
            onTap: () {
              final onProfile = widget.onOpenProfileTab;
              if (onProfile != null) {
                onProfile();
              } else {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ProfileMinePage(controller: c),
                  ),
                );
              }
            },
            child: Center(
              child: Badge.count(
                isLabelVisible:
                    c.openConflicts.isNotEmpty || c.totalRejectedCount > 0,
                count: c.openConflicts.length + c.totalRejectedCount,
                child: Icon(
                  Icons.person_outline_rounded,
                  size: 19,
                  color: t.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  ];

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
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Row(
                  key: const Key('ledger_top_bar'),
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: _ledgerActions(context, c, t),
                ),
              ),
              Expanded(
                child: Center(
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
                                builder: (_) =>
                                    BooksManagementPage(controller: c),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        }

        final bookId = book?.id ?? entry!.bookId;
        final bookName = book?.name ?? entry?.displayName ?? '当前账本';
        final bookCurrency = book?.currency ?? 'CNY';
        final cache = _resolveMonthCache(c, bookId, bookCurrency);

        final monthExpense = cache.expenseByCur[bookCurrency] ?? 0;
        final monthIncome = cache.incomeByCur[bookCurrency] ?? 0;
        final monthNet = monthIncome - monthExpense;
        final otherCurrencies = cache.otherCurrencies;

        final yearMonth =
            '${_selectedMonth.year.toString().padLeft(4, '0')}-${_selectedMonth.month.toString().padLeft(2, '0')}';
        final budget = c.monthlyBudgetFor(bookId, yearMonth: yearMonth);
        final hasBudget = budget != null && budget > 0;
        final isOverBudget = hasBudget && monthExpense > budget;
        final remainingPct = hasBudget
            ? integerPercent((budget - monthExpense).clamp(0, budget), budget)
            : null;
        final budgetWidthFactor = !hasBudget || monthExpense <= 0
            ? 0.0
            : (monthExpense >= budget
                  ? 1.0
                  : (monthExpense / budget).clamp(0.0, 1.0));

        final pendingCount = c.pendingTransactionCount;
        final monthKey =
            '${_selectedMonth.year}_${_selectedMonth.month}_${_isYearMode}_${c.privacyMasked}';
        final incomeBoxBg = readOnly
            ? t.readOnlySurface
            : Color.alphaBlend(t.mint.withValues(alpha: 0.32), t.butter);
        final expenseBoxBg = readOnly
            ? t.readOnlySurface
            : Color.alphaBlend(t.coralSoft.withValues(alpha: 0.57), t.butter);

        return Column(
          children: [
            // 1. 正式稿固定顶栏（node 3:2）：左侧日期胶囊 + 右侧同高 38×38 搜索 / 统计 / 个人入口（列表滚动时常驻可点）
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Row(
                key: const Key('ledger_top_bar'),
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: SizedBox(
                        width: 132,
                        height: 38,
                        child: TactileCard(
                          key: const Key('hero_month_picker'),
                          radius: TreazureTheme.radiusPill,
                          borderWidth: TreazureTheme.strokeHairline,
                          showShadow: false,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          onTap: () => _openMonthPicker(
                            context,
                            cache: cache,
                            bookCurrency: bookCurrency,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.calendar_today_outlined,
                                size: 15,
                                color: t.ink,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: TreazureDirectionalSwitcher(
                                    direction: _monthDirection,
                                    duration: const Duration(milliseconds: 160),
                                    child: Text(
                                      _isYearMode
                                          ? '${_selectedMonth.year}年'
                                          : '${_selectedMonth.year}年${_selectedMonth.month}月',
                                      key: ValueKey(
                                        'hero_m_${_selectedMonth.year}_${_selectedMonth.month}_$_isYearMode',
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
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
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
                  ..._ledgerActions(context, c, t),
                ],
              ),
            ),
            Expanded(
              child: TreazureRefreshBox(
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
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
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
                                title:
                                    '有 ${c.openConflicts.length} 笔账单有两个版本，需要你确认合并',
                                subtitle: '其余正常账单和日常记账不受影响，点此并排查看双方修改。',
                                accentColor: t.butter,
                                icon: Icons.compare_arrows_rounded,
                                actionLabel: '查看待处理冲突',
                                onAction: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        ConflictsPage(controller: c),
                                  ),
                                ),
                              ),

                            // 无法同步记录常驻横幅（v1-19）
                            if (c.totalRejectedCount > 0)
                              StickyBanner(
                                title:
                                    '有 ${c.totalRejectedCount} 条记录暂时无法上传，需要修正',
                                subtitle: '不会阻塞其余正常账单同步，点此一键定位并修正。',
                                accentColor: t.coralSoft,
                                icon: Icons.build_circle_outlined,
                                actionLabel: '去定位修正',
                                onAction: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        RejectedRowsPage(controller: c),
                                  ),
                                ),
                              ),

                            // 2. 正式稿异形月度 Hero 卡（奶油黄 + 罗小黑与嘿咻 + 左上角账本切换 + 居中月结余 + 等宽浅绿/浅杏收支 + 预算条）
                            NotchedMascotHeroCard(
                              key: const Key('ledger_hero_card'),
                              mascot: OfficialHeroMascot.ledger,
                              readOnly: readOnly,
                              backgroundColor: t.butter,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // 卡片左上角可切换账本胶囊（仅展示账本名，不放同步/人数/笔数噪音）
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 196,
                                      ),
                                      child: TactileCard(
                                        key: const Key('ledger_book_switcher'),
                                        radius: TreazureTheme.radiusPill,
                                        padding: const EdgeInsets.fromLTRB(
                                          7,
                                          4,
                                          10,
                                          4,
                                        ),
                                        onTap: () =>
                                            _openBookSwitcherSheet(context, c),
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
                                                '$bookName ▾',
                                                style: t.labelMd.copyWith(
                                                  color: t.ink,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),

                                  // 居中月结余 / 年结余（无下划分隔线）
                                  Text(
                                    readOnly
                                        ? (_isYearMode ? '副本定格年结余' : '副本定格月结余')
                                        : (_isYearMode ? '年结余' : '月结余'),
                                    textAlign: TextAlign.center,
                                    style: t.labelMd.copyWith(
                                      color: readOnly
                                          ? t.readOnlyInk
                                          : t.onAccentInk.withValues(
                                              alpha: 0.7,
                                            ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Center(
                                    child: TreazureDirectionalSwitcher(
                                      direction: _monthDirection,
                                      duration: const Duration(
                                        milliseconds: 160,
                                      ),
                                      child: FittedBox(
                                        key: ValueKey('net_fit_$monthKey'),
                                        fit: BoxFit.scaleDown,
                                        child: c.privacyMasked
                                            ? Text(
                                                '****',
                                                key: const ValueKey(
                                                  'net_masked',
                                                ),
                                                style: t.amountXl.copyWith(
                                                  color: readOnly
                                                      ? t.readOnlyInk
                                                      : t.onAccentInk,
                                                ),
                                              )
                                            : MoneyText(
                                                key: const Key(
                                                  'ledger_balance_amount',
                                                ),
                                                minorUnits: monthNet,
                                                currency: bookCurrency,
                                                size: MoneySize.xl,
                                                textAlign: TextAlign.center,
                                                color: readOnly
                                                    ? t.readOnlyInk
                                                    : t.onAccentInk,
                                              ),
                                      ),
                                    ),
                                  ),

                                  if (otherCurrencies.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Center(
                                      child: Wrap(
                                        alignment: WrapAlignment.center,
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          for (final cur in otherCurrencies)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: t.surface.withValues(
                                                  alpha: 0.72,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                                border: Border.all(
                                                  color: t.ink.withValues(
                                                    alpha: 0.25,
                                                  ),
                                                ),
                                              ),
                                              child: Text(
                                                c.privacyMasked
                                                    ? '$cur ****'
                                                    : '收 ${formatMoney(cache.incomeByCur[cur] ?? 0, currency: cur)} · 支 ${formatMoney(cache.expenseByCur[cur] ?? 0, currency: cur)}',
                                                style: t.labelSm.copyWith(
                                                  color: t.onAccentInk,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 14),

                                  // 复用 SummaryMoneyCell 的等宽月收入 & 月支出卡片
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TreazureDirectionalSwitcher(
                                          direction: _monthDirection,
                                          duration: const Duration(
                                            milliseconds: 160,
                                          ),
                                          child: SummaryMoneyCell(
                                            key: const Key(
                                              'ledger_income_card',
                                            ),
                                            masked: c.privacyMasked,
                                            label: _isYearMode ? '年收入' : '月收入',
                                            fill: incomeBoxBg,
                                            amountKey: const Key(
                                              'ledger_income_amount',
                                            ),
                                            minorUnits: monthIncome,
                                            currency: bookCurrency,
                                            labelColor: readOnly
                                                ? t.readOnlyInk
                                                : t.onAccentInk.withValues(
                                                    alpha: 0.72,
                                                  ),
                                            valueColor: readOnly
                                                ? t.readOnlyInk
                                                : t.onAccentInk,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: TreazureDirectionalSwitcher(
                                          direction: _monthDirection,
                                          duration: const Duration(
                                            milliseconds: 160,
                                          ),
                                          child: SummaryMoneyCell(
                                            key: const Key(
                                              'ledger_expense_card',
                                            ),
                                            masked: c.privacyMasked,
                                            label: _isYearMode ? '年支出' : '月支出',
                                            fill: expenseBoxBg,
                                            amountKey: const Key(
                                              'ledger_expense_amount',
                                            ),
                                            minorUnits: monthExpense,
                                            currency: bookCurrency,
                                            labelColor: readOnly
                                                ? t.readOnlyInk
                                                : t.onAccentInk.withValues(
                                                    alpha: 0.72,
                                                  ),
                                            valueColor: readOnly
                                                ? t.readOnlyInk
                                                : t.onAccentInk,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (!_isYearMode) ...[
                                    const SizedBox(height: 12),

                                    // 月度预算 5 态（对齐 3:560 / 34:692-720）
                                    GestureDetector(
                                      key: const Key('ledger_budget_bar'),
                                      behavior: HitTestBehavior.opaque,
                                      onTap: readOnly
                                          ? null
                                          : () => _openBudgetDialog(
                                              context,
                                              bookId: bookId,
                                              bookName: bookName,
                                              currency: bookCurrency,
                                              yearMonth: yearMonth,
                                              currentBudget: budget,
                                            ),
                                      child: Column(
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  !hasBudget
                                                      ? '月度预算 未设置'
                                                      : (c.privacyMasked
                                                            ? '月度预算 ****'
                                                            : '月度预算 ${formatMoney(budget, currency: bookCurrency)}'),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: t.labelMd.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                    color: readOnly
                                                        ? t.readOnlyInk
                                                        : t.onAccentInk
                                                              .withValues(
                                                                alpha: 0.78,
                                                              ),
                                                    fontFeatures: const [
                                                      FontFeature.tabularFigures(),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                !hasBudget
                                                    ? (readOnly
                                                          ? '只读副本'
                                                          : '设置预算 ▾')
                                                    : (isOverBudget
                                                          ? (c.privacyMasked
                                                                ? '超预算 ****'
                                                                : '超预算 ${formatMoney(monthExpense - budget, currency: bookCurrency)}')
                                                          : '剩余 $remainingPct%'),
                                                style: t.labelMd.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                  color: readOnly
                                                      ? t.readOnlyInk
                                                      : (isOverBudget
                                                            ? t.coralInk
                                                            : t.onAccentInk),
                                                  fontFeatures: const [
                                                    FontFeature.tabularFigures(),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (hasBudget) ...[
                                            const SizedBox(height: 6),
                                            Container(
                                              key: const Key(
                                                'ledger_budget_progress_bar',
                                              ),
                                              height: 10,
                                              decoration: BoxDecoration(
                                                color: t.progressTrack,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                                child: Align(
                                                  alignment:
                                                      Alignment.centerLeft,
                                                  child: AnimatedFractionallySizedBox(
                                                    key: const Key(
                                                      'ledger_budget_progress_fill',
                                                    ),
                                                    duration: const Duration(
                                                      milliseconds: 200,
                                                    ),
                                                    curve: Curves.easeOutCubic,
                                                    widthFactor:
                                                        budgetWidthFactor,
                                                    child: Container(
                                                      color: readOnly
                                                          ? t.readOnlyInk
                                                          : (isOverBudget
                                                                ? t.progressOver
                                                                : t.mint),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (_selectedDateKey != null) ...[
                              const SizedBox(height: 10),
                              TactileCard(
                                key: const Key('ledger_day_filter_banner'),
                                backgroundColor: t.butter,
                                radius: TreazureTheme.radiusPill,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.calendar_today_rounded,
                                      size: 16,
                                      color: t.onAccentInk,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        '仅看 ${formatDayHeaderWithWeekday(_selectedDateKey!)} 的账单',
                                        style: t.labelMd.copyWith(
                                          color: t.onAccentInk,
                                        ),
                                      ),
                                    ),
                                    GestureDetector(
                                      key: const Key('ledger_clear_day_filter'),
                                      onTap: () => setState(
                                        () => _selectedDateKey = null,
                                      ),
                                      child: Text(
                                        '看全月',
                                        style: t.labelMd.copyWith(
                                          color: t.mintInk,
                                          decoration: TextDecoration.underline,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                          ],
                        ),
                      ),
                    ),

                    // 3. 按本地日期分组的虚拟化流水列表（支持日历单日筛选）
                    ..._buildFilteredListSlivers(
                      context,
                      cache: cache,
                      readOnly: readOnly,
                      controller: c,
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  List<Widget> _buildFilteredListSlivers(
    BuildContext context, {
    required _LedgerMonthCache cache,
    required bool readOnly,
    required TreazureController controller,
  }) {
    final t = TreazureTheme.of(context);
    final selectedDay = _selectedDateKey;
    final visibleEntries = selectedDay == null
        ? cache.entries
        : cache.entries
              .where((entry) {
                return switch (entry) {
                  _DayCardEntry(:final group) => group.dateKey == selectedDay,
                  _DayHeaderEntry(:final group) => group.dateKey == selectedDay,
                  _VirtualTxRowEntry(:final item) =>
                    (item.localDate.isNotEmpty
                            ? item.localDate
                            : localDateKey(
                                item.row.occurredAtMs,
                                item.row.tzOffsetMin,
                              )) ==
                        selectedDay,
                };
              })
              .toList(growable: false);

    if (visibleEntries.isEmpty) {
      return [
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
                  Text(
                    selectedDay == null
                        ? (_isYearMode ? '本年还没有账单' : '本月还没有账单')
                        : '当天没有账单记录',
                    style: t.headlineSm,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    selectedDay != null
                        ? '点击上方「看全月」可回到整月流水，或直接记一笔'
                        : (readOnly
                              ? (_isYearMode
                                    ? '这本只读副本在 ${_selectedMonth.year}年 暂无记录'
                                    : '这本只读副本在 ${_selectedMonth.year}年${_selectedMonth.month}月 暂无记录')
                              : '点下方中间的罗小黑「记一笔」，三秒就能记完'),
                    style: t.bodySm,
                    textAlign: TextAlign.center,
                  ),
                  if (!readOnly) ...[
                    const SizedBox(height: 12),
                    TactileButton(
                      label: '记一笔',
                      expanded: true,
                      onPressed: () => showTransactionEditorSheet(
                        context,
                        controller: controller,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ];
    }

    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 112),
        sliver: SliverList.builder(
          itemCount: visibleEntries.length,
          itemBuilder: (context, index) {
            final entryItem = visibleEntries[index];
            switch (entryItem) {
              case _DayCardEntry(:final group):
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: _buildDaySection(context, group, readOnly),
                );
              case _DayHeaderEntry(:final group):
                return _buildDayHeader(context, group);
              case _VirtualTxRowEntry(
                :final item,
                :final isFirst,
                :final isLast,
              ):
                return _buildVirtualizedTxRow(
                  context,
                  item: item,
                  readOnly: readOnly,
                  isFirst: isFirst,
                  isLast: isLast,
                );
            }
          },
        ),
      ),
    ];
  }

  Widget _buildDayHeader(BuildContext context, _LedgerDayGroup group) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;
    final summaryParts = <String>[
      for (final e in group.dayIncome.entries)
        '收入 ${c.privacyMasked ? '****' : formatMoney(e.value, currency: e.key)}',
      for (final e in group.dayExpense.entries)
        '净支出 ${c.privacyMasked ? '****' : formatMoney(e.value, currency: e.key)}',
      for (final e in group.dayRefund.entries)
        '退款 ${c.privacyMasked ? '****' : formatMoney(e.value, currency: e.key)}',
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: Row(
        children: [
          Text(group.headerLabel, style: t.labelLg),
          const SizedBox(width: 8),
          if (summaryParts.isNotEmpty)
            Expanded(
              child: Text(
                summaryParts.join(' · '),
                style: t.labelSm.copyWith(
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
                if (i > 0) Divider(height: 1, thickness: 1.2, color: t.divider),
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
                child: Text('检测到长时间未同步，正在为您校准账本数据；本机未上传的账单已安全保留，校准后自动上传'),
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
    final c = widget.controller;
    final row = item.row;
    return TreazureTransactionRow(
      item: item,
      readOnly: readOnly,
      privacyMasked: c.privacyMasked,
      actorName: row.createdByName ?? c.currentDisplayName,
      isSharedBook: (c.activeBookEntry?.memberCount ?? 1) > 1,
      showSyncBadges: false,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              TransactionDetailPage(controller: c, transactionId: row.id),
        ),
      ),
    );
  }
}

class _BudgetEditorSheet extends StatefulWidget {
  const _BudgetEditorSheet({
    required this.controller,
    required this.bookId,
    required this.bookName,
    required this.currency,
    required this.yearMonth,
    required this.selectedMonth,
    required this.currentBudget,
  });

  final TreazureController controller;
  final String bookId;
  final String bookName;
  final String currency;
  final String yearMonth;
  final DateTime selectedMonth;
  final int? currentBudget;

  @override
  State<_BudgetEditorSheet> createState() => _BudgetEditorSheetState();
}

class _BudgetEditorSheetState extends State<_BudgetEditorSheet> {
  late final TextEditingController _ctrl;
  String? _err;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(
      text: widget.currentBudget == null
          ? ''
          : minorUnitsToEditableString(
              widget.currentBudget!,
              currency: widget.currency,
            ),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final raw = _ctrl.text.trim();
    if (raw.isEmpty) {
      setState(() => _saving = true);
      try {
        await widget.controller.setMonthlyBudget(
          widget.bookId,
          null,
          yearMonth: widget.yearMonth,
        );
        if (widget.controller.monthlyBudgetFor(
              widget.bookId,
              yearMonth: widget.yearMonth,
            ) !=
            null) {
          await widget.controller.setMonthlyBudget(widget.bookId, null);
        }
        if (mounted) Navigator.of(context).pop();
      } finally {
        if (mounted) setState(() => _saving = false);
      }
      return;
    }

    final parsed = parseMinorUnitsInput(raw, currency: widget.currency);
    if (parsed == null || parsed <= 0 || parsed > kMaxAmount) {
      setState(() => _err = '请输入有效预算金额');
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.controller.setMonthlyBudget(
        widget.bookId,
        parsed,
        yearMonth: widget.yearMonth,
      );
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: viewInsetsBottom),
      child: TreazureBottomSheetShell(
        containerKey: const Key('ledger_budget_sheet'),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('月度预算', style: t.headlineMd),
              const SizedBox(height: 4),
              Text('仅影响当前账本的本月预算', style: t.bodySm),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
                  border: Border.all(
                    color: t.divider,
                    width: TreazureTheme.strokeHairline,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('账本', style: t.labelSm),
                          const SizedBox(height: 2),
                          Text(
                            widget.bookName,
                            style: t.controlLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('预算月份', style: t.labelSm),
                        const SizedBox(height: 2),
                        Text(
                          '${widget.selectedMonth.year}年${widget.selectedMonth.month}月',
                          style: t.controlLabel.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('ledger_budget_input'),
                controller: _ctrl,
                enabled: !_saving,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: '预算金额（留空即清除）',
                  prefixText: '${currencySpecOf(widget.currency).symbol} ',
                ),
              ),
              if (_err != null) ...[
                const SizedBox(height: 8),
                Text(_err!, style: t.bodySm.copyWith(color: t.coralInk)),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TactileButton(
                      key: const Key('ledger_budget_cancel_button'),
                      label: '取消',
                      variant: TactileButtonVariant.secondary,
                      expanded: true,
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TactileButton(
                      key: const Key('ledger_budget_save_button'),
                      label: _saving ? '保存中…' : '保存预算',
                      expanded: true,
                      onPressed: _saving ? null : _submit,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
