/// 12 编辑账户与余额校准页（对齐正式原型 390×869）：
/// 顶栏返回方钮 + 保存绿胶囊 + 浅绿异形余额汇总 Hero（罗小黑+嘿咻，期初+收支净额实时计算）+
/// 账户信息卡（名称/类型/币种/计入净资产开关）+ 期初余额校准卡（含反推校准）+
/// 已删除账户离线账单迁移卡 + 底部删除账户强确认。
///
/// 硬规则：
/// - 金额全程使用整数最小货币单位，禁止 double；
/// - 仅账本所有者且非只读副本可修改或删除账户。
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

class AccountEditorPage extends StatefulWidget {
  const AccountEditorPage({
    super.key,
    required this.controller,
    this.existing,
    this.initialAccountType,
  });

  final TreazureController controller;
  final Account? existing;
  final String? initialAccountType;

  @override
  State<AccountEditorPage> createState() => _AccountEditorPageState();
}

class _AccountEditorPageState extends State<AccountEditorPage> {
  late TextEditingController _nameCtrl;
  late TextEditingController _balCtrl;
  late TextEditingController _limitCtrl;
  late TextEditingController _repaymentDayCtrl;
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
    _accountType = ex?.accountType ?? widget.initialAccountType ?? 'DEBIT';
    _currency =
        ex?.currency ?? (widget.controller.currentBook?.currency ?? 'CNY');
    _includeInNet = ex?.includeInNet ?? true;
    _isNegativeInitial = (ex?.initialBalance ?? 0) < 0;
    _balCtrl = TextEditingController(
      text: ex == null
          ? '0'
          : minorUnitsToEditableString(ex.initialBalance, currency: _currency),
    );
    _limitCtrl = TextEditingController(
      text: ex == null || ex.creditLimit == null
          ? ''
          : minorUnitsToEditableString(ex.creditLimit!, currency: _currency),
    );
    _repaymentDayCtrl = TextEditingController(
      text: ex?.repaymentDay?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _balCtrl.dispose();
    _limitCtrl.dispose();
    _repaymentDayCtrl.dispose();
    super.dispose();
  }

  int _signedInitialPreview() {
    final ex = widget.existing;
    final parsed = parseMinorUnitsInput(
      _balCtrl.text.trim().isEmpty ? '0' : _balCtrl.text,
      currency: _currency,
    );
    return parsed == null
        ? (ex?.initialBalance ?? 0)
        : (_isNegativeInitial ? -parsed : parsed);
  }

  int _txDelta() {
    final ex = widget.existing;
    if (ex == null) return 0;
    final currentComputed =
        widget.controller.accountBalances[ex.id] ?? ex.initialBalance;
    return currentComputed - ex.initialBalance;
  }

