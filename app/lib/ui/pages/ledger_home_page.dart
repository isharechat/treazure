/// 账单流水主页（v1-01 / v1-15 / v1-21 / v1-22）。
///
/// 覆盖：
/// - 账本切换顶栏（个人/共享标识、成员数）
/// - 账本顶部同步状态条（已同步 / 待同步 N 笔 / 弱网退避倒计时 / 只读副本）
/// - 净资产深夜卡（按币种分组）
/// - 按本地日期分组的流水列表（每笔展示归属成员昵称与同步/冲突/无法同步状态角标）
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/money.dart';
import '../../domain/sync/app_terminology.dart';
import '../../domain/sync/pause_reason.dart';
import '../theme/treazure_theme.dart';
import '../widgets/money_widgets.dart';
import '../widgets/tactile_components.dart';
import '../widgets/yaya_illustrations.dart';
import 'book_members_page.dart';
import 'books_management_page.dart';
import 'conflicts_page.dart';
import 'rejected_rows_page.dart';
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

class _LedgerHomePageState extends State<LedgerHomePage> {
  final _searchCtrl = TextEditingController();
  int? _filterTxType;
  String? _filterActorName;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;
    final entry = c.activeBookEntry;
    final book = c.currentBook;
    final syncState = c.currentSyncState;
    final readOnly = c.isReadOnlyBook;

