/// 06 账单 / 退款详情页（共用模板）：
/// - 移除详情同步状态胶囊；
/// - 退款与原支出共用同一摘要卡与属性明细模板；
/// - 原支出显示净支出与已退/全额退款标记；退款显示灰色金额且不带 `+`；
/// - 关联入口（关联退款 / 关联原账单）复用同款 `TreazureTransactionRow` 流水行。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../data/local/app_database.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/ledger_exceptions.dart';
import '../../domain/ledger/category_appearance.dart';
import '../../domain/ledger/money.dart';
import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';
import '../widgets/book_input_selector_bar.dart';
import '../widgets/note_image_sheet.dart';
import '../widgets/money_widgets.dart';
import '../widgets/tactile_components.dart';
import '../widgets/transaction_row.dart';
import '../widgets/treazure_plugins.dart';
import 'conflicts_page.dart';
import 'rejected_rows_page.dart';
import 'transaction_editor_page.dart';

class TransactionDetailPage extends StatefulWidget {
  const TransactionDetailPage({
    super.key,
    required this.controller,
    required this.transactionId,
    this.returnToId,
  });

  final TreazureController controller;
  final String transactionId;
  final String? returnToId;

  @override
  State<TransactionDetailPage> createState() => _TransactionDetailPageState();
}

class _TransactionDetailPageState extends State<TransactionDetailPage> {
  bool _deleting = false;