  Future<void> _pickAccountType() async {
    final picked = await showTreazureModalSheet<String>(
      context: context,
      builder: (ctx) {
        final t = TreazureTheme.of(ctx);
        return TreazureBottomSheetShell(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('选择账户类型', style: t.headlineMd),
                const SizedBox(height: 10),
                for (final type in kAccountTypes)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(accountTypeLabel(type), style: t.labelLg),
                    trailing: _accountType == type
                        ? Icon(Icons.check_rounded, color: t.mintInk)
                        : null,
                    onTap: () => Navigator.of(ctx).pop(type),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (picked != null && mounted) {
      setState(() => _accountType = picked);
    }
  }

  Future<void> _pickCurrency() async {
    final picked = await showTreazureModalSheet<String>(
      context: context,
      builder: (ctx) {
        final t = TreazureTheme.of(ctx);
        return TreazureBottomSheetShell(
          maxHeight: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('选择默认币种', style: t.headlineMd),
              const SizedBox(height: 10),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final spec in kSupportedCurrencies.values)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(spec.label, style: t.labelLg),
                        trailing: _currency == spec.code
                            ? Icon(Icons.check_rounded, color: t.mintInk)
                            : null,
                        onTap: () => Navigator.of(ctx).pop(spec.code),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
    if (picked != null && mounted) {
      setState(() => _currency = picked);
    }
  }

  Future<void> _calibrateByActualBalance() async {
    final ex = widget.existing;
    if (ex == null) return;
    final currentComputed =
        widget.controller.accountBalances[ex.id] ?? ex.initialBalance;
    final txDelta = currentComputed - ex.initialBalance;
    final targetInitial = await showTreazureModalSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      builder: (_) => _CalibrateActualBalanceSheet(
        currency: _currency,
        currentComputed: currentComputed,
        txDelta: txDelta,
      ),
    );
    if (targetInitial != null && mounted) {
      setState(() {
        _isNegativeInitial = targetInitial < 0;
        _balCtrl.text = minorUnitsToEditableString(
          targetInitial,
          currency: _currency,
        );
      });
    }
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
    int? creditLimit;
    int? repaymentDay;
    if (_accountType == 'CREDIT') {
      final limitText = _limitCtrl.text.trim();
      if (limitText.isNotEmpty) {
        final parsedLimit = parseMinorUnitsInput(
          limitText,
          currency: _currency,
        );
        if (parsedLimit == null ||
            parsedLimit <= 0 ||
            parsedLimit > kMaxAmount) {
          setState(() => _error = '信用卡额度需为正金额（留空表示不设置）');
          return;
        }
        creditLimit = parsedLimit;
      }
      final dayText = _repaymentDayCtrl.text.trim();
      if (dayText.isNotEmpty) {
        final parsedDay = int.tryParse(dayText);
        if (parsedDay == null || parsedDay < 1 || parsedDay > 31) {
          setState(() => _error = '每月还款日需为 1–31 之间的整数（留空表示不设置）');
          return;
        }
        repaymentDay = parsedDay;
      }
    }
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
          creditLimit: creditLimit,
          repaymentDay: repaymentDay,
        );
      } else {
        await c.updateAccount(
          ex.id,
          name: name,
          accountType: _accountType,
          currency: _currency,
          initialBalance: signedInitial,
          includeInNet: _includeInNet,
          creditLimit: creditLimit,
          repaymentDay: repaymentDay,
          clearCreditLimit:
              _accountType == 'CREDIT' &&
              creditLimit == null &&
              ex.creditLimit != null,
          clearRepaymentDay:
              _accountType == 'CREDIT' &&
              repaymentDay == null &&
              ex.repaymentDay != null,
        );
      }
      if (mounted) {
        showTreazureToast(context, ex == null ? '已创建账户' : '已保存账户校准');
        Navigator.of(context).maybePop(true);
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
    final heroMintBg = t.softMint;

    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final deletedWithTxs = c.deletedAccountsWithTransactions();
        final migratableDeleted = (ex != null && !ex.isDeleted)
            ? deletedWithTxs
                  .where((item) => item.account.id != ex.id)
                  .toList(growable: false)
            : const <({Account account, int txCount})>[];
        final signedInitial = _signedInitialPreview();
        final txDelta = _txDelta();
        final liveBalance = signedInitial + txDelta;
        final spec = currencySpecOf(_currency);
        final deltaSign = txDelta < 0 ? '-' : '+';
        final deltaAbs = txDelta.abs();

        return Scaffold(
          backgroundColor: t.canvas,
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                // 顶栏：返回方钮 + 编辑账户 + 保存绿胶囊
                Row(
                  children: [
                    TreazureBackButton(
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        ex == null ? '新建账户' : '编辑账户',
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
                const SizedBox(height: 10),

                // 异形浅绿当前余额 Hero 卡（罗小黑 + 嘿咻）
                NotchedMascotHeroCard(
                  backgroundColor: heroMintBg,
                  readOnly: !canManage,
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '当前余额  ·  $_currency',
                        style: t.labelMd.copyWith(color: t.inkSoft),
                      ),
                      const SizedBox(height: 6),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 160),
                        layoutBuilder: (cur, prev) => Stack(
                          alignment: Alignment.centerLeft,
                          children: [...prev, ?cur],
                        ),
                        child: MoneyText(
                          key: ValueKey('bal_${_currency}_$liveBalance'),
                          minorUnits: liveBalance,
                          currency: _currency,
                          size: MoneySize.xl,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '期初余额 ${formatMoney(signedInitial, currency: _currency)}  $deltaSign  收支净额 ${formatMoney(deltaAbs, currency: _currency)}',
                        style: t.bodySm.copyWith(color: t.inkSoft),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // 1. 账户信息卡片
                Text('账户信息', style: t.labelLg),
                const SizedBox(height: 8),
                TactileCard(
                  radius: TreazureTheme.radiusXl,
                  padding: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('账户名称', style: t.bodySm),
                            const SizedBox(height: 6),
                            TextField(
                              key: const Key('account_name_field'),
                              controller: _nameCtrl,
                              enabled: canManage,
                              decoration: const InputDecoration(
                                prefixIcon: Icon(
                                  Icons.account_balance_wallet_outlined,
                                  size: 20,
                                ),
                                hintText: '例如：微信钱包 / 招行储蓄卡',
                              ),
                            ),
                          ],
                        ),
                      ),
                      Divider(height: 1, thickness: 1.2, color: t.divider),
                      InkWell(
                        onTap: canManage ? _pickAccountType : null,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              Text('账户类型', style: t.labelLg),
                              const Spacer(),
                              Text(
                                accountTypeLabel(_accountType),
                                style: t.bodyMd.copyWith(color: t.inkSoft),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 20,
                                color: t.inkSoft,
                              ),
                            ],
                          ),
                        ),
                      ),
                      Divider(height: 1, thickness: 1.2, color: t.divider),
                      InkWell(
                        onTap: canManage ? _pickCurrency : null,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              Text('默认币种', style: t.labelLg),
                              const Spacer(),
                              Text(
                                spec.label,
                                style: t.bodyMd.copyWith(color: t.inkSoft),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 20,
                                color: t.inkSoft,
                              ),
                            ],
                          ),
                        ),
                      ),
                      Divider(height: 1, thickness: 1.2, color: t.divider),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text('计入净资产统计', style: t.labelLg),
                            ),
                            Switch(
                              value: _includeInNet,
                              onChanged: canManage
                                  ? (v) => setState(() => _includeInNet = v)
                                  : null,
                            ),
                          ],
                        ),
                      ),
                      if (_accountType == 'CREDIT') ...[
                        Divider(height: 1, thickness: 1.2, color: t.divider),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('信用卡额度（$_currency）', style: t.bodySm),
                              const SizedBox(height: 6),
                              TextField(
                                key: const Key('account_credit_limit_field'),
                                controller: _limitCtrl,
                                enabled: canManage,
                                onChanged: (_) => setState(() {}),
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: const InputDecoration(
                                  prefixIcon: Icon(
                                    Icons.credit_score_outlined,
                                    size: 20,
                                  ),
                                  hintText: '例如：20000（留空表示不设置）',
                                ),
                              ),
                              const SizedBox(height: 10),
                              Builder(
                                builder: (_) {
                                  final limitText = _limitCtrl.text.trim();
                                  final parsedLimit = limitText.isEmpty
                                      ? null
                                      : parseMinorUnitsInput(
                                          limitText,
                                          currency: _currency,
                                        );
                                  final validLimit =
                                      parsedLimit != null &&
                                      parsedLimit > 0 &&
                                      parsedLimit <= kMaxAmount;
                                  final used = liveBalance < 0
                                      ? -liveBalance
                                      : 0;
                                  final over =
                                      validLimit && used > parsedLimit;
                                  final previewText = !validLimit
                                      ? '未设置额度'
                                      : (over
                                            ? '超出额度（已用 ${formatMoney(used, currency: _currency)}）'
                                            : formatMoney(
                                                parsedLimit - used,
                                                currency: _currency,
                                              ));
                                  return Container(
                                    key: const Key(
                                      'account_available_credit_preview',
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: t.surfaceSunken,
                                      borderRadius: BorderRadius.circular(
                                        TreazureTheme.radiusMd,
                                      ),
                                      border: Border.all(
                                        color: t.divider,
                                        width: 1.2,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Text('可用额度', style: t.labelMd),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            previewText,
                                            textAlign: TextAlign.right,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: t.labelMd.copyWith(
                                              color: over
                                                  ? t.coralInk
                                                  : (validLimit
                                                        ? t.ink
                                                        : t.inkSoft),
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(height: 12),
                              Text('每月还款日（1–31 日）', style: t.bodySm),
                              const SizedBox(height: 6),
                              TextField(
                                key: const Key('account_repayment_day_field'),
                                controller: _repaymentDayCtrl,
                                enabled: canManage,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  prefixIcon: Icon(
                                    Icons.event_repeat_rounded,
                                    size: 20,
                                  ),
                                  hintText: '例如：5（留空表示不设置）',
                                  suffixText: '日',
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '用于展示信用额度、还款日与可用额度计算，已纳入端云同步。',
                                style: t.bodySm.copyWith(color: t.inkSoft),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // 2. 期初余额校准卡片
                Text('期初余额校准', style: t.labelLg),
                const SizedBox(height: 8),
                TactileCard(
                  radius: TreazureTheme.radiusXl,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('期初金额（$_currency）', style: t.bodySm),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              key: const Key('account_initial_balance_field'),
                              controller: _balCtrl,
                              enabled: canManage,
                              onChanged: (_) => setState(() {}),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              style: t.amountMd,
                              decoration: InputDecoration(
                                prefixText: _isNegativeInitial
                                    ? '-${spec.symbol} '
                                    : '${spec.symbol} ',
                                prefixStyle: t.amountMd,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                              ),
                            ),
                          ),
                          if (ex != null && canManage) ...[
                            const SizedBox(width: 10),
                            TactileButton(
                              label: '反推校准',
                              icon: Icons.calculate_outlined,
                              variant: TactileButtonVariant.butter,
                              compact: true,
                              onPressed: _calibrateByActualBalance,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          FilterChip(
                            label: const Text('初始欠款（负）'),
                            selected: _isNegativeInitial,
                            onSelected: canManage
                                ? (v) => setState(() => _isNegativeInitial = v)
                                : null,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '输入实际余额，可反推期初金额。\n校准只调整期初余额，不会新增账单。',
                        style: t.bodySm,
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

                // 3. 已删除账户离线账单迁移卡片（仅在编辑有效账户且存在其他已删账户时展示）
                if (migratableDeleted.isNotEmpty && ex != null) ...[
                  const SizedBox(height: 16),
                  TactileCard(
                    key: const Key('account_deleted_migration_card'),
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
                        for (final item in migratableDeleted) ...[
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
                                if (canManage)
                                  TactileButton(
                                    label: '迁移账单',
                                    compact: true,
                                    variant: TactileButtonVariant.danger,
                                    onPressed: () async {
                                      try {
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
                                      } on LedgerValidationException catch (e) {
                                        if (context.mounted) {
                                          showTreazureToast(context, e.message);
                                        }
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

                // 4. 底部删除账户按钮 + 说明
                if (ex != null && canManage) ...[
                  const SizedBox(height: 18),
                  TactileButton(
                    label: '删除账户',
                    icon: Icons.delete_outline_rounded,
                    variant: TactileButtonVariant.danger,
                    expanded: true,
                    onPressed: () async {
                      final ok = await showCriticalConfirmDialog(
                        context,
                        title: '确认删除「${ex.name}」？',
                        confirmLabel: '确认删除账户',
                        cancelLabel: '先不删',
                        body: const Text(
                          '删除后历史流水仍会完整保留，之后可随时将相关流水迁移到其他账户。',
                        ),
                      );
                      if (!ok || !context.mounted) return;
                      await c.softDeleteAccount(ex.id);
                      if (context.mounted) {
                        showTreazureToast(context, '已删除账户');
                        Navigator.of(context).pop(true);
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '删除账户后，历史流水仍会保留。',
                    style: t.labelSm.copyWith(color: t.inkSoft),
                    textAlign: TextAlign.center,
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

class _CalibrateActualBalanceSheet extends StatefulWidget {
  const _CalibrateActualBalanceSheet({
    required this.currency,
    required this.currentComputed,
    required this.txDelta,
  });

  final String currency;
  final int currentComputed;
  final int txDelta;

  @override
  State<_CalibrateActualBalanceSheet> createState() =>
      _CalibrateActualBalanceSheetState();
}

class _CalibrateActualBalanceSheetState
    extends State<_CalibrateActualBalanceSheet> {
  late final TextEditingController _ctrl;
  late bool _negative;
  String? _err;

  @override
  void initState() {
    super.initState();
    _negative = widget.currentComputed < 0;
    _ctrl = TextEditingController(
      text: minorUnitsToEditableString(
        widget.currentComputed,
        currency: widget.currency,
      ),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: TreazureBottomSheetShell(
        containerKey: const Key('account_calibrate_sheet'),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('按当前实际余额反推期初', style: t.headlineMd),
              const SizedBox(height: 6),
              Text(
                '输入该账户现在的真实余额，系统会自动调整期初余额以抵消历史流水差额，不会生成假账单。',
                style: t.bodySm.copyWith(color: t.inkSoft),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('account_calibrate_actual_field'),
                      controller: _ctrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText:
                            '当前真实余额 (${currencySpecOf(widget.currency).code})',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilterChip(
                    label: const Text('负(欠款)'),
                    selected: _negative,
                    onSelected: (v) => setState(() => _negative = v),
                  ),
                ],
              ),
              if (_err != null) ...[
                const SizedBox(height: 6),
                Text(_err!, style: t.bodySm.copyWith(color: t.coralInk)),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TactileButton(
                      label: '取消',
                      variant: TactileButtonVariant.secondary,
                      expanded: true,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TactileButton(
                      key: const Key('account_calibrate_apply_button'),
                      label: '应用校准',
                      expanded: true,
                      onPressed: () {
                        final parsed = parseMinorUnitsInput(
                          _ctrl.text.trim().isEmpty ? '0' : _ctrl.text,
                          currency: widget.currency,
                        );
                        if (parsed == null || parsed > kMaxAmount) {
                          setState(() => _err = '金额格式不正确或超出上限');
                          return;
                        }
                        final actual = _negative ? -parsed : parsed;
                        final targetInitial = actual - widget.txDelta;
                        if (targetInitial.abs() > kMaxAmount) {
                          setState(() => _err = '反推后的期初余额超出上限');
                          return;
                        }
                        Navigator.of(context).pop(targetInitial);
                      },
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
