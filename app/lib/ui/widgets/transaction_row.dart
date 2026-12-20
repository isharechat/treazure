/// 公共账单流水行组件（对齐官方 Figma 明细 `node 3:2`）：
/// 供「01 明细」「06 账单/退款详情关联入口」「07 搜索与筛选」统一复用。
///
/// 统一约定：
/// - 左侧：分类/退款/转账圆角图标；
/// - 中间首行：一级·二级分类（无二级不造）；原支出有退款时退款标签紧跟分类后；
/// - 中间次行：仅纯文字备注；无备注时不占行，首行在行内垂直居中；
/// - 右侧：上方金额、下方账户；转账保留双方账户（转出 → 转入）与跨币种金额语义；
/// - 退款行：按到账时间独立排序，标题固定「退款」，整行弱化灰阶，金额无 `+` 且不计入收入。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/category_appearance.dart';
import '../../domain/ledger/money.dart';
import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';
import 'money_widgets.dart';

class TreazureTransactionRow extends StatelessWidget {
  const TreazureTransactionRow({
    super.key,
    required this.item,
    required this.readOnly,
    required this.privacyMasked,
    required this.actorName,
    this.isSharedBook = false,
    this.showFullDate = false,
    this.useHeroIcon = true,
    this.showSyncBadges = false,
    this.onTap,
  });

  final TransactionViewItem item;
  final bool readOnly;
  final bool privacyMasked;
  final String actorName;
  final bool isSharedBook;
  final bool showFullDate;
  final bool useHeroIcon;
  final bool showSyncBadges;
  final VoidCallback? onTap;

