/// P1-2 独立账户编辑与期初余额校准页（含已删除账户离线账单迁移卡片）。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../data/local/app_database.dart';
import '../../domain/ledger/ledger_exceptions.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/money.dart';
import '../../domain/sync/app_terminology.dart';
import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';
import '../widgets/luo_xiaohei_assets.dart';
import '../widgets/money_widgets.dart';
import '../widgets/tactile_components.dart';
import '../widgets/treazure_plugins.dart';

class AccountEditorPage extends StatefulWidget {
  const AccountEditorPage({
    super.key,
    required this.controller,
    this.existing,
  });

  final TreazureController controller;
  final Account? existing;

  @override
  State<AccountEditorPage> createState() => _AccountEditorPageState();
}

class _AccountEditorPageState extends State<AccountEditorPage> {
  late TextEditingController _nameCtrl;
  late TextEditingController _balCtrl;
  late String _accountType;
  late String _currency;
  late bool _includeInNet;
  late bool _isNegativeInitial;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    _nameCtrl = TextEditingController(text: ex?.name ?? '');
    _accountType = ex?.accountType ?? 'DEBIT';
    _currency = ex?.currency ?? (widget.controller.currentBook?.currency ?? 'CNY');
    _includeInNet = ex?.includeInNet ?? true;
    _isNegativeInitial = (ex?.initialBalance ?? 0) < 0;
    _balCtrl = TextEditingController(
      text: ex == null
          ? '0'
          : minorUnitsToEditableString(ex.initialBalance, currency: _currency),
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _balCtrl.dispose();
    super.dispose();
  }

  int _computedBalancePreview() {
    final ex = widget.existing;
    final parsed = parseMinorUnitsInput(
      _balCtrl.text.trim().isEmpty ? '0' : _balCtrl.text,
      currency: _currency,
    );
    final signedInitial = parsed == null
        ? (ex?.initialBalance ?? 0)
        : (_isNegativeInitial ? -parsed : parsed);
    if (ex == null) return signedInitial;
    final currentComputed =
        widget.controller.accountBalances[ex.id] ?? ex.initialBalance;
    final txDelta = currentComputed - ex.initialBalance;
    return signedInitial + txDelta;
  }