  Future<void> _openRefundSheet(TransactionViewItem item) async {
    final c = widget.controller;
    final row = item.row;
    final isCurrentBook =
        c.activeBookId != null && row.bookId == c.activeBookId;
    if (c.isReadOnlyBook || !isCurrentBook) return;
    if (row.syncStatus == SyncStatus.conflict) return;
    final remaining = item.refundableRemaining;
    if (remaining <= 0) return;

    final currency = item.accountCurrency;
    final sameCurrencyAccounts = c.activeAccounts
        .where((a) => a.currency == currency)
        .toList(growable: false);
    if (sameCurrencyAccounts.isEmpty) {
      showTreazureToast(context, '没有可用的同币种收款账户');
      return;
    }

    final initialAccountId =
        sameCurrencyAccounts.any((a) => a.id == row.accountId)
        ? row.accountId
        : sameCurrencyAccounts.first.id;

    final saved = await showTreazureModalSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      builder: (_) => _RefundEditorSheet(
        mode: _RefundSheetMode.create,
        controller: c,
        originalTxId: row.id,
        maxAmount: remaining,
        initialAmount: remaining,
        currency: currency,
        accounts: sameCurrencyAccounts,
        initialAccountId: initialAccountId,
      ),
    );
    if (saved == true && mounted) {
      showTreazureToast(context, '已记录退款');
    }
  }

  Future<void> _openEditRefundSheet(TransactionViewItem item) async {
    final c = widget.controller;
    final row = item.row;
    final isCurrentBook =
        c.activeBookId != null && row.bookId == c.activeBookId;
    if (c.isReadOnlyBook || !isCurrentBook) return;
    if (row.syncStatus == SyncStatus.conflict) return;

    final original = c.originalTransactionForRefund(item);
    if (original == null ||
        original.row.isDeleted ||
        original.row.bookId != c.activeBookId) {
      showTreazureToast(context, '关联原支出账单已删除，无法编辑退款');
      return;
    }
    if (original.row.syncStatus == SyncStatus.conflict) {
      showTreazureToast(context, '关联原支出账单存在未合并冲突，请先处理冲突');
      return;
    }

    final currency = original.accountCurrency;
    final sameCurrencyAccounts = c.activeAccounts
        .where((a) => a.currency == currency)
        .toList(growable: false);
    if (sameCurrencyAccounts.isEmpty) {
      showTreazureToast(context, '没有可用的同币种收款账户');
      return;
    }

    final maxAllowed = c.maxEditableRefundAmount(item);
    final initialAccountId =
        sameCurrencyAccounts.any((a) => a.id == row.accountId)
        ? row.accountId
        : sameCurrencyAccounts.first.id;

    final saved = await showTreazureModalSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      builder: (_) => _RefundEditorSheet(
        mode: _RefundSheetMode.edit,
        controller: c,
        originalTxId: original.row.id,
        editingRefundId: row.id,
        maxAmount: maxAllowed,
        initialAmount: row.amount,
        initialArrivedAt: DateTime.fromMillisecondsSinceEpoch(row.occurredAtMs),
        initialNote: row.note ?? '',
        currency: currency,
        accounts: sameCurrencyAccounts,
        initialAccountId: initialAccountId,
      ),
    );
    if (saved == true && mounted) {
      showTreazureToast(context, '已更新退款');
    }
  }

  Future<void> _openDuplicateRefundSheet(TransactionViewItem item) async {
    final c = widget.controller;
    final row = item.row;
    final isCurrentBook =
        c.activeBookId != null && row.bookId == c.activeBookId;
    if (c.isReadOnlyBook || !isCurrentBook) return;

    final original = c.originalTransactionForRefund(item);
    if (original == null ||
        original.row.isDeleted ||
        original.row.bookId != c.activeBookId) {
      showTreazureToast(context, '关联原支出账单已删除，无法复制再记');
      return;
    }
    if (original.row.syncStatus == SyncStatus.conflict) {
      showTreazureToast(context, '关联原支出账单存在未合并冲突，请先处理冲突');
      return;
    }

    final currency = original.accountCurrency;
    final sameCurrencyAccounts = c.activeAccounts
        .where((a) => a.currency == currency)
        .toList(growable: false);
    if (sameCurrencyAccounts.isEmpty) {
      showTreazureToast(context, '没有可用的同币种收款账户');
      return;
    }

    final initialAccountId =
        sameCurrencyAccounts.any((a) => a.id == row.accountId)
        ? row.accountId
        : sameCurrencyAccounts.first.id;

    final saved = await showTreazureModalSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      builder: (_) => _RefundEditorSheet(
        mode: _RefundSheetMode.duplicate,
        controller: c,
        originalTxId: original.row.id,
        maxAmount: original.refundableRemaining,
        initialAmount: row.amount,
        initialArrivedAt: DateTime.now(),
        initialNote: row.note ?? '',
        currency: currency,
        accounts: sameCurrencyAccounts,
        initialAccountId: initialAccountId,
      ),
    );
    if (saved == true && mounted) {
      showTreazureToast(context, '已记录退款');
    }
  }

  Future<void> _deleteTx(TransactionViewItem item) async {
    final c = widget.controller;
    final row = item.row;
    final isCurrentBook =
        c.activeBookId != null && row.bookId == c.activeBookId;
    if (c.isReadOnlyBook || !isCurrentBook) return;
    final user = c.currentUserId;
    final noun = item.isRefund ? '退款记录' : '账单';
    if (row.syncStatus == SyncStatus.conflict) {
      await showCriticalConfirmDialog(
        context,
        title: '这笔$noun有两个版本待确认',
        dangerous: false,
        confirmLabel: '去并排查看合并',
        cancelLabel: '知道了',
        body: Text('冲突处理前不能直接删除这笔$noun，请先到并排对比页确认保留哪个版本。'),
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
      title: isOthersRecord
          ? '确认删除他人记的$noun？'
          : item.isRefund
          ? '确认删除这笔退款记录？'
          : '确认删除这条账单吗？',
      confirmLabel: '确认删除',
      cancelLabel: '取消',
      body: isOthersRecord
          ? Text('这笔$noun由「${row.createdByName ?? '成员'}」记录。其他成员也会看到变化。')
          : null,
    );
    if (!ok || !mounted || _deleting || c.activeBookId != row.bookId) return;
    setState(() => _deleting = true);
    try {
      await c.softDeleteTransaction(row.id);
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final messenger = ScaffoldMessenger.of(context);
      if (Navigator.of(context).canPop()) Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text('已删除$noun'),
          action: SnackBarAction(
            label: '撤销',
            onPressed: () async {
              try {
                if (c.activeBookId != row.bookId ||
                    c.currentUserId != user ||
                    c.isReadOnlyBook) {
                  throw const LedgerValidationException('请先打开原账本再恢复');
                }
                await c.restoreTransaction(row.id);
              } on Object catch (error) {
                if (messenger.mounted) {
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        error is LedgerValidationException
                            ? error.message
                            : '恢复失败，请检查账本权限后重试',
                      ),
                    ),
                  );
                }
              }
            },
          ),
        ),
      );
    } on Object {
      if (mounted) showTreazureToast(context, '删除失败，请检查账本权限后重试');
    } finally {
      if (mounted) setState(() => _deleting = false);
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
        final isCurrentBook =
            c.activeBookId != null && row.bookId == c.activeBookId;
        final readOnly =
            c.isReadOnlyBook || !isCurrentBook || row.isDeleted || _deleting;
        final isRefund = item.isRefund;
        final isExpense = row.txType == TxType.expense;
        final isIncome = row.txType == TxType.income && !isRefund;
        final isTransfer = row.txType == TxType.transfer;
        final canEdit = !readOnly && row.syncStatus != SyncStatus.conflict;
        final canRefund =
            !readOnly &&
            isExpense &&
            !isRefund &&
            row.syncStatus != SyncStatus.conflict &&
            item.refundableRemaining > 0;
        final isSharedBook = (c.activeBookEntry?.memberCount ?? 1) > 1;
        final actorName = row.createdByName ?? c.currentDisplayName;
        final activeRole = isCurrentBook
            ? (c.currentSyncState?.role ?? c.activeBookEntry?.role)
            : null;
        final roleLabel = !isCurrentBook || c.isGuest
            ? null
            : (readOnly
                  ? '只读副本'
                  : (activeRole == BookRole.owner && c.isOwner
                        ? '所有者'
                        : (activeRole == BookRole.editor ? '成员' : null)));
        final actorDisplay =
            roleLabel != null &&
                (row.createdBy == null || row.createdBy == c.currentUserId)
            ? '$actorName · $roleLabel'
            : actorName;
        final candyBg = isRefund
            ? t.surfaceSunken
            : (isTransfer
                  ? t.lavenderSoft
                  : categoryCandyColor(
                      item.categoryColorHex,
                      item.categoryIcon,
                    ));

        final relatedRefunds = isExpense && !isRefund
            ? c.refundsForTransaction(row.id)
            : const <TransactionViewItem>[];
        final relatedOriginal = isRefund
            ? c.originalTransactionForRefund(item)
            : null;

        final formattedTime = _formatTransactionTime(row);
        final description = [
          if (row.note?.trim().isNotEmpty == true) row.note!.trim(),
          for (final tag in item.tagsList) '#$tag',
        ].join(' · ');
        final note = Text(description.ifEmpty('无'), style: t.bodyMd);
        final linked = isRefund
            ? [
                if (relatedOriginal != null && !relatedOriginal.row.isDeleted)
                  relatedOriginal,
              ]
            : relatedRefunds;
        final hasSecondaryCategory =
            !isTransfer &&
            item.leafCategoryName != null &&
            item.leafCategoryName!.isNotEmpty;
        final primaryCategoryLabel = isTransfer
            ? '转账'
            : (hasSecondaryCategory
                  ? (item.parentCategoryName ?? (isRefund ? '退款' : '未分类'))
                  : (item.categoryName ?? (isRefund ? '退款' : '未分类')));
        final secondaryCategoryLabel = hasSecondaryCategory
            ? item.leafCategoryName
            : null;

        return Scaffold(
          backgroundColor: t.canvas,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Text(isRefund ? '退款详情' : '账单详情', style: t.headlineSm),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _SquareIconButton(
                            icon: Icons.chevron_left_rounded,
                            tooltip: '返回',
                            onTap: () => Navigator.of(context).maybePop(),
                          ),
                          TactileButton(
                            key: const Key('tx_detail_edit_button'),
                            label: '编辑',
                            compact: true,
                            variant: TactileButtonVariant.secondary,
                            subtle: true,
                            onPressed: canEdit
                                ? () {
                                    if (isRefund) {
                                      _openEditRefundSheet(item);
                                    } else {
                                      showTransactionEditorSheet(
                                        context,
                                        controller: c,
                                        existing: row,
                                        onOpenConflict: () =>
                                            Navigator.of(context).push(
                                              MaterialPageRoute(
                                                builder: (_) => ConflictsPage(
                                                  controller: c,
                                                ),
                                              ),
                                            ),
                                      );
                                    }
                                  }
                                : (row.syncStatus == SyncStatus.conflict
                                      ? () => Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                ConflictsPage(controller: c),
                                          ),
                                        )
                                      : (row.syncStatus == SyncStatus.rejected
                                            ? () => Navigator.of(context).push(
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      RejectedRowsPage(
                                                        controller: c,
                                                      ),
                                                ),
                                              )
                                            : null)),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      children: [
                        // 顶部摘要卡（左分类图标、中一级/二级分类、右金额；无装饰插画，账户/备注等在下方面板展示）
                        _DetailPanel(
                          key: const Key('tx_detail_summary_card'),
                          fill: readOnly || isRefund
                              ? t.surfaceSunken
                              : t.butterLight,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 16,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              TreazureHeroIcon(
                                tag: 'tx_icon_${row.id}',
                                child: Container(
                                  key: const Key('tx_detail_summary_icon'),
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: readOnly
                                        ? t.readOnlySurface
                                        : candyBg,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: readOnly ? t.readOnlyInk : t.ink,
                                      width: TreazureTheme.strokeRegular,
                                    ),
                                  ),
                                  child: Icon(
                                    isRefund
                                        ? Icons.replay_rounded
                                        : (isTransfer
                                              ? Icons.swap_horiz_rounded
                                              : categoryIconData(
                                                  item.categoryIcon ??
                                                      'category',
                                                )),
                                    size: 20,
                                    color: readOnly
                                        ? t.readOnlyInk
                                        : (isRefund
                                              ? t.inkSoft
                                              : t.onAccentInk),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      primaryCategoryLabel,
                                      key: const Key(
                                        'tx_detail_summary_category',
                                      ),
                                      style: t.headlineSm,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (secondaryCategoryLabel != null) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        secondaryCategoryLabel,
                                        key: const Key(
                                          'tx_detail_summary_subcategory',
                                        ),
                                        style: t.bodySm.copyWith(
                                          color: t.inkSoft,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              if (c.privacyMasked)
                                Text('****', style: t.amountLg)
                              else
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth:
                                        MediaQuery.sizeOf(context).width * .41,
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerRight,
                                    child: isRefund
                                        ? MoneyText(
                                            key: const Key('tx_detail_amount'),
                                            minorUnits: row.amount,
                                            currency: item.accountCurrency,
                                            size: MoneySize.lg,
                                            signed: false,
                                            color: readOnly
                                                ? t.readOnlyInk
                                                : t.inkSoft,
                                            textAlign: TextAlign.right,
                                          )
                                        : (isExpense && item.hasRefund)
                                        ? MoneyText(
                                            key: const Key('tx_detail_amount'),
                                            minorUnits:
                                                item.netExpenseAmount == 0
                                                ? 0
                                                : -item.netExpenseAmount,
                                            currency: item.accountCurrency,
                                            size: MoneySize.lg,
                                            signed: false,
                                            color: readOnly
                                                ? t.readOnlyInk
                                                : (item.isFullyRefunded
                                                      ? t.inkSoft
                                                      : t.ink),
                                            textAlign: TextAlign.right,
                                          )
                                        : MoneyText(
                                            key: const Key('tx_detail_amount'),
                                            minorUnits: isExpense
                                                ? -row.amount
                                                : row.amount,
                                            currency: item.accountCurrency,
                                            size: MoneySize.lg,
                                            signed: isIncome,
                                            color: readOnly
                                                ? t.readOnlyInk
                                                : (isIncome ? t.income : t.ink),
                                            textAlign: TextAlign.right,
                                          ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        _DetailPanel(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('交易信息', style: t.headlineSm),
                              const SizedBox(height: 4),
                              _DetailRow(
                                label: isTransfer
                                    ? '资金流向'
                                    : (isRefund ? '到账账户' : '账户'),
                                value: isTransfer
                                    ? '${item.accountName} → ${item.toAccountName ?? ''}'
                                    : item.accountName,
                              ),
                              if (isTransfer && row.toAmount != null)
                                _DetailRow(
                                  label: '转入到账',
                                  value: c.privacyMasked
                                      ? '****'
                                      : formatMoney(
                                          row.toAmount!,
                                          currency:
                                              item.toAccountCurrency ??
                                              item.accountCurrency,
                                        ),
                                ),
                              _DetailRow(
                                label: '账本',
                                value:
                                    c.currentBook?.name ??
                                    c.activeBookEntry?.displayName ??
                                    '默认账本',
                              ),
                              _DetailRow(
                                label: isRefund ? '到账时间' : '时间',
                                value: formattedTime,
                              ),
                              if (isRefund &&
                                  relatedOriginal != null &&
                                  !relatedOriginal.row.isDeleted)
                                _DetailRow(
                                  key: const Key('tx_detail_original_time'),
                                  label: '原账单时间',
                                  value: _formatTransactionTime(
                                    relatedOriginal.row,
                                  ),
                                ),
                              _DetailRow(label: '记录人', value: actorDisplay),
                              if (item.hasRefund)
                                _DetailRow(
                                  label: '退款汇总',
                                  value: c.privacyMasked
                                      ? '****'
                                      : '原支出 ${formatMoney(row.amount, currency: item.accountCurrency)}',
                                ),
                              if (isRefund)
                                const _DetailRow(
                                  label: '流水口径',
                                  value: '退款流水 · 不计入收入',
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        _DetailPanel(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('备注', style: t.headlineSm),
                              const SizedBox(height: 8),
                              if (c.privacyMasked)
                                note
                              else
                                SavedNoteImages(
                                  user: c.currentUserId,
                                  book: row.bookId,
                                  tx: row.id,
                                  version: c.dataVersion,
                                  text: description,
                                  withoutImages: note,
                                ),
                              if (item.receiptText != null ||
                                  item.locationText != null)
                                _DetailRow(
                                  label: '小票与定位',
                                  value: [
                                    ?item.receiptText,
                                    ?item.locationText,
                                  ].join(' · '),
                                ),
                            ],
                          ),
                        ),
                        if (isRefund || linked.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Row(
                            key: const Key('tx_detail_related_section'),
                            children: [
                              Text(
                                isRefund ? '关联原账单' : '退款记录',
                                style: t.labelMd,
                              ),
                              if (!isRefund && linked.isNotEmpty) ...[
                                Text(' · ${linked.length} 笔', style: t.labelMd),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerRight,
                                    child: Text(
                                      c.privacyMasked
                                          ? '累计已退 ****'
                                          : '累计已退 ${formatMoney(item.refundedAmount, currency: item.accountCurrency)}',
                                      style: t.labelMd,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (linked.isEmpty)
                            const _DetailPanel(child: Text('原支出账单已删除或不在当前账本')),
                          for (final related in linked)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: _DetailPanel(
                                padding: EdgeInsets.zero,
                                child: TreazureTransactionRow(
                                  key: Key(
                                    'detail_related_tx_${related.row.id}',
                                  ),
                                  item: related,
                                  readOnly: readOnly,
                                  privacyMasked: c.privacyMasked,
                                  actorName:
                                      related.row.createdByName ??
                                      c.currentDisplayName,
                                  isSharedBook: isSharedBook,
                                  showFullDate: true,
                                  useHeroIcon: false,
                                  onTap: () {
                                    if (widget.returnToId == related.row.id) {
                                      Navigator.of(context).pop();
                                      return;
                                    }
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => TransactionDetailPage(
                                          controller: c,
                                          transactionId: related.row.id,
                                          returnToId: row.id,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                        ],
                        if (isSharedBook && !readOnly)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(
                              '修改或删除这笔记录后，其他共享成员也会看到变化。',
                              style: t.labelSm,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (!readOnly) ...[
                    Divider(color: t.divider, height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Row(
                        children: [
                          if (canRefund) ...[
                            Expanded(
                              child: TactileButton(
                                key: const Key('tx_detail_refund_button'),
                                label: '记退款',
                                variant: TactileButtonVariant.gold,
                                backgroundColor: t.isDark
                                    ? null
                                    : const Color(0xFFF6D972),
                                expanded: true,
                                subtle: true,
                                onPressed: () => _openRefundSheet(item),
                              ),
                            ),
                            const SizedBox(width: 9),
                          ],
                          Expanded(
                            child: TactileButton(
                              key: const Key('tx_detail_duplicate_button'),
                              label: '复制再记',
                              variant: TactileButtonVariant.secondary,
                              expanded: true,
                              subtle: true,
                              onPressed: () async {
                                if (isRefund) {
                                  await _openDuplicateRefundSheet(item);
                                } else {
                                  final saved =
                                      await showTransactionEditorSheet(
                                        context,
                                        controller: c,
                                        duplicateFrom: row,
                                      );
                                  if (saved == true &&
                                      context.mounted &&
                                      ModalRoute.of(context)?.isCurrent ==
                                          true) {
                                    Navigator.of(context).maybePop();
                                  }
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: TactileButton(
                              key: const Key('tx_detail_delete_button'),
                              label: isRefund ? '删除退款' : '删除账单',
                              variant: TactileButtonVariant.danger,
                              backgroundColor: t.isDark
                                  ? null
                                  : const Color(0xFFFDF3F0),
                              expanded: true,
                              subtle: true,
                              onPressed: () => _deleteTx(item),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DetailPanel extends StatelessWidget {
  const _DetailPanel({
    super.key,
    required this.child,
    this.fill,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final Color? fill;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: fill ?? t.surface,
        border: Border.all(color: t.divider),
        borderRadius: BorderRadius.circular(18),
      ),
      child: child,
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
        borderRadius: BorderRadius.circular(19),
        onTap: onTap,
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: t.divider),
          ),
          child: Icon(icon, size: 20, color: t.ink),
        ),
      ),
    );
  }
}

String _formatTransactionTime(LedgerTransaction row) {
  final offsetMin = row.tzOffsetMin ?? DateTime.now().timeZoneOffset.inMinutes;
  final local = DateTime.fromMillisecondsSinceEpoch(row.occurredAtMs);
  final transactionYear = DateTime.fromMillisecondsSinceEpoch(
    row.occurredAtMs + offsetMin * Duration.millisecondsPerMinute,
    isUtc: true,
  ).year;
  final currentYear = DateTime.now()
      .toUtc()
      .add(Duration(minutes: offsetMin))
      .year;
  final timeStr = transactionYear == currentYear
      ? formatMonthDayTime(row.occurredAtMs, tzOffsetMin: offsetMin)
      : formatDateTimeShort(row.occurredAtMs, tzOffsetMin: offsetMin);
  final tzLabel = offsetMin == local.timeZoneOffset.inMinutes
      ? ''
      : ' (UTC${offsetMin < 0 ? '-' : '+'}${offsetMin.abs() ~/ 60}:${(offsetMin.abs() % 60).toString().padLeft(2, '0')})';
  return '$timeStr$tzLabel';
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: t.bodyMd.copyWith(color: t.inkSoft)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(value, style: t.labelLg, textAlign: TextAlign.right),
          ),
        ],
      ),
    );
  }
}

enum _RefundSheetMode { create, edit, duplicate }

class _RefundEditorSheet extends StatefulWidget {
  const _RefundEditorSheet({
    required this.mode,
    required this.controller,
    required this.originalTxId,
    required this.maxAmount,
    required this.initialAmount,
    required this.currency,
    required this.accounts,
    required this.initialAccountId,
    this.editingRefundId,
    this.initialArrivedAt,
    this.initialNote = '',
  });

  final _RefundSheetMode mode;
  final TreazureController controller;
  final String originalTxId;
  final String? editingRefundId;
  final int maxAmount;
  final int initialAmount;
  final DateTime? initialArrivedAt;
  final String initialNote;
  final String currency;
  final List<Account> accounts;
  final String initialAccountId;

  @override
  State<_RefundEditorSheet> createState() => _RefundEditorSheetState();
}

class _RefundEditorSheetState extends State<_RefundEditorSheet> {
  late String _selectedAccountId;
  late DateTime _arrivedAt;
  late String _rawAmount;
  late final TextEditingController _noteCtrl;
  String? _errorText;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _selectedAccountId = widget.initialAccountId;
    _arrivedAt = widget.initialArrivedAt ?? DateTime.now();
    // 仅作草稿预填，不落库；用户确认提交时才写入。
    _rawAmount = widget.initialAmount > 0
        ? minorUnitsToEditableString(
            widget.initialAmount,
            currency: widget.currency,
          )
        : '';
    _noteCtrl = TextEditingController(text: widget.initialNote);
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Account get _selectedAccount => widget.accounts.firstWhere(
    (a) => a.id == _selectedAccountId,
    orElse: () => widget.accounts.first,
  );

  Future<void> _pickDateTime() async {
    final picked = await showTreazureDateTimePicker(
      context,
      initialDateTime: _arrivedAt,
      firstDate: DateTime(2000),
      lastDate: DateTime(DateTime.now().year + 2, 12, 31),
    );
    if (picked == null || !mounted) return;
    setState(() => _arrivedAt = picked);
  }

  Future<void> _pickAccount() async {
    final selected = await showTreazureModalSheet<String>(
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
                  Text('选择退回账户', style: t.headlineMd),
                  const SizedBox(height: 8),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: widget.accounts.length,
                      itemBuilder: (ctx, index) {
                        final acc = widget.accounts[index];
                        return ListTile(
                          leading: Icon(
                            Icons.account_balance_wallet_outlined,
                            color: t.ink,
                          ),
                          title: Text('${acc.name} (${acc.currency})'),
                          trailing: acc.id == _selectedAccountId
                              ? Icon(
                                  Icons.check_circle_rounded,
                                  color: t.mintInk,
                                )
                              : null,
                          onTap: () => Navigator.of(ctx).pop(acc.id),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (selected == null || !mounted) return;
    setState(() {
      _selectedAccountId = selected;
      _errorText = null;
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final c = widget.controller;
    if (c.isReadOnlyBook) return;

    if (widget.maxAmount <= 0) {
      setState(
        () => _errorText = widget.mode == _RefundSheetMode.edit
            ? '当前可退上限为 0，无法保存退款修改'
            : '原账单已全额退款，无法再记退款',
      );
      return;
    }

    final parsed = evaluateAmountExpression(
      _rawAmount,
      currency: widget.currency,
    );
    if (parsed == null || parsed <= 0) {
      setState(() => _errorText = '请输入大于 0 的有效金额');
      return;
    }
    if (parsed > widget.maxAmount) {
      final limitLabel = widget.mode == _RefundSheetMode.edit
          ? '可退上限'
          : '剩余可退金额';
      setState(
        () => _errorText =
            '退款金额不能超过$limitLabel ${formatMoney(widget.maxAmount, currency: widget.currency)}',
      );
      return;
    }

    setState(() {
      _submitting = true;
      _errorText = null;
    });
    try {
      if (widget.mode == _RefundSheetMode.edit) {
        await c.updateRefundTransaction(
          refundTxId: widget.editingRefundId!,
          amount: parsed,
          occurredAtMs: _arrivedAt.toUtc().millisecondsSinceEpoch,
          accountId: _selectedAccountId,
          note: _noteCtrl.text,
        );
      } else {
        await c.createRefundTransaction(
          originalTxId: widget.originalTxId,
          amount: parsed,
          occurredAtMs: _arrivedAt.toUtc().millisecondsSinceEpoch,
          accountId: _selectedAccountId,
          note: _noteCtrl.text,
        );
      }
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        Navigator.of(context).pop(true);
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _errorText = switch (e) {
            LedgerValidationException() => e.message,
            InsufficientRoleException() => '当前权限无法修改退款',
            _ => '退款保存失败，请稍后重试',
          };
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final mediaSize = MediaQuery.sizeOf(context);
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    final softKeyboardOpen = viewInsetsBottom > 0;
    final maxSheetHeight = (mediaSize.height - viewInsetsBottom - 24.0).clamp(
      180.0,
      mediaSize.height * 0.88,
    );
    final now = DateTime.now();
    final time =
        '${_arrivedAt.hour.toString().padLeft(2, '0')}:${_arrivedAt.minute.toString().padLeft(2, '0')}';
    final dateText = DateUtils.isSameDay(now, _arrivedAt)
        ? '今天 $time'
        : _arrivedAt.year == now.year
        ? '${_arrivedAt.month}月${_arrivedAt.day}日 ${_arrivedAt.hour.toString().padLeft(2, '0')}:${_arrivedAt.minute.toString().padLeft(2, '0')}'
        : '${_arrivedAt.year}年${_arrivedAt.month}月${_arrivedAt.day}日 ${_arrivedAt.hour.toString().padLeft(2, '0')}:${_arrivedAt.minute.toString().padLeft(2, '0')}';
    final evaluatedMinor = evaluateAmountExpression(
      _rawAmount,
      currency: widget.currency,
    );
    final sheetTitle = switch (widget.mode) {
      _RefundSheetMode.create => '记退款',
      _RefundSheetMode.edit => '编辑退款',
      _RefundSheetMode.duplicate => '复制再记退款',
    };
    final limitCaption = widget.mode == _RefundSheetMode.edit
        ? '可退上限 ${formatMoney(widget.maxAmount, currency: widget.currency)}'
        : '剩余可退 ${formatMoney(widget.maxAmount, currency: widget.currency)}';
    final confirmLabel = _submitting ? '保存中…' : '保存';
    final quickFullLabel = widget.mode == _RefundSheetMode.edit
        ? '用可退上限'
        : '用剩余金额';

    return PopScope(
      canPop: !_submitting,
      child: AbsorbPointer(
        absorbing: _submitting,
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1.0,
          child: Padding(
            padding: EdgeInsets.only(bottom: viewInsetsBottom),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 520,
                maxHeight: maxSheetHeight,
              ),
              child: Container(
                key: const Key('refund_editor_sheet'),
                width: double.infinity,
                decoration: BoxDecoration(
                  color: t.canvas,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(TreazureTheme.radiusXl),
                  ),
                  border: Border(
                    top: BorderSide(
                      color: t.ink,
                      width: TreazureTheme.strokeRegular,
                    ),
                    left: BorderSide(
                      color: t.ink,
                      width: TreazureTheme.strokeRegular,
                    ),
                    right: BorderSide(
                      color: t.ink,
                      width: TreazureTheme.strokeRegular,
                    ),
                  ),
                  boxShadow: t.hardLg,
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(TreazureTheme.radiusXl - 2),
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: SafeArea(
                      top: false,
                      bottom: !softKeyboardOpen,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // 顶部居中拖柄
                          Padding(
                            padding: const EdgeInsets.only(top: 8, bottom: 4),
                            child: Center(
                              child: Container(
                                key: const Key('refund_drag_handle'),
                                width: 38,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: t.ink.withValues(alpha: 0.25),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            ),
                          ),
                          // 标题行：左「记退款/编辑退款/复制再记退款」，右「剩余可退/可退上限」+ 可访问退出按钮
                          Padding(
                            key: const Key('refund_header_row'),
                            padding: const EdgeInsets.fromLTRB(16, 4, 12, 8),
                            child: Row(
                              children: [
                                Text(
                                  sheetTitle,
                                  key: const Key('refund_sheet_title'),
                                  style: t.headlineMd,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          limitCaption,
                                          key: const Key(
                                            'refund_limit_caption',
                                          ),
                                          style: t.labelMd.copyWith(
                                            color: widget.maxAmount <= 0
                                                ? t.coralInk
                                                : t.inkSoft,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.right,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Semantics(
                                        label: '关闭',
                                        button: true,
                                        enabled: !_submitting,
                                        child: Tooltip(
                                          message: '关闭',
                                          child: InkWell(
                                            key: const Key(
                                              'refund_editor_close_button',
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                            onTap: _submitting
                                                ? null
                                                : () =>
                                                      Navigator.of(context)
                                                          .pop(false),
                                            child: SizedBox(
                                              width: 28,
                                              height: 28,
                                              child: Center(
                                                child: Icon(
                                                  Icons.close_rounded,
                                                  color: t.inkSoft,
                                                  size: 18,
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

                          // 中部表单区：第二行（账户 / 时间 / 用剩余金额）-> 8px -> 备注左+金额右同行 -> 12px(+键盘顶边距16px=28px) -> 第一排按键
                          Flexible(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  BookInputSelectorBar(
                                    key: const Key('refund_selector_wrap'),
                                    pills: [
                                      BookInputSelector(
                                        key: const Key('refund_account_chip'),
                                        label: _selectedAccount.name,
                                        onTap: _submitting
                                            ? null
                                            : _pickAccount,
                                      ),
                                      BookInputSelector(
                                        key: const Key('refund_date_chip'),
                                        label: dateText,
                                        fitText: true,
                                        onTap: _submitting
                                            ? null
                                            : _pickDateTime,
                                      ),
                                      if (widget.maxAmount > 0)
                                        BookInputSelector(
                                          key: const Key('refund_quick_full'),
                                          label: quickFullLabel,
                                          onTap: _submitting
                                              ? null
                                              : () => setState(() {
                                                  _rawAmount =
                                                      minorUnitsToEditableString(
                                                        widget.maxAmount,
                                                        currency:
                                                            widget.currency,
                                                      );
                                                  _errorText = null;
                                                }),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),

                                  // 备注（左）与金额（右）同一行
                                  Container(
                                    key: const Key('refund_note_amount_row'),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: t.surface,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: t.ink,
                                        width: TreazureTheme.strokeRegular,
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Expanded(
                                          child: Container(
                                            key: const Key(
                                              'refund_note_container',
                                            ),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: TextField(
                                                    key: const Key(
                                                      'refund_note_input',
                                                    ),
                                                    controller: _noteCtrl,
                                                    enabled: !_submitting,
                                                    style: t.bodyMd,
                                                    decoration:
                                                        const InputDecoration(
                                                          isDense: true,
                                                          contentPadding:
                                                              EdgeInsets.symmetric(
                                                                vertical: 10,
                                                              ),
                                                          border:
                                                              InputBorder.none,
                                                          enabledBorder:
                                                              InputBorder.none,
                                                          focusedBorder:
                                                              InputBorder.none,
                                                          filled: false,
                                                          hintText: '备注（选填）',
                                                        ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        Container(
                                          width: 1.2,
                                          height: 24,
                                          margin: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                          ),
                                          color: t.divider,
                                        ),
                                        ConstrainedBox(
                                          key: const Key('refund_amount_box'),
                                          constraints: const BoxConstraints(
                                            minWidth: 72,
                                            maxWidth: 152,
                                          ),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            children: [
                                              FittedBox(
                                                fit: BoxFit.scaleDown,
                                                alignment:
                                                    Alignment.centerRight,
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment
                                                          .baseline,
                                                  textBaseline:
                                                      TextBaseline.alphabetic,
                                                  children: [
                                                    Text(
                                                      currencySpecOf(
                                                        widget.currency,
                                                      ).symbol,
                                                      style: t.headlineSm,
                                                    ),
                                                    const SizedBox(width: 2),
                                                    Text(
                                                      _rawAmount.isEmpty
                                                          ? '0'
                                                          : _rawAmount,
                                                      key: const Key(
                                                        'refund_amount_display',
                                                      ),
                                                      style: t.amountLg,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              if ((_rawAmount.contains('+') ||
                                                      _rawAmount.contains(
                                                        '-',
                                                      )) &&
                                                  evaluatedMinor != null)
                                                Text(
                                                  '= ${formatMoney(evaluatedMinor, currency: widget.currency)}',
                                                  style: t.labelSm.copyWith(
                                                    color: t.mintInk,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (_errorText != null) ...[
                                    const SizedBox(height: 8),
                                    Container(
                                      key: const Key('refund_error_banner'),
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: t.coralSoft,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: t.coralInk),
                                      ),
                                      child: Text(
                                        _errorText!,
                                        style: t.labelMd.copyWith(
                                          color: t.coralInk,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),

                          // 复用记一笔 AmountKeypad；系统软键盘弹起时切换紧凑保存条防溢出
                          if (!softKeyboardOpen)
                            AmountKeypad(
                              key: const Key('refund_amount_keypad'),
                              rawInput: _rawAmount,
                              readInput: () => _rawAmount,
                              currency: widget.currency,
                              confirmLabel: confirmLabel,
                              confirmEnabled: !_submitting,
                              onChanged: (next) {
                                setState(() {
                                  _rawAmount = next;
                                  _errorText = null;
                                });
                              },
                              onConfirm: _submit,
                            )
                          else
                            Container(
                              key: const Key('refund_soft_keyboard_bar'),
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                              decoration: BoxDecoration(
                                color: t.surface,
                                border: Border(
                                  top: BorderSide(
                                    color: t.ink,
                                    width: TreazureTheme.strokeHairline,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  TactileButton(
                                    label: '数字键盘',
                                    icon: Icons.dialpad_rounded,
                                    compact: true,
                                    variant: TactileButtonVariant.secondary,
                                    onPressed: () =>
                                        FocusScope.of(context).unfocus(),
                                  ),
                                  const Spacer(),
                                  TactileButton(
                                    key: const Key('refund_confirm_button'),
                                    label: confirmLabel,
                                    compact: true,
                                    onPressed: _submitting ? null : _submit,
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
