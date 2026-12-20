/// 18 无法同步的账单定位修正页（对齐正式原型 390×869，v1-19）。
///
/// 覆盖：
/// - 顶栏返回方钮 + 无法同步的账单 + 淡红待修正计数胶囊
/// - 淡红故障原因头卡（右上角嘿咻探头，展示原账单金额/时间与已删账户提示）
/// - 同屏内联修正表单：金额（整数最小单位校验）/ 重新选择账户 / 重新选择分类 / 备注
/// - 底部薄荷绿「保存修改并重新同步」+ 白色红字「导出后删除本地记录」（先导出再强确认）
/// - 骨架记录无权上传时，保留导出与撤销本地改动卡片
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../data/local/app_database.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/money.dart';
import '../../domain/sync/app_terminology.dart';
import '../../domain/sync/sync_api.dart';
import '../theme/treazure_theme.dart';
import '../widgets/luo_xiaohei_assets.dart';
import '../widgets/money_widgets.dart';
import '../widgets/tactile_components.dart';
import '../widgets/treazure_plugins.dart';
import '../widgets/yaya_illustrations.dart';

class RejectedRowsPage extends StatefulWidget {
  const RejectedRowsPage({super.key, required this.controller});

  final TreazureController controller;

  @override
  State<RejectedRowsPage> createState() => _RejectedRowsPageState();
}

class _RejectedRowsPageState extends State<RejectedRowsPage> {
  String? _selectedTxId;
  String? _selectedAccountId;
  String? _selectedToAccountId;
  String? _selectedCategoryId;
  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _bindTransaction(LedgerTransaction tx) {
    if (_selectedTxId == tx.id) return;
    final c = widget.controller;
    final activeAccounts = c.activeAccounts;
    final activeCategories = c.activeCategories
        .where(
          (cat) =>
              (tx.txType == TxType.expense &&
                  cat.txType == CategoryTxType.expense) ||
              (tx.txType == TxType.income &&
                  cat.txType == CategoryTxType.income),
        )
        .toList();

    _selectedTxId = tx.id;
    _selectedAccountId = activeAccounts.any((a) => a.id == tx.accountId)
        ? tx.accountId
        : (activeAccounts.isNotEmpty ? activeAccounts.first.id : null);
    _selectedToAccountId =
        tx.txType == TxType.transfer &&
            tx.toAccountId != null &&
            activeAccounts.any((a) => a.id == tx.toAccountId)
        ? tx.toAccountId
        : null;
    _selectedCategoryId =
        tx.categoryId != null &&
            activeCategories.any((cat) => cat.id == tx.categoryId)
        ? tx.categoryId
        : null;

    final accCurrency =
        activeAccounts
            .where((a) => a.id == _selectedAccountId)
            .map((a) => a.currency)
            .firstOrNull ??
        c.currentBook?.currency ??
        'CNY';
    _amountCtrl.text = minorUnitsToEditableString(
      tx.amount,
      currency: accCurrency,
    );
    _noteCtrl.text = tx.note ?? '';
    _error = null;
  }

