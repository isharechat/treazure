/// 核心-3 资产与账户总览页（罗小黑黑猫耳净资产 Hero 卡 + 5 类账户分组 + 隐私遮罩 + 分币种展示）。
///
/// 硬规则：
/// - 多币种严禁伪造汇率折算或跨币种直接相加；外币账户在 Hero 卡内独立分币种列出；
/// - 非 OWNER 或只读副本不可修改账户骨架，需保留明确权限提示；
/// - 列表底部预留 112px 内边距以避让悬浮胶囊底栏。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../data/local/app_database.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/sync/app_terminology.dart';
import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';
import '../widgets/luo_xiaohei_assets.dart';
import '../widgets/money_widgets.dart';
import '../widgets/tactile_components.dart';
import '../widgets/treazure_plugins.dart';
import 'account_editor_page.dart';
import 'categories_page.dart';
import 'transaction_editor_page.dart';

class AccountsPage extends StatelessWidget {
  const AccountsPage({super.key, required this.controller});

  final TreazureController controller;

  static const List<String> _displayOrder = [
    'EWALLET',
    'DEBIT',
    'CREDIT',
    'CASH',
    'INVEST',
  ];

  IconData _iconForType(String accountType) => switch (accountType) {
    'EWALLET' => Icons.account_balance_wallet_rounded,
    'DEBIT' => Icons.savings_rounded,
    'CREDIT' => Icons.credit_card_rounded,
    'CASH' => Icons.payments_rounded,
    'INVEST' => Icons.trending_up_rounded,
    _ => Icons.wallet_rounded,
  };

  Color _badgeBgForType(TreazureTheme t, String accountType) =>
      switch (accountType) {
        'EWALLET' => t.mint,
        'DEBIT' => t.butter,
        'CREDIT' => t.coralSoft,
        'CASH' => t.butterLight,
        'INVEST' => t.lavenderSoft,
        _ => t.surfaceSunken,
      };

