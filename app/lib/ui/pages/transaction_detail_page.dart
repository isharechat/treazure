/// P0-1 账单详情页：糖果色分类摘要、同步版本胶囊、小票/定位/标签、复制再记与删除强确认。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/money.dart';
import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';
import '../widgets/money_widgets.dart';
import '../widgets/tactile_components.dart';
import 'conflicts_page.dart';
import 'rejected_rows_page.dart';
import 'transaction_editor_page.dart';

class TransactionDetailPage extends StatefulWidget {
  const TransactionDetailPage({
    super.key,
    required this.controller,
    required this.transactionId,
  });

  final TreazureController controller;
  final String transactionId;

  @override
  State<TransactionDetailPage> createState() => _TransactionDetailPageState();
}

class _TransactionDetailPageState extends State<TransactionDetailPage> {
  Future<void> _deleteTx(TransactionViewItem item) async {
    final c = widget.controller;
    final row = item.row;
    if (c.isReadOnlyBook) return;
    if (row.syncStatus == SyncStatus.conflict) {
      await showCriticalConfirmDialog(
        context,
        title: '这笔账单有两个版本待确认',
        dangerous: false,
        confirmLabel: '去并排查看合并',
        cancelLabel: '知道了',
        body: const Text('冲突处理前不能直接删除这笔账单，请先到并排对比页确认保留哪个版本。'),
      ).then((go) {
        if (go && mounted) {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => ConflictsPage(controller: c)),
          );
        }
      });
      return;
    }

    final isOthersRecord =
        row.createdBy != null && row.createdBy != c.currentUserId;
    final ok = await showCriticalConfirmDialog(
      context,
      title: isOthersRecord ? '确认删除他人记的账单？' : '确认删除这笔账单？',
      confirmLabel: '确认删除',
      cancelLabel: '先不删',
      body: Text(
        isOthersRecord
            ? '这笔账单由「${row.createdByName ?? '成员'}」记录。删除后其他成员会看到这笔账单被删掉。'
            : '删除后该账单会从流水中移除并重算账户余额。',
      ),
    );
    if (!ok || !mounted) return;
    await c.softDeleteTransaction(row.id);
    if (mounted) {
      showTreazureToast(context, '已删除账单');
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;

    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final item = c.transactionViewById(widget.transactionId);
        if (item == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('账单详情')),
            body: const Center(child: Text('未找到该账单记录')),
          );
        }

        final row = item.row;
        final readOnly = c.isReadOnlyBook;
        final isExpense = row.txType == TxType.expense;
        final isIncome = row.txType == TxType.income;
        final isTransfer = row.txType == TxType.transfer;
        final canEdit = !readOnly && row.syncStatus != SyncStatus.conflict;
        final actorName = row.createdByName ?? c.currentDisplayName;
        final candyBg = isTransfer
            ? t.lavenderSoft
            : categoryCandyColor(item.categoryColorHex, item.categoryIcon);

        final (syncLabel, syncAccent, syncIcon) = switch (row.syncStatus) {
          SyncStatus.synced => (
            '✓ 已同步 · v${row.version}',
            t.mint,
            Icons.check_circle_outline_rounded,
          ),
          SyncStatus.pending => (
            '待上传 · 本机已保存',
            t.butter,
            Icons.schedule_rounded,
          ),
          SyncStatus.conflict => (
            '有两个版本待合并',
            t.butter,
            Icons.compare_arrows_rounded,
          ),
          _ => (
            '无法同步需修正',
            t.coralSoft,
            Icons.error_outline_rounded,
          ),
        };

        final offsetMin = row.tzOffsetMin ?? DateTime.now().timeZoneOffset.inMinutes;
        final tzHours = offsetMin ~/ 60;
        final tzSign = tzHours >= 0 ? '+' : '';
        final timeStr =
            '${formatDateTimeShort(row.occurredAtMs, tzOffsetMin: offsetMin)} (UTC$tzSign$tzHours)';

        return Scaffold(
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                // 顶部导航栏
                Row(
                  children: [
                    _SquareIconButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: '返回',
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text('账单详情', style: t.headlineMd),
                    ),
                    TactileButton(
                      key: const Key('tx_detail_edit_button'),
                      label: '编辑',
                      compact: true,
                      variant: canEdit
                          ? TactileButtonVariant.primary
                          : TactileButtonVariant.secondary,
                      onPressed: canEdit
                          ? () => Navigator.of(context).push(
                              TreazureModalPageRoute(
                                builder: (_) => TransactionEditorPage(
                                  controller: c,
                                  existing: row,
                                  onOpenConflict: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => ConflictsPage(controller: c),
                                    ),
                                  ),
                                ),
                              ),
                            )
                          : (row.syncStatus == SyncStatus.conflict
                                ? () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => ConflictsPage(controller: c),
                                    ),
                                  )
                                : (row.syncStatus == SyncStatus.rejected
                                      ? () => Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) => RejectedRowsPage(
                                              controller: c,
                                            ),
                                          ),
                                        )
                                      : null)),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // 中央摘要卡
                TactileCard(
                  radius: TreazureTheme.radiusXl,
                  readOnly: readOnly,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 22,
                  ),
                  child: Column(
                    children: [
                      TreazureHeroIcon(
                        tag: 'tx_icon_${row.id}',
                        child: Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            color: candyBg,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: t.ink,
                              width: TreazureTheme.strokeRegular,
                            ),
                          ),
                          child: Icon(
                            isTransfer
                                ? Icons.swap_horiz_rounded
                                : categoryIconData(item.categoryIcon ?? 'category'),
                            size: 28,
                            color: t.onAccentInk,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        row.note?.trim().isNotEmpty == true
                            ? row.note!.trim()
                            : (item.categoryName ?? '未分类'),
                        style: t.headlineSm,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 6),
                      MoneyText(
                        minorUnits: isExpense ? -row.amount : row.amount,
                        currency: item.accountCurrency,
                        size: MoneySize.xl,
                        signed: isIncome,
                        color: isIncome ? t.income : t.ink,
                        textAlign: TextAlign.center,
                      ),
                      if (isTransfer && row.toAmount != null) ...[
                        const SizedBox(height: 6),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('转入到账 ', style: t.bodySm),
                            MoneyText(
                              minorUnits: row.toAmount!,
                              currency:
                                  item.toAccountCurrency ?? item.accountCurrency,
                              size: MoneySize.md,
                              color: t.income,
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      StatusPill(
                        label: syncLabel,
                        accentColor: syncAccent,
                        icon: syncIcon,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 属性明细卡片
                TactileCard(
                  radius: TreazureTheme.radiusXl,
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _DetailRow(
                        label: '所属账本',
                        value:
                            '${c.currentBook?.name ?? c.activeBookEntry?.displayName ?? '默认账本'} (${c.currentBook?.currency ?? item.accountCurrency})',
                      ),
                      _DetailDivider(color: t.divider),
                      _DetailRow(
                        label: isTransfer
                            ? '资金流向'
                            : (isIncome ? '收款账户' : '支出账户'),
                        value: isTransfer
                            ? '${item.accountName} → ${item.toAccountName ?? ''}'
                            : item.accountName,
                      ),
                      if (!isTransfer) ...[
                        _DetailDivider(color: t.divider),
                        _DetailRow(
                          label: '二级分类',
                          value: item.categoryName ?? '未分类',
                        ),
                      ],
                      _DetailDivider(color: t.divider),
                      _DetailRow(label: '交易时间', value: timeStr),
                      _DetailDivider(color: t.divider),
                      _DetailRow(label: '记录成员', value: actorName),
                      _DetailDivider(color: t.divider),
                      _DetailRow(
                        label: '备注与标签',
                        value: [
                          if (row.note?.trim().isNotEmpty == true)
                            row.note!.trim(),
                          for (final tag in item.tagsList) '#$tag',
                        ].join(' · ').ifEmpty('无'),
                      ),
                      if (item.receiptText != null ||
                          item.locationText != null) ...[
                        _DetailDivider(color: t.divider),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              Text('小票与定位', style: t.bodySm),
                              const Spacer(),
                              Flexible(
                                child: StatusPill(
                                  label: [
                                    if (item.receiptText != null)
                                      '📎 ${item.receiptText}',
                                    if (item.locationText != null)
                                      '📍 ${item.locationText}',
                                  ].join(' · '),
                                  accentColor: t.butter,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // 底部动作：复制再记 + 删除账单
                if (!readOnly)
                  Row(
                    children: [
                      Expanded(
                        child: TactileButton(
                          key: const Key('tx_detail_duplicate_button'),
                          label: '复制再记',
                          variant: TactileButtonVariant.secondary,
                          expanded: true,
                          onPressed: () => Navigator.of(context).pushReplacement(
                            TreazureModalPageRoute(
                              builder: (_) => TransactionEditorPage(
                                controller: c,
                                duplicateFrom: row,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TactileButton(
                          key: const Key('tx_detail_delete_button'),
                          label: '删除账单',
                          variant: TactileButtonVariant.danger,
                          expanded: true,
                          onPressed: () => _deleteTx(item),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SquareIconButton extends StatelessWidget {
  const _SquareIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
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
          child: Icon(icon, size: 20, color: t.ink),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: t.bodySm),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              style: t.labelLg,
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailDivider extends StatelessWidget {
  const _DetailDivider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) =>
      Divider(height: 1, thickness: 1.2, color: color);
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