  String _resolvePrimaryTitle({
    required bool isRefund,
    required bool isTransfer,
  }) {
    if (isRefund) return '退款';
    if (isTransfer) return '转账';
    final parent = item.parentCategoryName?.trim();
    final leaf = item.leafCategoryName?.trim();
    if (parent != null && parent.isNotEmpty) {
      if (leaf != null && leaf.isNotEmpty) {
        return '$parent·$leaf';
      }
      return parent;
    }
    final fallback = item.categoryName?.trim();
    if (fallback != null && fallback.isNotEmpty) {
      return fallback;
    }
    return '未分类';
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final row = item.row;
    final isRefund = item.isRefund;
    final isExpense = row.txType == TxType.expense;
    final isIncome = row.txType == TxType.income && !isRefund;
    final isTransfer = row.txType == TxType.transfer;

    final mutedInk = readOnly ? t.readOnlyInk : t.inkSoft;
    final titleColor = readOnly || isRefund ? mutedInk : t.ink;
    final noteColor = readOnly
        ? t.readOnlyInk
        : (isRefund ? t.inkSoft.withValues(alpha: 0.88) : t.inkSoft);
    final accountColor = readOnly
        ? t.readOnlyInk
        : (isRefund ? t.inkSoft.withValues(alpha: 0.88) : t.inkSoft);

    final candyBg = readOnly
        ? t.readOnlySurface
        : (isRefund
              ? t.surfaceSunken
              : (isTransfer
                    ? t.lavender
                    : categoryCandyColor(
                        item.categoryColorHex,
                        item.categoryIcon,
                      )));

    final primaryTitle = _resolvePrimaryTitle(
      isRefund: isRefund,
      isTransfer: isTransfer,
    );
    final trimmedNote = row.note?.trim() ?? '';
    final hasNote = trimmedNote.isNotEmpty;
    final dateLabel = showFullDate && item.localDate.trim().isNotEmpty
        ? item.localDate.trim()
        : null;
    final actorLabel = isSharedBook && actorName.trim().isNotEmpty
        ? '记录人 · ${actorName.trim()}'
        : null;
    final accountLabel = isTransfer
        ? '${item.accountName} → ${item.toAccountName ?? ''}'
        : item.accountName;

    final refundBadgeLabel = !isRefund
        ? (item.isFullyRefunded
              ? '全额退款'
              : (item.isPartiallyRefunded
                    ? '已退 ${privacyMasked ? '****' : formatMoney(item.refundedAmount, currency: item.accountCurrency)}'
                    : null))
        : null;

    final iconBox = Container(
      key: Key('tx_row_icon_${row.id}'),
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: candyBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: readOnly
              ? t.readOnlyInk
              : (isRefund ? t.inkSoft.withValues(alpha: 0.45) : t.ink),
          width: isRefund ? 1.2 : 1.6,
        ),
      ),
      child: Icon(
        isRefund
            ? Icons.replay_rounded
            : (isTransfer
                  ? Icons.currency_exchange_rounded
                  : categoryIconData(item.categoryIcon ?? 'category')),
        size: 19,
        color: readOnly
            ? t.readOnlyInk
            : (isRefund ? t.inkSoft : t.onAccentInk),
      ),
    );

    final Widget amountWidget;
    if (privacyMasked) {
      amountWidget = Text(
        '****',
        key: Key('tx_row_amount_${row.id}'),
        style: t.amountList.copyWith(color: titleColor),
      );
    } else if (isTransfer && row.toAmount != null) {
      amountWidget = Column(
        key: Key('tx_row_amount_${row.id}'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          MoneyText(
            minorUnits: row.amount,
            currency: item.accountCurrency,
            size: MoneySize.list,
            color: readOnly ? t.readOnlyInk : t.ink,
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('→ ', style: t.labelSm.copyWith(color: mutedInk)),
              MoneyText(
                minorUnits: row.toAmount!,
                currency: item.toAccountCurrency ?? item.accountCurrency,
                size: MoneySize.list,
                color: readOnly ? t.readOnlyInk : t.inkSoft,
              ),
            ],
          ),
        ],
      );
    } else if (isRefund) {
      amountWidget = MoneyText(
        key: Key('tx_row_amount_${row.id}'),
        minorUnits: row.amount,
        currency: item.accountCurrency,
        size: MoneySize.list,
        signed: false,
        color: mutedInk,
      );
    } else if (isExpense) {
      final netUnits = item.hasRefund ? item.netExpenseAmount : row.amount;
      amountWidget = MoneyText(
        key: Key('tx_row_amount_${row.id}'),
        minorUnits: netUnits == 0 ? 0 : -netUnits,
        currency: item.accountCurrency,
        size: MoneySize.list,
        signed: false,
        color: readOnly
            ? t.readOnlyInk
            : (item.isFullyRefunded ? t.inkSoft : t.ink),
      );
    } else {
      amountWidget = MoneyText(
        key: Key('tx_row_amount_${row.id}'),
        minorUnits: row.amount,
        currency: item.accountCurrency,
        size: MoneySize.list,
        signed: isIncome,
        color: readOnly ? t.readOnlyInk : (isIncome ? t.income : t.ink),
      );
    }

    final title = Text(
      primaryTitle,
      key: Key('tx_row_title_${row.id}'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: t.listTitle.copyWith(color: titleColor),
    );
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            useHeroIcon
                ? TreazureHeroIcon(tag: 'tx_icon_${row.id}', child: iconBox)
                : iconBox,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (refundBadgeLabel == null)
                    title
                  else
                    LayoutBuilder(
                      builder: (context, box) {
                        return Row(
                          children: [
                            Flexible(child: title),
                            const SizedBox(width: 5),
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: box.maxWidth * .5,
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: DecoratedBox(
                                  key: Key('tx_row_refund_badge_${row.id}'),
                                  decoration: BoxDecoration(
                                    color: readOnly
                                        ? t.readOnlySurface
                                        : (t.isDark
                                              ? t.mint.withValues(alpha: 0.22)
                                              : t.softMint),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    child: Text(
                                      refundBadgeLabel,
                                      style: t.labelSm.copyWith(
                                        color: readOnly
                                            ? t.readOnlyInk
                                            : t.mintInk,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  if (hasNote) ...[
                    const SizedBox(height: 2),
                    Text(
                      trimmedNote,
                      key: Key('tx_row_note_${row.id}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodySm.copyWith(color: noteColor),
                    ),
                  ],
                  if (dateLabel != null || actorLabel != null) ...[
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        if (dateLabel != null)
                          Flexible(
                            child: Text(
                              dateLabel,
                              key: Key('tx_row_date_${row.id}'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.labelSm.copyWith(color: noteColor),
                            ),
                          ),
                        if (dateLabel != null && actorLabel != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              '·',
                              style: t.labelSm.copyWith(color: noteColor),
                            ),
                          ),
                        if (actorLabel != null)
                          Flexible(
                            child: Text(
                              actorLabel,
                              key: Key('tx_row_actor_${row.id}'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.labelSm.copyWith(color: noteColor),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 118),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: amountWidget,
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          accountLabel,
                          key: Key('tx_row_account_${row.id}'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: t.labelSm.copyWith(color: accountColor),
                        ),
                      ),
                      if (showSyncBadges &&
                          row.syncStatus != SyncStatus.synced) ...[
                        const SizedBox(width: 4),
                        Icon(
                          switch (row.syncStatus) {
                            SyncStatus.conflict => Icons.warning_amber_rounded,
                            SyncStatus.rejected => Icons.error_outline_rounded,
                            _ => Icons.cloud_upload_outlined,
                          },
                          key: Key('tx_row_sync_badge_${row.id}'),
                          size: 13,
                          color:
                              (row.syncStatus == SyncStatus.rejected ||
                                  row.syncStatus == SyncStatus.conflict)
                              ? t.coralInk
                              : t.inkSoft,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