    if (book == null && entry == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(TreazureTheme.spaceLg),
          child: TactileCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const YayaGuardIllustration(
                  scene: YayaScene.calmEmpty,
                  width: 110,
                  height: 84,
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

    final bookName = book?.name ?? entry?.displayName ?? '当前账本';
    final isShared = (entry?.memberCount ?? 1) > 1;
    final views = c.buildTransactionViews(
      filterTxType: _filterTxType,
      filterActorName: _filterActorName,
      searchQuery: _searchCtrl.text,
    );

    // 按本地日期分组
    final grouped = <String, List<TransactionViewItem>>{};
    for (final v in views) {
      final key = localDateKey(v.row.occurredAtMs, v.row.tzOffsetMin);
      grouped.putIfAbsent(key, () => []).add(v);
    }

    final actors = <String>{
      for (final tx in c.activeTransactions)
        tx.createdByName ?? c.currentDisplayName,
    }.toList()..sort();

    final nets = c.netAssetsByCurrency();
    final pendingCount = c.transactions
        .where((tx) => tx.syncStatus == SyncStatus.pending)
        .length;

    return RefreshIndicator(
      onRefresh: () async {
        await c.syncNow();
      },
      child: ListView(
        padding: const EdgeInsets.all(TreazureTheme.spaceMd),
        children: [
          // 顶栏账本切换 + 同步状态条
          Row(
            children: [
              Expanded(
                child: InkWell(
                  key: const Key('ledger_book_switcher'),
                  borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => BooksManagementPage(controller: c),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            bookName,
                            style: t.headlineLg,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.keyboard_arrow_down_rounded),
                      ],
                    ),
                  ),
                ),
              ),
              if (isShared)
                StatusPill(
                  label: '共享 ${entry?.memberCount ?? 1}人',
                  accentColor: t.lavenderSoft,
                  icon: Icons.people_outline,
                  readOnly: readOnly,
                ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: '成员与共享',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => BookMembersPage(controller: c),
                  ),
                ),
                icon: const Icon(Icons.group_outlined),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // 顶部同步状态条（v1-21 / v1-22）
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

          // 净资产深夜卡
          Container(
            padding: const EdgeInsets.all(TreazureTheme.spaceLg),
            decoration: BoxDecoration(
              color: readOnly ? t.readOnlySurface : t.heroNight,
              borderRadius: BorderRadius.circular(TreazureTheme.radiusXl),
              border: Border.all(
                color: readOnly ? t.readOnlyInk : t.ink,
                width: TreazureTheme.strokeRegular,
              ),
              boxShadow: readOnly ? const [] : t.hardLg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      readOnly ? '副本定格净资产' : '净资产',
                      style: t.labelLg.copyWith(
                        color: readOnly
                            ? t.readOnlyInk
                            : const Color(0xFFC4B49F),
                      ),
                    ),
                    const Spacer(),
                    StatusPill(
                      label: readOnly
                          ? '只读副本'
                          : roleLabel(syncState?.role ?? BookRole.owner),
                      accentColor: readOnly ? t.readOnlySurface : t.butter,
                      readOnly: readOnly,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (nets.isEmpty)
                  MoneyText(
                    minorUnits: 0,
                    currency: book?.currency ?? 'CNY',
                    size: MoneySize.xl,
                    color: readOnly ? t.readOnlyInk : const Color(0xFFFAF9F3),
                  )
                else
                  for (final netEntry in nets.entries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: MoneyText(
                        minorUnits: netEntry.value,
                        currency: netEntry.key,
                        size: MoneySize.xl,
                        color: readOnly
                            ? t.readOnlyInk
                            : const Color(0xFFFAF9F3),
                      ),
                    ),
              ],
            ),
          ),
          const SizedBox(height: TreazureTheme.spaceSm),

          // 搜索与筛选（按类型与成员）
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search_rounded),
              hintText: '搜索备注、分类、账户或记账成员',
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      onPressed: () => setState(() => _searchCtrl.clear()),
                      icon: const Icon(Icons.clear_rounded),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                FilterChip(
                  label: const Text('全部'),
                  selected: _filterTxType == null,
                  onSelected: (_) => setState(() => _filterTxType = null),
                ),
                const SizedBox(width: 6),
                FilterChip(
                  label: const Text('支出'),
                  selected: _filterTxType == TxType.expense,
                  onSelected: (_) => setState(
                    () => _filterTxType = _filterTxType == TxType.expense
                        ? null
                        : TxType.expense,
                  ),
                ),
                const SizedBox(width: 6),
                FilterChip(
                  label: const Text('收入'),
                  selected: _filterTxType == TxType.income,
                  onSelected: (_) => setState(
                    () => _filterTxType = _filterTxType == TxType.income
                        ? null
                        : TxType.income,
                  ),
                ),
                const SizedBox(width: 6),
                FilterChip(
                  label: const Text('转账'),
                  selected: _filterTxType == TxType.transfer,
                  onSelected: (_) => setState(
                    () => _filterTxType = _filterTxType == TxType.transfer
                        ? null
                        : TxType.transfer,
                  ),
                ),
                if (actors.length > 1)
                  for (final actor in actors) ...[
                    const SizedBox(width: 6),
                    FilterChip(
                      label: Text(actor),
                      selected: _filterActorName == actor,
                      onSelected: (_) => setState(
                        () => _filterActorName =
                            _filterActorName == actor ? null : actor,
                      ),
                    ),
                  ],
              ],
            ),
          ),
          const SizedBox(height: TreazureTheme.spaceSm),

          if (grouped.isEmpty)
            TactileCard(
              readOnly: readOnly,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('还没有流水记录', style: t.headlineSm),
                        const SizedBox(height: 4),
                        Text(
                          readOnly
                              ? '这本只读副本里暂无流水'
                              : '点下方中间的「记一笔」，离线也能在 3 秒内完成记账',
                          style: t.bodySm,
                        ),
                      ],
                    ),
                  ),
                  const YayaGuardIllustration(
                    scene: YayaScene.calmEmpty,
                    width: 66,
                    height: 50,
                  ),
                ],
              ),
            )
          else
            for (final day in grouped.entries) ...[
              Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 6),
                child: Text(formatDayHeader(day.key), style: t.labelLg),
              ),
              for (final item in day.value) _buildTxCard(context, item, readOnly),
            ],
        ],
      ),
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

    if (c.isGuest) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TactileCard(
          sunken: true,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          onTap: c.isGuest ? widget.onOpenSyncTab : null,
          child: Row(
            children: [
              const Icon(Icons.cloud_off_outlined, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text('当前为本机离线记账，登录账号后可开启云端同步与多人共享', style: t.bodySm),
              ),
            ],
          ),
        ),
      );
    }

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

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TactileCard(
        sunken: true,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            SyncSettleSeal(settled: pendingCount == 0, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                pendingCount == 0
                    ? '云端已同步 · 数据安全'
                    : '待同步 $pendingCount 笔（本机已安全保存）',
                style: t.bodySm,
              ),
            ),
            if (pendingCount > 0)
              TextButton(
                onPressed: c.syncNow,
                child: const Text('点击重试'),
              )
            else
              IconButton(
                tooltip: '立即同步',
                visualDensity: VisualDensity.compact,
                onPressed: c.syncNow,
                icon: const Icon(Icons.sync_rounded, size: 18),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTxCard(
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

    final amountColor = isIncome
        ? t.income
        : (isTransfer ? t.sky : (readOnly ? t.readOnlyInk : t.ink));
    final actorName = row.createdByName ?? c.currentDisplayName;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TactileCard(
        readOnly: readOnly,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => TransactionEditorPage(
              controller: c,
              existing: row,
              onOpenConflict: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ConflictsPage(controller: c),
                  ),
                );
              },
            ),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isTransfer
                    ? t.sky.withValues(alpha: 0.25)
                    : (isIncome ? t.mint.withValues(alpha: 0.35) : t.surfaceSunken),
                borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
                border: Border.all(
                  color: t.ink,
                  width: TreazureTheme.strokeHairline,
                ),
              ),
              child: Icon(
                isTransfer
                    ? Icons.swap_horiz_rounded
                    : categoryIconData(item.categoryIcon ?? 'category'),
                size: 20,
                color: t.ink,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.categoryName ?? '未分类',
                    style: t.labelLg,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isTransfer
                        ? '${item.accountName} → ${item.toAccountName ?? ''}'
                        : item.accountName,
                    style: t.bodySm,
                  ),
                  if (row.note != null && row.note!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      row.note!,
                      style: t.bodySm.copyWith(color: t.inkSoft),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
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
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                MoneyText(
                  minorUnits: isExpense ? -row.amount : row.amount,
                  currency: item.accountCurrency,
                  size: MoneySize.md,
                  signed: isIncome,
                  color: amountColor,
                ),
                if (isTransfer && row.toAmount != null) ...[
                  const SizedBox(height: 2),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('入账 ', style: t.bodySm),
                      MoneyText(
                        minorUnits: row.toAmount!,
                        currency: item.toAccountCurrency ?? item.accountCurrency,
                        size: MoneySize.sm,
                        color: t.inkSoft,
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  actorName,
                  style: t.labelSm.copyWith(color: t.inkSoft),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