  Future<void> _calibrateByActualBalance() async {
    final ex = widget.existing;
    if (ex == null) return;
    final currentComputed =
        widget.controller.accountBalances[ex.id] ?? ex.initialBalance;
    final txDelta = currentComputed - ex.initialBalance;
    final ctrl = TextEditingController(
      text: minorUnitsToEditableString(currentComputed, currency: _currency),
    );
    var negative = currentComputed < 0;
    String? err;
    await showTreazureDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final t = TreazureTheme.of(ctx);
          return AlertDialog(
            backgroundColor: t.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(TreazureTheme.radiusXl),
              side: BorderSide(color: t.ink, width: TreazureTheme.strokeRegular),
            ),
            title: Text('按当前实际余额反推期初', style: t.headlineMd),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '输入该账户现在的真实余额，系统会自动调整期初余额以抵消历史流水差额，不会生成假账单。',
                  style: t.bodySm,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: ctrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: '当前真实余额 (${currencySpecOf(_currency).code})',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      label: const Text('负(欠款)'),
                      selected: negative,
                      onSelected: (v) => setDlgState(() => negative = v),
                    ),
                  ],
                ),
                if (err != null) ...[
                  const SizedBox(height: 6),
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
                label: '应用校准',
                compact: true,
                onPressed: () {
                  final parsed = parseMinorUnitsInput(
                    ctrl.text.trim().isEmpty ? '0' : ctrl.text,
                    currency: _currency,
                  );
                  if (parsed == null || parsed > kMaxAmount) {
                    setDlgState(() => err = '金额格式不正确或超出上限');
                    return;
                  }
                  final actual = negative ? -parsed : parsed;
                  final targetInitial = actual - txDelta;
                  setState(() {
                    _isNegativeInitial = targetInitial < 0;
                    _balCtrl.text = minorUnitsToEditableString(
                      targetInitial,
                      currency: _currency,
                    );
                  });
                  Navigator.of(ctx).pop();
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _save() async {
    final c = widget.controller;
    if (!c.isOwner || c.isReadOnlyBook) return;
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = '请输入账户名称');
      return;
    }
    final parsed = parseMinorUnitsInput(
      _balCtrl.text.trim().isEmpty ? '0' : _balCtrl.text,
      currency: _currency,
    );
    if (parsed == null || parsed > kMaxAmount) {
      setState(() => _error = '金额格式不正确或超出上限');
      return;
    }
    final signedInitial = _isNegativeInitial ? -parsed : parsed;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final ex = widget.existing;
      if (ex == null) {
        await c.createAccount(
          name: name,
          accountType: _accountType,
          currency: _currency,
          initialBalance: signedInitial,
          includeInNet: _includeInNet,
        );
      } else {
        await c.updateAccount(
          ex.id,
          name: name,
          accountType: _accountType,
          currency: _currency,
          initialBalance: signedInitial,
          includeInNet: _includeInNet,
        );
      }
      if (mounted) {
        showTreazureToast(context, ex == null ? '已创建账户' : '已保存账户校准');
        Navigator.of(context).pop(true);
      }
    } on LedgerValidationException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on InsufficientRoleException {
      if (mounted) setState(() => _error = kOwnerOnlyReasonText);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;
    final ex = widget.existing;
    final canManage = c.isOwner && !c.isReadOnlyBook;

    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final deletedWithTxs = c.deletedAccountsWithTransactions();
        final liveBalance = _computedBalancePreview();

        return Scaffold(
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                // 顶栏
                Row(
                  children: [
                    GestureDetector(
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
                    Expanded(
                      child: Text(
                        ex == null ? '新建账户' : '编辑账户与余额校准',
                        style: t.headlineMd,
                      ),
                    ),
                    TactileButton(
                      key: const Key('account_save_button'),
                      label: _saving ? '保存中…' : '保存',
                      compact: true,
                      onPressed: canManage && !_saving ? _save : null,
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // 账户类型胶囊组
                Text('账户类型', style: t.labelLg),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final type in kAccountTypes)
                      GestureDetector(
                        onTap: canManage
                            ? () => setState(() => _accountType = type)
                            : null,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: _accountType == type ? t.mint : t.surface,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: t.ink,
                              width: TreazureTheme.strokeRegular,
                            ),
                            boxShadow: t.hardSm,
                          ),
                          child: Text(
                            _accountType == type
                                ? '${accountTypeLabel(type)} ✓'
                                : accountTypeLabel(type),
                            style: t.labelMd.copyWith(
                              color: _accountType == type
                                  ? t.onAccentInk
                                  : t.ink,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),

                // 基础属性白色硬描边卡片
                TactileCard(
                  radius: TreazureTheme.radiusXl,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        key: const Key('account_name_field'),
                        controller: _nameCtrl,
                        enabled: canManage,
                        decoration: const InputDecoration(
                          labelText: '账户名称',
                          hintText: '例如：招行储蓄卡 (尾号 8821)',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TreazureDropdownField<String>(
                        label: '默认币种',
                        sheetTitle: '选择默认币种',
                        value: _currency,
                        enabled: canManage,
                        options: [
                          for (final spec in kSupportedCurrencies.values)
                            TreazureDropdownOption(
                              value: spec.code,
                              label: spec.label,
                            ),
                        ],
                        onChanged: canManage
                            ? (v) => setState(() => _currency = v)
                            : null,
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('计入净资产统计', style: t.labelLg),
                        subtitle: Text(
                          '关闭后，该账户余额将不计入总资产统计',
                          style: t.bodySm,
                        ),
                        value: _includeInNet,
                        onChanged: canManage
                            ? (v) => setState(() => _includeInNet = v)
                            : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 奶油黄 期初余额校准卡片（含钱包嘿咻 SVG）
                TactileCard(
                  radius: TreazureTheme.radiusXl,
                  backgroundColor: t.butter,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                StatusPill(
                                  label: '期初余额校准',
                                  accentColor: t.surface,
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        key: const Key(
                                          'account_initial_balance_field',
                                        ),
                                        controller: _balCtrl,
                                        enabled: canManage,
                                        onChanged: (_) => setState(() {}),
                                        keyboardType:
                                            const TextInputType.numberWithOptions(
                                              decimal: true,
                                            ),
                                        decoration: InputDecoration(
                                          labelText:
                                              '期初金额 (${currencySpecOf(_currency).code})',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    FilterChip(
                                      label: const Text('初始欠款(负)'),
                                      selected: _isNegativeInitial,
                                      onSelected: canManage
                                          ? (v) => setState(
                                              () => _isNegativeInitial = v,
                                            )
                                          : null,
                                    ),
                                    if (ex != null && canManage)
                                      ActionChip(
                                        avatar: const Icon(
                                          Icons.tune_rounded,
                                          size: 16,
                                        ),
                                        label: const Text('反推校准'),
                                        onPressed: _calibrateByActualBalance,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Text(
                                      '本地实时计算当前余额：',
                                      style: t.labelMd.copyWith(
                                        color: t.mintInk,
                                      ),
                                    ),
                                    Flexible(
                                      child: AnimatedSwitcher(
                                        duration: const Duration(
                                          milliseconds: 160,
                                        ),
                                        layoutBuilder: (cur, prev) => Stack(
                                          alignment: Alignment.centerLeft,
                                          children: [
                                            ...prev,
                                            ?cur,
                                          ],
                                        ),
                                        child: MoneyText(
                                          key: ValueKey(
                                            'bal_${_currency}_$liveBalance',
                                          ),
                                          minorUnits: liveBalance,
                                          currency: _currency,
                                          size: MoneySize.sm,
                                          color: t.mintInk,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          const LuoIllustration(
                            asset: LuoAsset.accountWalletHeixiu,
                            width: 90,
                            height: 82,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.68),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: t.ink, width: 1.5),
                        ),
                        child: Text(
                          '仅同步期初余额，当前余额由本地账单自动汇总，防止多端离线同步产生余额漂移。',
                          style: t.bodySm.copyWith(color: t.onAccentInk),
                        ),
                      ),
                    ],
                  ),
                ),

                TreazureAnimatedCollapse(
                  expanded: _error != null,
                  child: _error == null
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            _error!,
                            style: t.labelMd.copyWith(color: t.coralInk),
                          ),
                        ),
                ),

                // 珊瑚粉 已删除账户离线账单迁移卡片
                if (deletedWithTxs.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  TactileCard(
                    radius: TreazureTheme.radiusXl,
                    backgroundColor: t.coralSoft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '已删除账户 · 离线账单待迁移',
                          style: t.labelLg.copyWith(color: t.coralInk),
                        ),
                        const SizedBox(height: 8),
                        for (final item in deletedWithTxs) ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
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
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(item.account.name, style: t.labelLg),
                                      Text(
                                        '关联 ${item.txCount} 笔历史账单，建议迁移至当前可用账户',
                                        style: t.bodySm,
                                      ),
                                    ],
                                  ),
                                ),
                                if (ex != null && canManage)
                                  TactileButton(
                                    label: '迁移账单',
                                    compact: true,
                                    variant: TactileButtonVariant.danger,
                                    onPressed: () async {
                                      final count = await c
                                          .migrateDeletedAccountTransactions(
                                            fromAccountId: item.account.id,
                                            toAccountId: ex.id,
                                          );
                                      if (context.mounted) {
                                        showTreazureToast(
                                          context,
                                          '已迁移 $count 笔账单至「${ex.name}」',
                                        );
                                      }
                                    },
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],

                if (ex != null && canManage) ...[
                  const SizedBox(height: 18),
                  TactileButton(
                    label: '删除该账户（保留历史流水）',
                    variant: TactileButtonVariant.danger,
                    expanded: true,
                    onPressed: () async {
                      final ok = await showCriticalConfirmDialog(
                        context,
                        title: '确认删除「${ex.name}」？',
                        confirmLabel: '确认删除账户',
                        cancelLabel: '先不删',
                        body: const Text('删除后历史流水仍会完整保留，之后可随时将相关流水迁移到其他账户。'),
                      );
                      if (!ok || !context.mounted) return;
                      await c.softDeleteAccount(ex.id);
                      if (context.mounted) {
                        showTreazureToast(context, '已删除账户');
                        Navigator.of(context).pop(true);
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