  Future<void> _saveFix(LedgerTransaction tx, String accCurrency) async {
    final c = widget.controller;
    final activeAccounts = c.activeAccounts;
    final parsed = parseMinorUnitsInput(_amountCtrl.text, currency: accCurrency);
    if (parsed == null || parsed <= 0 || parsed > kMaxAmount) {
      setState(() => _error = '请输入有效且不超过上限的金额');
      return;
    }
    final accId = _selectedAccountId;
    if (accId == null || !activeAccounts.any((a) => a.id == accId)) {
      setState(() => _error = '请先选择一个未删除的有效账户');
      return;
    }
    final toAccountId = tx.txType == TxType.transfer
        ? _selectedToAccountId
        : null;
    if (tx.txType == TxType.transfer) {
      if (toAccountId == null ||
          !activeAccounts.any((a) => a.id == toAccountId)) {
        setState(() => _error = '原转入账户已失效，请重新选择转入账户');
        return;
      }
      if (toAccountId == accId) {
        setState(() => _error = '转入账户不能与转出账户相同，请重新选择');
        return;
      }
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await c.fixRejectedTransaction(
        txId: tx.id,
        amount: parsed,
        accountId: accId,
        toAccountId: toAccountId,
        categoryId: _selectedCategoryId,
        toAmount: tx.toAmount,
        note: _noteCtrl.text.trim(),
      );
      if (mounted) {
        _selectedTxId = null;
        showTreazureToast(context, '已保存修改并重新同步');
      }
    } on SyncApiException catch (e) {
      if (mounted) setState(() => _error = humanizeApiError(e.code, e.message));
    } on Object {
      if (mounted) setState(() => _error = '保存失败，请稍后重试');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _exportAndDeleteTx(LedgerTransaction tx) async {
    final c = widget.controller;
    final csv = await c.exportBookCsv();
    if (!mounted) return;
    await showExportPreviewSheet(
      context,
      title: '导出记录备份',
      subtitle: '复制保存后再确认是否移除这条无法同步的本地记录',
      content: csv,
    );
    if (!mounted) return;
    final confirmed = await showCriticalConfirmDialog(
      context,
      title: '确认删除这条无法同步的本地记录？',
      confirmLabel: '确认删除本地记录',
      cancelLabel: '先保留',
      body: const Text('已为你提供备份导出。删除后仅移除本条问题记录，其余正常账单不受影响。'),
    );
    if (!confirmed || !mounted) return;
    try {
      await c.discardRejectedRow('transactions', tx.id);
      if (mounted) {
        setState(() => _selectedTxId = null);
        showTreazureToast(context, '已删除该本地记录');
      }
    } on SyncApiException catch (e) {
      if (mounted) {
        showTreazureToast(context, humanizeApiError(e.code, e.message));
      }
    } on Object {
      if (mounted) showTreazureToast(context, '删除失败，请稍后重试');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;

    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final txs = c.rejectedTransactions;
        final accs = c.rejectedAccounts;
        final cats = c.rejectedCategories;
        final totalCount = txs.length + accs.length + cats.length;
        final isEmpty = totalCount == 0;

        LedgerTransaction? activeTx;
        if (txs.isNotEmpty) {
          activeTx = txs.where((x) => x.id == _selectedTxId).firstOrNull ??
              txs.first;
          _bindTransaction(activeTx);
        } else {
          _selectedTxId = null;
        }

        return Scaffold(
          backgroundColor: t.canvas,
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                // 顶栏：返回方钮 + 无法同步的账单 + 待修正胶囊
                Row(
                  children: [
                    Tooltip(
                      message: '返回',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => Navigator.of(context).maybePop(),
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
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text('无法同步的账单', style: t.headlineMd)),
                    if (!isEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: t.coralSoft,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: t.coralInk,
                            width: TreazureTheme.strokeHairline,
                          ),
                        ),
                        child: Text(
                          '$totalCount 笔待修正',
                          style: t.labelSm.copyWith(color: t.coralInk),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),

                if (isEmpty)
                  TactileCard(
                    radius: TreazureTheme.radiusXl,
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
                  )
                else ...[
                  if (txs.length > 1) ...[
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (var i = 0; i < txs.length; i++)
                            Padding(
                              padding: const EdgeInsets.only(right: 8, bottom: 8),
                              child: ChoiceChip(
                                label: Text(
                                  txs[i].note?.isNotEmpty == true
                                      ? txs[i].note!
                                      : '问题账单 ${i + 1}',
                                ),
                                selected: activeTx?.id == txs[i].id,
                                onSelected: (_) => setState(() {
                                  _selectedTxId = null;
                                  _bindTransaction(txs[i]);
                                }),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (activeTx != null) _buildInlineTxFixer(context, activeTx),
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
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInlineTxFixer(BuildContext context, LedgerTransaction tx) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;
    final activeAccounts = c.activeAccounts;
    final activeCategories = c.activeCategories
        .where(
          (cat) =>
              (tx.txType == TxType.expense &&
                  cat.txType == CategoryTxType.expense) ||
              (tx.txType == TxType.income &&
                  cat.txType == CategoryTxType.income),
        )
        .toList();

    final origAccount = c.accountById(tx.accountId);
    final accountDeleted =
        origAccount == null || !activeAccounts.any((a) => a.id == tx.accountId);
    final reasonTitle = accountDeleted
        ? '原账户「${origAccount?.name ?? '原账户'}」已删除'
        : rejectedReasonTitle(null, 'transactions');

    final accCurrency =
        activeAccounts
            .where((a) => a.id == _selectedAccountId)
            .map((a) => a.currency)
            .firstOrNull ??
        c.currentBook?.currency ??
        'CNY';
    final signedAmt = tx.txType == TxType.expense ? -tx.amount : tx.amount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 淡红故障头卡（带右上角嘿咻探头）
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              TactileCard(
                radius: TreazureTheme.radiusXl,
                backgroundColor: t.coralSoft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: t.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: t.ink,
                              width: TreazureTheme.strokeHairline,
                            ),
                          ),
                          child: Icon(
                            Icons.receipt_long_outlined,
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
                                tx.note?.isNotEmpty == true
                                    ? tx.note!
                                    : txTypeLabel(tx.txType),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.headlineSm,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                formatMonthDayTime(tx.occurredAtMs),
                                style: t.bodySm,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        MoneyText(
                          minorUnits: signedAmt,
                          currency: accCurrency,
                          size: MoneySize.lg,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(height: 1, color: t.coralInk.withValues(alpha: 0.2)),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          size: 18,
                          color: t.coralInk,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                reasonTitle,
                                style: t.labelLg.copyWith(color: t.coralInk),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '请重新选择账户或核对金额。其余账单仍会正常同步。',
                                style: t.bodySm.copyWith(color: t.inkSoft),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Positioned(
                top: -16,
                right: 18,
                child: IgnorePointer(
                  child: LuoIllustration(
                    asset: LuoAsset.heixiuFront,
                    width: 36,
                    height: 30,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // 内联修正表单卡
        Text('修正这笔账单', style: t.labelLg),
        const SizedBox(height: 8),
        TactileCard(
          radius: TreazureTheme.radiusXl,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('金额（$accCurrency）', style: t.bodySm),
              const SizedBox(height: 6),
              TextField(
                key: const Key('rejected_fix_amount_field'),
                controller: _amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: t.amountMd,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.payments_outlined, size: 20),
                ),
              ),
              const SizedBox(height: 12),
              TreazureDropdownField<String?>(
                key: const Key('rejected_fix_account_dropdown'),
                label: '重新选择账户',
                sheetTitle: '选择归属账户',
                value: activeAccounts.any((a) => a.id == _selectedAccountId)
                    ? _selectedAccountId
                    : null,
                options: [
                  for (final a in activeAccounts)
                    TreazureDropdownOption<String?>(
                      value: a.id,
                      label: '${a.name} (${a.currency})',
                    ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _selectedAccountId = v);
                },
              ),
              if (tx.txType == TxType.transfer) ...[
                const SizedBox(height: 12),
                TreazureDropdownField<String?>(
                  key: const Key('rejected_fix_to_account_dropdown'),
                  label: '重新选择转入账户',
                  sheetTitle: '选择转入账户',
                  value:
                      activeAccounts.any((a) => a.id == _selectedToAccountId)
                      ? _selectedToAccountId
                      : null,
                  options: [
                    for (final a in activeAccounts)
                      if (a.id != _selectedAccountId)
                        TreazureDropdownOption<String?>(
                          value: a.id,
                          label: '${a.name} (${a.currency})',
                        ),
                  ],
                  onChanged: (v) => setState(() => _selectedToAccountId = v),
                ),
              ],
              if (tx.txType != TxType.transfer) ...[
                const SizedBox(height: 12),
                TreazureDropdownField<String?>(
                  label: '重新选择分类（可选）',
                  sheetTitle: '选择账单分类',
                  value: _selectedCategoryId,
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
                  onChanged: (v) => setState(() => _selectedCategoryId = v),
                ),
              ],
              const SizedBox(height: 12),
              Text('备注', style: t.bodySm),
              const SizedBox(height: 6),
              TextField(
                key: const Key('rejected_fix_note_field'),
                controller: _noteCtrl,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.edit_outlined, size: 19),
                  hintText: '补充或修改备注',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: t.bodySm.copyWith(color: t.coralInk)),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 底部双全宽操作按钮
        TactileButton(
          key: const Key('rejected_fix_save_button'),
          label: _saving ? '保存中…' : '保存修改并重新同步',
          icon: Icons.sync_rounded,
          expanded: true,
          onPressed: _saving ? null : () => _saveFix(tx, accCurrency),
        ),
        const SizedBox(height: 10),
        TactileButton(
          key: const Key('rejected_export_delete_button'),
          label: '导出后删除本地记录',
          icon: Icons.download_outlined,
          variant: TactileButtonVariant.secondary,
          expanded: true,
          onPressed: _saving ? null : () => _exportAndDeleteTx(tx),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _skeletonForbiddenCard(
    BuildContext context, {
    required String entityWire,
    required String rowId,
    required String title,
  }) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TactileCard(
        radius: TreazureTheme.radiusXl,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: t.headlineSm),
            const SizedBox(height: 6),
            Text(rejectedReasonTitle(null, entityWire), style: t.bodySm),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                TactileButton(
                  label: '导出记录',
                  compact: true,
                  variant: TactileButtonVariant.secondary,
                  onPressed: () async {
                    final json = await c.exportRescueJson();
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
                  onPressed: () async {
                    final ok = await showCriticalConfirmDialog(
                      context,
                      title: '确认撤销这条本地改动？',
                      confirmLabel: '确认撤销',
                      body: const Text('撤销后将放弃这条无法上传的结构修改，其余账单不受影响。'),
                    );
                    if (!ok) return;
                    try {
                      await c.discardRejectedRow(entityWire, rowId);
                    } on SyncApiException catch (e) {
                      if (context.mounted) {
                        showTreazureToast(
                          context,
                          humanizeApiError(e.code, e.message),
                        );
                      }
                    } on Object {
                      if (context.mounted) {
                        showTreazureToast(context, '撤销失败，请稍后重试');
                      }
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