  void _openEditor(
    BuildContext context, {
    Account? existing,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            AccountEditorPage(controller: controller, existing: existing),
      ),
    );
  }

  Future<void> _openCalibrationPicker(
    BuildContext context,
    List<Account> accounts,
    Map<String, int> balances,
  ) async {
    if (!controller.isOwner || controller.isReadOnlyBook) {
      showTreazureToast(
        context,
        controller.isReadOnlyBook ? '只读副本不能校准账户余额' : kOwnerOnlyReasonText,
      );
      return;
    }
    if (accounts.isEmpty) {
      _openEditor(context);
      return;
    }
    if (accounts.length == 1) {
      _openEditor(context, existing: accounts.first);
      return;
    }

    final t = TreazureTheme.of(context);
    final picked = await showTreazureModalSheet<Account>(
      context: context,
      builder: (sheetCtx) => Container(
        margin: const EdgeInsets.all(TreazureTheme.spaceMd),
        padding: const EdgeInsets.all(TreazureTheme.spaceLg),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(TreazureTheme.radiusXl),
          border: Border.all(
            color: t.ink,
            width: TreazureTheme.strokeRegular,
          ),
          boxShadow: t.hardLg,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const LuoIllustration(
                    asset: LuoAsset.accountWalletHeixiu,
                    width: 40,
                    height: 36,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('选择要校准余额的账户', style: t.headlineSm),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 300),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: accounts.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, index) {
                    final acc = accounts[index];
                    final bal = balances[acc.id] ?? acc.initialBalance;
                    return TactileCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      showShadow: false,
                      onTap: () => Navigator.of(sheetCtx).pop(acc),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(acc.name, style: t.labelLg),
                                Text(
                                  '${accountTypeLabel(acc.accountType)} · ${acc.currency}',
                                  style: t.bodySm,
                                ),
                              ],
                            ),
                          ),
                          MoneyText(
                            minorUnits: bal,
                            currency: acc.currency,
                            size: MoneySize.sm,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && context.mounted) {
      _openEditor(context, existing: picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final isOwner = controller.isOwner;
        final readOnly = controller.isReadOnlyBook;
        final canManage = isOwner && !readOnly;
        final masked = controller.privacyMasked;
        final accounts = controller.activeAccounts;
        final balances = controller.accountBalances;
        final nets = controller.netAssetsByCurrency();
        final deletedNeedMigrate = controller.deletedAccountsWithTransactions();
        final bookCurrency = controller.currentBook?.currency ?? 'CNY';

        // 主币种净资产、总资产与总负债（绝不跨币种相加）
        var primaryNet = nets[bookCurrency] ?? 0;
        var primaryAssets = 0;
        var primaryLiabilities = 0;
        for (final acc in accounts) {
          if (!acc.includeInNet || acc.currency != bookCurrency) continue;
          final bal = balances[acc.id] ?? acc.initialBalance;
          if (bal >= 0) {
            primaryAssets += bal;
          } else {
            primaryLiabilities += -bal;
          }
        }
        if (!nets.containsKey(bookCurrency)) {
          primaryNet = primaryAssets - primaryLiabilities;
        }
        final otherCurrencies = nets.entries
            .where((e) => e.key != bookCurrency)
            .toList(growable: false);

        // 按 Stitch 5 大账户类型分组
        final byType = <String, List<Account>>{};
        for (final acc in accounts) {
          byType.putIfAbsent(acc.accountType, () => []).add(acc);
        }

        return Scaffold(
          backgroundColor: t.canvas,
          body: SafeArea(
            bottom: false,
            child: TreazureRefreshBox(
              enabled: !readOnly && !controller.isGuest,
              onRefresh: () async => controller.syncNow(),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: ClampingScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(
                  TreazureTheme.spaceMd,
                  TreazureTheme.spaceSm,
                  TreazureTheme.spaceMd,
                  112,
                ),
              children: [
                // 1. 顶部手账栏：小黑坐姿头像 + 资产标题 + 分类入口 / 隐私眼 / 添加账户胶囊
                Row(
                  children: [
                    const LuoIllustration(
                      asset: LuoAsset.luoXiaoheiSit,
                      width: 38,
                      height: 38,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '资产',
                        style: t.headlineLg.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    _CircleIconAction(
                      key: const Key('open_categories_button'),
                      tooltip: '分类管理',
                      icon: Icons.category_outlined,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              CategoriesPage(controller: controller),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _CircleIconAction(
                      key: const Key('accounts_privacy_toggle'),
                      tooltip: masked ? '显示金额' : '隐藏金额',
                      icon: masked
                          ? Icons.visibility_off_rounded
                          : Icons.visibility_rounded,
                      onTap: () async {
                        await controller.togglePrivacyMasked();
                        if (context.mounted) {
                          showTreazureToast(
                            context,
                            controller.privacyMasked
                                ? '已隐藏资产金额'
                                : '已显示资产金额',
                          );
                        }
                      },
                    ),
                    const SizedBox(width: 8),
                    _MintAddPill(
                      key: const Key('accounts_add_button'),
                      enabled: canManage,
                      onTap: () {
                        if (!canManage) {
                          showTreazureToast(
                            context,
                            readOnly
                                ? '只读副本不能新增或修改账户'
                                : kOwnerOnlyReasonText,
                          );
                          return;
                        }
                        _openEditor(context);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: TreazureTheme.spaceMd),

                // 2. 罗小黑黑猫耳净资产 Hero 卡
                CatEarHeroCard(
                  readOnly: readOnly,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '净资产 ($bookCurrency)',
                            style: t.labelLg.copyWith(color: t.butter),
                          ),
                          const SizedBox(width: 8),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: masked ? t.butter : t.mint,
                              borderRadius: BorderRadius.circular(
                                TreazureTheme.radiusPill,
                              ),
                              border: Border.all(
                                color: t.ink,
                                width: 1.5,
                              ),
                            ),
                            child: Text(
                              masked ? '已隐藏' : '实时计算',
                              style: t.labelSm.copyWith(
                                color: const Color(0xFF3A2416),
                              ),
                            ),
                          ),
                          const Spacer(),
                          const LuoIllustration(
                            asset: LuoAsset.luoXiaoheiSit,
                            width: 40,
                            height: 40,
                          ),
                          const LuoIllustration(
                            asset: LuoAsset.heixiuFront,
                            width: 28,
                            height: 24,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 160),
                        layoutBuilder: (cur, prev) => Stack(
                          alignment: Alignment.centerLeft,
                          children: [...prev, ?cur],
                        ),
                        child: masked
                            ? Text(
                                '****',
                                key: const ValueKey('net_masked'),
                                style: t.amountXl.copyWith(
                                  color: const Color(0xFFFAF9F3),
                                ),
                              )
                            : MoneyText(
                                key: ValueKey('net_${bookCurrency}_$primaryNet'),
                                minorUnits: primaryNet,
                                currency: bookCurrency,
                                size: MoneySize.xl,
                                color: const Color(0xFFFAF9F3),
                              ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: const Color(0xFFFAF9F3).withValues(
                                alpha: 0.16,
                              ),
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '总资产 ($bookCurrency)',
                                    style: t.bodySm.copyWith(
                                      color: const Color(0xFFC4B49F),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  if (masked)
                                    Text(
                                      '****',
                                      style: t.amountMd.copyWith(color: t.mint),
                                    )
                                  else
                                    MoneyText(
                                      minorUnits: primaryAssets,
                                      currency: bookCurrency,
                                      size: MoneySize.md,
                                      color: t.mint,
                                    ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '总负债 ($bookCurrency)',
                                    style: t.bodySm.copyWith(
                                      color: const Color(0xFFC4B49F),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  if (masked)
                                    Text(
                                      '****',
                                      style: t.amountMd.copyWith(
                                        color: t.coral,
                                      ),
                                    )
                                  else
                                    MoneyText(
                                      minorUnits: primaryLiabilities,
                                      currency: bookCurrency,
                                      size: MoneySize.md,
                                      color: t.coral,
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (otherCurrencies.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          '其他币种净资产（独立统计，不做汇率折算）',
                          style: t.bodySm.copyWith(
                            color: const Color(0xFFC4B49F),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            for (final entry in otherCurrencies)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF261E18),
                                  borderRadius: BorderRadius.circular(
                                    TreazureTheme.radiusPill,
                                  ),
                                  border: Border.all(
                                    color: const Color(0xFF4A382B),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${entry.key} ',
                                      style: t.labelSm.copyWith(
                                        color: t.butter,
                                      ),
                                    ),
                                    if (masked)
                                      Text(
                                        '****',
                                        style: t.labelMd.copyWith(
                                          color: const Color(0xFFFAF9F3),
                                        ),
                                      )
                                    else
                                      MoneyText(
                                        minorUnits: entry.value,
                                        currency: entry.key,
                                        size: MoneySize.sm,
                                        color: const Color(0xFFFAF9F3),
                                      ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: _HeroFooterPill(
                              icon: Icons.currency_exchange_rounded,
                              iconColor: t.butter,
                              label: '跨币种转账',
                              onTap: () {
                                if (readOnly) {
                                  showTreazureToast(context, '只读副本暂不支持记账');
                                  return;
                                }
                                Navigator.of(context).push(
                                  TreazureModalPageRoute(
                                    builder: (_) => TransactionEditorPage(
                                      controller: controller,
                                      initialTxType: TxType.transfer,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _HeroFooterPill(
                              icon: Icons.tune_rounded,
                              iconColor: t.mint,
                              label: '余额校准',
                              onTap: () => _openCalibrationPicker(
                                context,
                                accounts,
                                balances,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // 非所有者 / 只读明确提示（保留业务语义断言）
                if (!canManage) ...[
                  const SizedBox(height: TreazureTheme.spaceMd),
                  TactileCard(
                    backgroundColor: t.readOnlySurface,
                    readOnly: true,
                    child: Row(
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 18,
                          color: t.readOnlyInk,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            readOnly
                                ? '只读副本不能新增或修改账户'
                                : kOwnerOnlyReasonText,
                            style: t.bodySm.copyWith(color: t.readOnlyInk),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // 已删除账户离线账单迁移提示（v1-03 / P1-2）
                if (deletedNeedMigrate.isNotEmpty) ...[
                  const SizedBox(height: TreazureTheme.spaceMd),
                  TactileCard(
                    backgroundColor: t.coralSoft,
                    onTap: () => _openEditor(
                      context,
                      existing: deletedNeedMigrate.first.account,
                    ),
                    child: Row(
                      children: [
                        const LuoIllustration(
                          asset: LuoAsset.heixiuMiniBadge,
                          width: 32,
                          height: 32,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '发现 ${deletedNeedMigrate.length} 个已删除账户名下仍有本地账单，点击前往迁移账户',
                            style: t.bodySm.copyWith(color: t.coralInk),
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, color: t.coralInk),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: TreazureTheme.spaceMd),

                // 3. 按 5 大 Stitch 账户类型分组卡片
                if (accounts.isEmpty)
                  TactileCard(
                    child: Row(
                      children: [
                        const LuoIllustration(
                          asset: LuoAsset.accountWalletHeixiu,
                          width: 68,
                          height: 60,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '还没有任何账户，点右上角「+ 添加账户」即可开始记账',
                            style: t.bodyMd,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  for (final type in _displayOrder)
                    if (byType[type]?.isNotEmpty ?? false)
                      Padding(
                        padding: const EdgeInsets.only(
                          bottom: TreazureTheme.spaceMd,
                        ),
                        child: RepaintBoundary(
                          child: _AccountTypeGroupCard(
                          type: type,
                          title: accountTypeLabel(type),
                          accounts: byType[type]!,
                          balances: balances,
                          masked: masked,
                          readOnly: readOnly,
                          canManage: canManage,
                          badgeBg: _badgeBgForType(t, type),
                          icon: _iconForType(type),
                          onTapAccount: (acc) {
                            if (!canManage) {
                              showTreazureToast(
                                context,
                                readOnly
                                    ? '只读副本不能修改账户'
                                    : kOwnerOnlyReasonText,
                              );
                              return;
                            }
                            _openEditor(context, existing: acc);
                          },
                          ),
                        ),
                      ),
              ],
            ),
            ),
          ),
        );
      },
    );
  }
}

class _AccountTypeGroupCard extends StatelessWidget {
  const _AccountTypeGroupCard({
    required this.type,
    required this.title,
    required this.accounts,
    required this.balances,
    required this.masked,
    required this.readOnly,
    required this.canManage,
    required this.badgeBg,
    required this.icon,
    required this.onTapAccount,
  });

  final String type;
  final String title;
  final List<Account> accounts;
  final Map<String, int> balances;
  final bool masked;
  final bool readOnly;
  final bool canManage;
  final Color badgeBg;
  final IconData icon;
  final ValueChanged<Account> onTapAccount;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);

    // 组小计按币种独立汇总，绝不跨币种相加
    final subtotalsByCurrency = <String, int>{};
    for (final acc in accounts) {
      final bal = balances[acc.id] ?? acc.initialBalance;
      subtotalsByCurrency[acc.currency] =
          (subtotalsByCurrency[acc.currency] ?? 0) + bal;
    }

    return TactileCard(
      readOnly: readOnly,
      padding: const EdgeInsets.all(TreazureTheme.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(title, style: t.labelLg),
              const Spacer(),
              if (masked)
                Text('****', style: t.labelMd.copyWith(color: t.inkSoft))
              else
                Wrap(
                  spacing: 8,
                  children: [
                    for (final entry in subtotalsByCurrency.entries)
                      MoneyText(
                        minorUnits: entry.value,
                        currency: entry.key,
                        size: MoneySize.sm,
                        color: entry.value < 0 ? t.coralInk : t.inkSoft,
                      ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < accounts.length; i++) ...[
            if (i > 0)
              Divider(
                height: 16,
                thickness: 1,
                color: t.divider,
              ),
            _AccountRow(
              account: accounts[i],
              balance: balances[accounts[i].id] ?? accounts[i].initialBalance,
              masked: masked,
              readOnly: readOnly,
              canManage: canManage,
              badgeBg: badgeBg,
              icon: icon,
              isCreditGroup: type == 'CREDIT',
              onTap: () => onTapAccount(accounts[i]),
            ),
          ],
        ],
      ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({
    required this.account,
    required this.balance,
    required this.masked,
    required this.readOnly,
    required this.canManage,
    required this.badgeBg,
    required this.icon,
    required this.isCreditGroup,
    required this.onTap,
  });

  final Account account;
  final int balance;
  final bool masked;
  final bool readOnly;
  final bool canManage;
  final Color badgeBg;
  final IconData icon;
  final bool isCreditGroup;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final isNegative = balance < 0;
    final balanceColor = isNegative || isCreditGroup
        ? (isNegative ? t.coralInk : t.ink)
        : (account.accountType == 'INVEST' ? t.mintInk : t.ink);

    return InkWell(
      borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: readOnly ? t.readOnlySurface : badgeBg,
                shape: BoxShape.circle,
                border: Border.all(
                  color: readOnly ? t.readOnlyInk : t.ink,
                  width: 1.8,
                ),
              ),
              child: Icon(
                icon,
                size: 20,
                color: readOnly ? t.readOnlyInk : const Color(0xFF3A2416),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        account.name,
                        style: t.bodyMd.copyWith(fontWeight: FontWeight.w700),
                      ),
                      if (!account.includeInNet)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: t.butter,
                            borderRadius: BorderRadius.circular(
                              TreazureTheme.radiusPill,
                            ),
                            border: Border.all(
                              color: t.ink,
                              width: 1.2,
                            ),
                          ),
                          child: Text(
                            '不计入净资产',
                            style: t.labelSm.copyWith(
                              color: const Color(0xFF3A2416),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '${account.currency} · 期初 ',
                        style: t.bodySm,
                      ),
                      if (masked)
                        Text('****', style: t.bodySm)
                      else
                        MoneyText(
                          minorUnits: account.initialBalance,
                          currency: account.currency,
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
                if (masked)
                  Text(
                    '****',
                    style: t.headlineSm.copyWith(color: balanceColor),
                  )
                else
                  MoneyText(
                    minorUnits: balance,
                    currency: account.currency,
                    size: MoneySize.md,
                    color: balanceColor,
                  ),
                if (!canManage && !readOnly)
                  Text(
                    '仅所有者可校准',
                    style: t.bodySm.copyWith(color: t.readOnlyInk),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleIconAction extends StatelessWidget {
  const _CircleIconAction({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(TreazureTheme.radiusPill),
          onTap: onTap,
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: t.surface,
              shape: BoxShape.circle,
              border: Border.all(
                color: t.ink,
                width: TreazureTheme.strokeRegular,
              ),
              boxShadow: t.hardSm,
            ),
            child: Icon(icon, size: 19, color: t.ink),
          ),
        ),
      ),
    );
  }
}

class _MintAddPill extends StatelessWidget {
  const _MintAddPill({
    super.key,
    required this.enabled,
    required this.onTap,
  });

  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(TreazureTheme.radiusPill),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: enabled ? t.mint : t.readOnlySurface,
            borderRadius: BorderRadius.circular(TreazureTheme.radiusPill),
            border: Border.all(
              color: enabled ? t.ink : t.readOnlyInk,
              width: TreazureTheme.strokeRegular,
            ),
            boxShadow: enabled ? t.hardSm : const [],
          ),
          child: Text(
            '+ 添加账户',
            style: t.labelLg.copyWith(
              color: enabled ? const Color(0xFF3A2416) : t.readOnlyInk,
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroFooterPill extends StatelessWidget {
  const _HeroFooterPill({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(TreazureTheme.radiusPill),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: const Color(0xFF28211B),
            borderRadius: BorderRadius.circular(TreazureTheme.radiusPill),
            border: Border.all(
              color: const Color(0xFF4D3E32),
              width: 1.5,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: iconColor),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: t.labelMd.copyWith(color: const Color(0xFFFAF9F3)),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
