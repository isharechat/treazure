/// 账户管理与期初余额校准（v1-03）。
///
/// 严格按角色控制：所有者可增删改、校准余额、开关计入净资产；
/// 可编辑成员入口全部置灰并显示「只有账本所有者可以」。
/// 多币种按币种分组展示净资产，绝不跨币种相加。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../data/local/app_database.dart';
import '../../domain/ledger/ledger_exceptions.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/money.dart';
import '../../domain/sync/app_terminology.dart';
import '../theme/treazure_theme.dart';
import '../widgets/money_widgets.dart';
import '../widgets/tactile_components.dart';
import '../widgets/yaya_illustrations.dart';
import 'categories_page.dart';

class AccountsPage extends StatefulWidget {
  const AccountsPage({super.key, required this.controller});

  final TreazureController controller;

  @override
  State<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends State<AccountsPage> {
  Future<void> _openAccountEditor({Account? existing}) async {
    final c = widget.controller;
    if (!c.isOwner || c.isReadOnlyBook) return;

    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    var accountType = existing?.accountType ?? 'DEBIT';
    var currency = existing?.currency ?? (c.currentBook?.currency ?? 'CNY');
    var includeInNet = existing?.includeInNet ?? true;
    final balCtrl = TextEditingController(
      text: existing == null
          ? '0'
          : minorUnitsToEditableString(
              existing.initialBalance,
              currency: currency,
            ),
    );
    var isNegativeInitial = (existing?.initialBalance ?? 0) < 0;
    String? error;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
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
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        existing == null ? '新建账户' : '编辑账户与校准期初余额',
                        style: t.headlineMd,
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        key: const Key('account_name_field'),
                        controller: nameCtrl,
                        decoration: const InputDecoration(labelText: '账户名称'),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: accountType,
                        decoration: const InputDecoration(labelText: '账户类型'),
                        items: [
                          for (final type in kAccountTypes)
                            DropdownMenuItem(
                              value: type,
                              child: Text(accountTypeLabel(type)),
                            ),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => accountType = v);
                        },
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: currency,
                        decoration: const InputDecoration(labelText: '币种'),
                        items: [
                          for (final spec in kSupportedCurrencies.values)
                            DropdownMenuItem(
                              value: spec.code,
                              child: Text(spec.label),
                            ),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => currency = v);
                        },
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              key: const Key('account_initial_balance_field'),
                              controller: balCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: '期初余额（${currencySpecOf(currency).code}）',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilterChip(
                            label: const Text('初始欠款(负)'),
                            selected: isNegativeInitial,
                            onSelected: (v) =>
                                setState(() => isNegativeInitial = v),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('计入净资产统计'),
                        value: includeInNet,
                        onChanged: (v) => setState(() => includeInNet = v),
                      ),
                      if (error != null) ...[
                        const SizedBox(height: 6),
                        Text(error!, style: t.bodySm.copyWith(color: t.coralInk)),
                      ],
                      const SizedBox(height: 12),
                      TactileButton(
                        key: const Key('account_save_button'),
                        label: existing == null ? '创建账户' : '保存账户与期初校准',
                        expanded: true,
                        onPressed: () async {
                          final name = nameCtrl.text.trim();
                          if (name.isEmpty) {
                            setState(() => error = '请输入账户名称');
                            return;
                          }
                          final parsed = parseMinorUnitsInput(
                            balCtrl.text.trim().isEmpty ? '0' : balCtrl.text,
                            currency: currency,
                          );
                          if (parsed == null || parsed > kMaxAmount) {
                            setState(() => error = '金额格式不正确或超出上限');
                            return;
                          }
                          final signedInitial = isNegativeInitial
                              ? -parsed
                              : parsed;
                          try {
                            if (existing == null) {
                              await c.createAccount(
                                name: name,
                                accountType: accountType,
                                currency: currency,
                                initialBalance: parsed,
                                includeInNet: includeInNet,
                              );
                            } else {
                              await c.updateAccount(
                                existing.id,
                                name: name,
                                accountType: accountType,
                                currency: currency,
                                initialBalance: signedInitial >= 0
                                    ? signedInitial
                                    : parsed,
                                includeInNet: includeInNet,
                              );
                            }
                            if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                          } on LedgerValidationException catch (e) {
                            setState(() => error = e.message);
                          } on InsufficientRoleException {
                            setState(() => error = kOwnerOnlyReasonText);
                          }
                        },
                      ),
                      if (existing != null) ...[
                        const SizedBox(height: 8),
                        TactileButton(
                          label: '删除该账户（保留历史流水）',
                          variant: TactileButtonVariant.danger,
                          expanded: true,
                          onPressed: () async {
                            await c.softDeleteAccount(existing.id);
                            if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                          },
                        ),
                      ],
                    ],
                  ),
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
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        final isOwner = c.isOwner;
        final readOnly = c.isReadOnlyBook;
        final canManage = isOwner && !readOnly;
        final accounts = c.activeAccounts;
        final balances = c.accountBalances;
        final nets = c.netAssetsByCurrency();

        // 按币种分组，不跨币种相加
        final byCurrency = <String, List<Account>>{};
        for (final acc in accounts) {
          byCurrency.putIfAbsent(acc.currency, () => []).add(acc);
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text('资产与账户'),
            actions: [
              TextButton.icon(
                key: const Key('open_categories_button'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => CategoriesPage(controller: c),
                  ),
                ),
                icon: const Icon(Icons.category_outlined, size: 18),
                label: const Text('分类管理'),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(TreazureTheme.spaceMd),
            children: [
              // 深夜净资产卡片（按币种展示）
              Container(
                padding: const EdgeInsets.all(TreazureTheme.spaceLg),
                decoration: BoxDecoration(
                  color: t.heroNight,
                  borderRadius: BorderRadius.circular(TreazureTheme.radiusXl),
                  border: Border.all(
                    color: t.ink,
                    width: TreazureTheme.strokeRegular,
                  ),
                  boxShadow: t.hardLg,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '净资产（分币种统计）',
                          style: t.labelLg.copyWith(color: const Color(0xFFC4B49F)),
                        ),
                        const Spacer(),
                        if (!isOwner)
                          StatusPill(
                            label: '可编辑成员不可改账户',
                            accentColor: t.readOnlySurface,
                            readOnly: true,
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (nets.isEmpty)
                      MoneyText(
                        minorUnits: 0,
                        currency: c.currentBook?.currency ?? 'CNY',
                        size: MoneySize.xl,
                        color: const Color(0xFFFAF9F3),
                      )
                    else
                      for (final entry in nets.entries)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF2F241B),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  entry.key,
                                  style: t.labelSm.copyWith(
                                    color: t.butter,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: MoneyText(
                                  minorUnits: entry.value,
                                  currency: entry.key,
                                  size: MoneySize.xl,
                                  color: const Color(0xFFFAF9F3),
                                ),
                              ),
                            ],
                          ),
                        ),
                  ],
                ),
              ),
              const SizedBox(height: TreazureTheme.spaceMd),

              // 新增账户按钮：可编辑成员置灰 + 明确解释
              TactileButton(
                key: const Key('accounts_add_button'),
                label: '新增账户',
                icon: Icons.add_card_rounded,
                expanded: true,
                disabledReason: readOnly
                    ? '只读副本不能新增或修改账户'
                    : (!isOwner ? kOwnerOnlyReasonText : null),
                onPressed: canManage ? () => _openAccountEditor() : null,
              ),
              const SizedBox(height: TreazureTheme.spaceMd),

              if (accounts.isEmpty)
                TactileCard(
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text('还没有任何账户，新建一个即可开始记账'),
                      ),
                      const YayaGuardIllustration(
                        scene: YayaScene.calmEmpty,
                        width: 68,
                        height: 52,
                      ),
                    ],
                  ),
                )
              else
                for (final group in byCurrency.entries) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text('${group.key} 账户', style: t.headlineSm),
                  ),
                  for (final acc in group.value)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: TactileCard(
                        readOnly: readOnly,
                        onTap: canManage
                            ? () => _openAccountEditor(existing: acc)
                            : null,
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          acc.name,
                                          style: t.headlineSm,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      StatusPill(
                                        label: accountTypeLabel(acc.accountType),
                                        accentColor: t.surfaceSunken,
                                        readOnly: readOnly,
                                      ),
                                      if (!acc.includeInNet) ...[
                                        const SizedBox(width: 6),
                                        StatusPill(
                                          label: '不计入净资产',
                                          accentColor: t.readOnlySurface,
                                          readOnly: true,
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Text('期初 ', style: t.bodySm),
                                      MoneyText(
                                        minorUnits: acc.initialBalance,
                                        currency: acc.currency,
                                        size: MoneySize.sm,
                                        color: t.inkSoft,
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
                                  minorUnits:
                                      balances[acc.id] ?? acc.initialBalance,
                                  currency: acc.currency,
                                  size: MoneySize.md,
                                ),
                                if (!canManage && !readOnly)
                                  Text(
                                    '仅所有者可校准',
                                    style: t.bodySm.copyWith(
                                      color: t.readOnlyInk,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
            ],
          ),
        );
      },
    );
  }
}
