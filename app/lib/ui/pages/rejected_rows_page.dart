/// 无法同步账单定位修正页（v1-19）。
///
/// 覆盖：
/// - 单笔内容校验失败定位修改（如超上限金额）
/// - 原关联账户或分类已被所有者删除时，保留金额与备注并在同屏重新归类
/// - 成员无权改动骨架记录时，提供导出或撤销本地改动（绝不阻塞其余正常账单）
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../data/local/app_database.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/money.dart';
import '../../domain/sync/app_terminology.dart';
import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';
import '../widgets/money_widgets.dart';
import '../widgets/tactile_components.dart';
import '../widgets/treazure_plugins.dart';
import '../widgets/yaya_illustrations.dart';

class RejectedRowsPage extends StatelessWidget {
  const RejectedRowsPage({super.key, required this.controller});

  final TreazureController controller;

  Future<void> _openFixSheet(
    BuildContext context,
    LedgerTransaction tx,
  ) async {
    final activeAccounts = controller.activeAccounts;
    final activeCategories = controller.activeCategories
        .where(
          (cat) =>
              (tx.txType == TxType.expense &&
                  cat.txType == CategoryTxType.expense) ||
              (tx.txType == TxType.income &&
                  cat.txType == CategoryTxType.income),
        )
        .toList();

    var selectedAccountId = activeAccounts.any((a) => a.id == tx.accountId)
        ? tx.accountId
        : (activeAccounts.isNotEmpty ? activeAccounts.first.id : tx.accountId);
    String? selectedCategoryId =
        tx.categoryId != null &&
            activeCategories.any((c) => c.id == tx.categoryId)
        ? tx.categoryId
        : null;
    final accCurrency = activeAccounts
        .where((a) => a.id == selectedAccountId)
        .map((a) => a.currency)
        .firstOrNull ??
        'CNY';
    final amountCtrl = TextEditingController(
      text: minorUnitsToEditableString(tx.amount, currency: accCurrency),
    );
    final noteCtrl = TextEditingController(text: tx.note ?? '');
    String? error;

    await showTreazureModalSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setState) {
          final t = TreazureTheme.of(sheetCtx);
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + 16,
              ),
              child: TactileCard(
                radius: TreazureTheme.radiusXl,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('定位修正这笔账单', style: t.headlineMd),
                    const SizedBox(height: 6),
                    Text(
                      '金额和备注已完整保留，修正后将自动重新上传。',
                      style: t.bodySm,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('rejected_fix_amount_field'),
                      controller: amountCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: '金额（$accCurrency）',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TreazureDropdownField<String?>(
                      key: const Key('rejected_fix_account_dropdown'),
                      label: '重新选择账户',
                      sheetTitle: '选择归属账户',
                      value: activeAccounts.any(
                            (a) => a.id == selectedAccountId,
                          )
                          ? selectedAccountId
                          : null,
                      options: [
                        for (final a in activeAccounts)
                          TreazureDropdownOption<String?>(
                            value: a.id,
                            label: '${a.name} (${a.currency})',
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => selectedAccountId = v);
                      },
                    ),
                    if (tx.txType != TxType.transfer) ...[
                      const SizedBox(height: 10),
                      TreazureDropdownField<String?>(
                        label: '重新选择分类（可选）',
                        sheetTitle: '选择账单分类',
                        value: selectedCategoryId,
                        options: [
                          const TreazureDropdownOption<String?>(
                            value: null,
                            label: '未分类',
                          ),
                          for (final cat in activeCategories)
                            TreazureDropdownOption<String?>(
                              value: cat.id,
                              label: cat.name,
                            ),
                        ],
                        onChanged: (v) =>
                            setState(() => selectedCategoryId = v),
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextField(
                      controller: noteCtrl,
                      decoration: const InputDecoration(labelText: '备注'),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 8),
                      Text(error!, style: t.bodySm.copyWith(color: t.coralInk)),
                    ],
                    const SizedBox(height: 14),
                    TactileButton(
                      key: const Key('rejected_fix_save_button'),
                      label: '保存修改并重新同步',
                      expanded: true,
                      onPressed: () async {
                        final parsed = parseMinorUnitsInput(
                          amountCtrl.text,
                          currency: accCurrency,
                        );
                        if (parsed == null ||
                            parsed <= 0 ||
                            parsed > kMaxAmount) {
                          setState(() => error = '请输入有效且不超过上限的金额');
                          return;
                        }
                        if (!activeAccounts.any(
                          (a) => a.id == selectedAccountId,
                        )) {
                          setState(() => error = '请先选择一个未删除的有效账户');
                          return;
                        }
                        await controller.fixRejectedTransaction(
                          txId: tx.id,
                          amount: parsed,
                          accountId: selectedAccountId,
                          toAccountId: tx.toAccountId,
                          categoryId: selectedCategoryId,
                          toAmount: tx.toAmount,
                          note: noteCtrl.text.trim(),
                        );
                        if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                      },
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final txs = controller.rejectedTransactions;
        final accs = controller.rejectedAccounts;
        final cats = controller.rejectedCategories;
        final isEmpty = txs.isEmpty && accs.isEmpty && cats.isEmpty;

        return Scaffold(
          appBar: AppBar(title: const Text('无法同步的账单')),
          body: isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(TreazureTheme.spaceLg),
                    child: TactileCard(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const YayaGuardIllustration(
                            scene: YayaScene.calmEmpty,
                            width: 96,
                            height: 72,
                          ),
                          const SizedBox(height: 10),
                          Text('没有卡住的账单', style: t.headlineSm),
                          const SizedBox(height: 4),
                          Text('全部账单都能正常同步到云端', style: t.bodySm),
                        ],
                      ),
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(TreazureTheme.spaceMd),
                  children: [
                    StickyBanner(
                      title: '单笔问题已隔离，其余正常账单照常同步',
                      subtitle: '你可以逐条修正归类或导出后撤销，不会影响账本其他记录。',
                      accentColor: t.butter,
                      icon: Icons.shield_outlined,
                    ),
                    for (final tx in txs) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: TactileCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  StatusPill(
                                    label: txTypeLabel(tx.txType),
                                    accentColor: t.coralSoft,
                                  ),
                                  const Spacer(),
                                  MoneyText(
                                    minorUnits: tx.amount,
                                    currency:
                                        controller.currentBook?.currency ??
                                        'CNY',
                                    size: MoneySize.md,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                rejectedReasonTitle(null, 'transactions'),
                                style: t.bodyMd,
                              ),
                              if (tx.note != null && tx.note!.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text('备注：${tx.note}', style: t.bodySm),
                              ],
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  TactileButton(
                                    key: Key('rejected_fix_btn_${tx.id}'),
                                    label: '一键定位修正',
                                    compact: true,
                                    onPressed: () => _openFixSheet(context, tx),
                                  ),
                                  TactileButton(
                                    label: '导出后删除本地记录',
                                    compact: true,
                                    variant: TactileButtonVariant.secondary,
                                    onPressed: () async {
                                      final csv = await controller
                                          .exportBookCsv();
                                      if (context.mounted) {
                                        await showExportPreviewSheet(
                                          context,
                                          title: '导出记录备份',
                                          subtitle: '复制保存后再决定是否移除这条本地记录',
                                          content: csv,
                                        );
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    for (final acc in accs)
                      _skeletonForbiddenCard(
                        context,
                        entityWire: 'accounts',
                        rowId: acc.id,
                        title: '账户「${acc.name}」改动无法上传',
                      ),
                    for (final cat in cats)
                      _skeletonForbiddenCard(
                        context,
                        entityWire: 'categories',
                        rowId: cat.id,
                        title: '分类「${cat.name}」改动无法上传',
                      ),
                  ],
                ),
        );
      },
    );
  }

  Widget _skeletonForbiddenCard(
    BuildContext context, {
    required String entityWire,
    required String rowId,
    required String title,
  }) {
    final t = TreazureTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TactileCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: t.headlineSm),
            const SizedBox(height: 6),
            Text(rejectedReasonTitle(null, entityWire), style: t.bodySm),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                TactileButton(
                  label: '导出记录',
                  compact: true,
                  variant: TactileButtonVariant.secondary,
                  onPressed: () async {
                    final json = await controller.exportRescueJson();
                    if (context.mounted) {
                      await showExportPreviewSheet(
                        context,
                        title: '导出本地改动',
                        subtitle: '可保留备份后再撤销',
                        content: json,
                      );
                    }
                  },
                ),
                TactileButton(
                  label: '撤销本地改动',
                  compact: true,
                  variant: TactileButtonVariant.danger,
                  onPressed: () =>
                      controller.discardRejectedRow(entityWire, rowId),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
