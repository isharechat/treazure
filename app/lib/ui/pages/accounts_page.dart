/// 核心-3 资产与账户总览页（对齐 Figma `03 资产 node 3:293`：固定顶栏我的账户切换 +
/// 资产共享入口 / + 仅新增到自己 / 个人入口 + 奶油黄异形净资产 Hero 卡 + 5 类账户分组 +
/// 隐私遮罩 + 分币种展示）。
///
/// 硬规则：
/// - 默认展示「我的账户」；切换成员后仅展示该成员经显式授权（`isExplicitlyShared == true`）
///   的已共享账户与该成员单组汇总，严禁展示对方私有账户，也严禁从共享账本或流水推断公开账户；
/// - 顶栏「+」按钮始终只新增到「我的账户」，不向其他成员写入；
/// - 切换成员/本人时同步重建当前范围视图，杜绝旧余额闪回或残影；
/// - 统计页多账本筛选为独立只读聚合，不得影响资产页数据；
/// - 多币种严禁伪造汇率折算或跨币种直接相加；
/// - 非 OWNER 或只读副本不可修改账户骨架，需保留明确权限提示；
/// - 列表底部预留 112px 内边距以避让悬浮胶囊底栏。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../data/local/app_database.dart';
import '../../domain/ledger/ledger_exceptions.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/money.dart';
import '../../domain/ledger/shared_assets.dart';
import '../../domain/sync/app_terminology.dart';
import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';
import '../widgets/luo_xiaohei_assets.dart';
import '../widgets/money_widgets.dart';
import '../widgets/tactile_components.dart';
import '../widgets/treazure_plugins.dart';
import 'account_editor_page.dart';
import 'categories_page.dart';
import 'profile_mine_page.dart';
import 'transaction_editor_page.dart';

class AccountsPage extends StatefulWidget {
  const AccountsPage({
    super.key,
    required this.controller,
    this.onOpenProfileTab,
    this.sharedAssetsFeed = const SharedAssetsFeed.empty(),
  });

  final TreazureController controller;
  final VoidCallback? onOpenProfileTab;

  /// 显式账户级共享资产数据源（生产默认为空：零假数据、不推断共享账本或流水）。
  final SharedAssetsFeed sharedAssetsFeed;

  @override
  State<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends State<AccountsPage> {
  static const List<String> _displayOrder = ['CREDIT', 'FUNDS', 'INVEST'];

  /// `null` 表示默认「我的账户」；非空表示正在只读查看对应成员的已共享账户。
  String? _selectedMemberId;
  late int _lastWorkspaceSessionId;

  @override
  void initState() {
    super.initState();
    _lastWorkspaceSessionId = widget.controller.workspaceSessionId;
  }

  @override
  void didUpdateWidget(covariant AccountsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _lastWorkspaceSessionId = widget.controller.workspaceSessionId;
      _selectedMemberId = null;
    } else if (_selectedMemberId != null &&
        widget.sharedAssetsFeed.memberById(_selectedMemberId) == null) {
      _selectedMemberId = null;
    }
  }

  IconData _iconForType(String accountType) => switch (accountType) {
    'EWALLET' => Icons.account_balance_wallet_rounded,
    'DEBIT' => Icons.credit_card_outlined,
    'CREDIT' => Icons.credit_card_rounded,
    'CASH' => Icons.payments_rounded,
    'INVEST' => Icons.trending_up_rounded,
    _ => Icons.wallet_rounded,
  };

  Color _badgeBgForType(TreazureTheme t, String accountType) =>
      switch (accountType) {
        'EWALLET' => t.mint,
        'DEBIT' => t.sky,
        'CREDIT' => t.coralSoft,
        'CASH' => t.butterLight,
        'INVEST' => t.lavenderSoft,
        _ => t.surfaceSunken,
      };

  void _selectScope(String? memberId) {
    if (_selectedMemberId == memberId) return;
    setState(() => _selectedMemberId = memberId);
  }

  void _openProfile(BuildContext context) {
    final cb = widget.onOpenProfileTab;
    if (cb != null) {
      cb();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProfileMinePage(controller: widget.controller),
      ),
    );
  }

  Future<void> _openEditor(
    BuildContext context, {
    Account? existing,
    String? initialAccountType,
  }) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AccountEditorPage(
          controller: widget.controller,
          existing: existing,
          initialAccountType: initialAccountType,
        ),
      ),
    );
    // 顶栏「+」始终只新增到「我的账户」；若当前停留在他人共享视角，创建后自动切回我的账户。
    if (saved == true &&
        existing == null &&
        _selectedMemberId != null &&
        mounted) {
      setState(() => _selectedMemberId = null);
    }
  }

  /// E5 · 选择账户类型（资金账户 / 信用卡）两步分流抽屉（对齐原型 38:2409）。
  Future<void> _openCreateAccountTypeSheet(BuildContext context) async {
    final picked = await showTreazureModalSheet<String>(
      context: context,
      builder: (sheetCtx) {
        final t = TreazureTheme.of(sheetCtx);
        return TreazureBottomSheetShell(
          containerKey: const Key('accounts_create_type_sheet'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('选择账户类型', style: t.headlineMd),
              const SizedBox(height: 4),
              Text(
                '选择要创建的账户类别，进入后可继续设置币种与期初余额。',
                style: t.bodySm.copyWith(color: t.inkSoft),
              ),
              const SizedBox(height: 12),
              _ScopeOptionTile(
                key: const Key('accounts_create_type_funds'),
                title: '资金账户',
                subtitle: '现金、储蓄卡、钱包',
                selected: false,
                icon: Icons.account_balance_wallet_rounded,
                badgeBg: t.mint,
                onTap: () => Navigator.of(sheetCtx).pop('DEBIT'),
              ),
              const SizedBox(height: 8),
              _ScopeOptionTile(
                key: const Key('accounts_create_type_credit'),
                title: '信用卡',
                subtitle: '额度与还款日',
                selected: false,
                icon: Icons.credit_card_rounded,
                badgeBg: t.coralSoft,
                onTap: () => Navigator.of(sheetCtx).pop('CREDIT'),
              ),
              const SizedBox(height: 12),
              TactileButton(
                key: const Key('accounts_create_type_cancel'),
                label: '取消',
                variant: TactileButtonVariant.secondary,
                expanded: true,
                onPressed: () => Navigator.of(sheetCtx).pop(),
              ),
            ],
          ),
        );
      },
    );
    if (picked != null && context.mounted) {
      await _openEditor(context, initialAccountType: picked);
    }
  }

  /// 已删除账户离线账单迁移抽屉：选择有效目标账户直接执行迁移，杜绝自迁移死循环。
  Future<void> _openDeletedAccountMigrationSheet(
    BuildContext context,
    List<({Account account, int txCount})> deletedItems,
    List<Account> ownAccounts,
  ) async {
    final controller = widget.controller;
    if (!controller.isOwner || controller.isReadOnlyBook) {
      showTreazureToast(
        context,
        controller.isReadOnlyBook ? '只读副本不能迁移账户账单' : kOwnerOnlyReasonText,
      );
      return;
    }
    if (deletedItems.isEmpty) return;

    var selectedDeletedId = deletedItems.first.account.id;
    var migrating = false;

    await showTreazureModalSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          final t = TreazureTheme.of(sheetCtx);
          final selectedItem = deletedItems.firstWhere(
            (e) => e.account.id == selectedDeletedId,
            orElse: () => deletedItems.first,
          );
          final maxHeight = MediaQuery.sizeOf(sheetCtx).height * 0.78;
          return TreazureBottomSheetShell(
            containerKey: const Key('accounts_deleted_migration_sheet'),
            maxHeight: maxHeight,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('迁移已删除账户的历史账单', style: t.headlineMd),
                  const SizedBox(height: 6),
                  Text(
                    '已删除账户「${selectedItem.account.name}」名下仍有 ${selectedItem.txCount} 笔账单，请选择一个可用账户接收这些账单。',
                    style: t.bodySm.copyWith(color: t.inkSoft),
                  ),
                  if (deletedItems.length > 1) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final item in deletedItems)
                          ChoiceChip(
                            label: Text(
                              '${item.account.name} (${item.txCount}笔)',
                            ),
                            selected: item.account.id == selectedItem.account.id,
                            onSelected: migrating
                                ? null
                                : (_) => setSheetState(
                                    () => selectedDeletedId = item.account.id,
                                  ),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  if (ownAccounts.isEmpty) ...[
                    Text(
                      '当前没有可用的目标账户，请先新建一个账户后再执行迁移。',
                      style: t.bodyMd.copyWith(color: t.coralInk),
                    ),
                    const SizedBox(height: 12),
                    TactileButton(
                      label: '去新建账户',
                      expanded: true,
                      onPressed: () {
                        Navigator.of(sheetCtx).pop();
                        _openCreateAccountTypeSheet(context);
                      },
                    ),
                  ] else ...[
                    for (var i = 0; i < ownAccounts.length; i++) ...[
                      if (i > 0) const SizedBox(height: 8),
                      () {
                        final acc = ownAccounts[i];
                        return _ScopeOptionTile(
                          key: Key('migrate_target_account_${acc.id}'),
                          title: acc.name,
                          subtitle:
                              '${accountTypeLabel(acc.accountType)} · ${acc.currency}',
                          selected: false,
                          icon: _iconForType(acc.accountType),
                          badgeBg: _badgeBgForType(t, acc.accountType),
                          onTap: () async {
                            if (migrating) return;
                            setSheetState(() => migrating = true);
                            try {
                              final count = await controller
                                  .migrateDeletedAccountTransactions(
                                    fromAccountId: selectedItem.account.id,
                                    toAccountId: acc.id,
                                  );
                              if (sheetCtx.mounted) {
                                Navigator.of(sheetCtx).pop();
                              }
                              if (context.mounted) {
                                showTreazureToast(
                                  context,
                                  '已迁移 $count 笔账单至「${acc.name}」',
                                );
                              }
                            } on LedgerValidationException catch (e) {
                              if (sheetCtx.mounted) {
                                setSheetState(() => migrating = false);
                              }
                              if (context.mounted) {
                                showTreazureToast(context, e.message);
                              }
                            }
                          },
                        );
                      }(),
                    ],
                  ],
                  const SizedBox(height: 12),
                  TactileButton(
                    label: '取消',
                    variant: TactileButtonVariant.secondary,
                    expanded: true,
                    onPressed: migrating
                        ? null
                        : () => Navigator.of(sheetCtx).pop(),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openMemberAndSharingSheet(BuildContext context) async {
    final t = TreazureTheme.of(context);
    final members = widget.sharedAssetsFeed.members;
    final ownCount = widget.controller.activeAccounts.length;

    await showTreazureModalSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      builder: (sheetCtx) => TreazureBottomSheetShell(
        containerKey: const Key('accounts_sharing_sheet'),
        maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.8,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('家人资产共享（即将开放）', style: t.headlineSm),
              const SizedBox(height: 6),
              Text(
                '当前仅展示本账本账户；家人资产共享将于后续版本开放，点「+」始终只新增到我的账户。',
                style: t.bodySm.copyWith(color: t.inkSoft),
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ScopeOptionTile(
                        key: const Key('accounts_scope_self'),
                        title: '我的账户',
                        subtitle: '当前账本自有账户（$ownCount 个）',
                        selected: _selectedMemberId == null,
                        icon: Icons.account_balance_wallet_rounded,
                        badgeBg: t.mint,
                        onTap: () {
                          Navigator.of(sheetCtx).pop();
                          _selectScope(null);
                        },
                      ),
                      for (final member in members) ...[
                        const SizedBox(height: 8),
                        _ScopeOptionTile(
                          key: Key('accounts_scope_member_${member.userId}'),
                          title: member.displayName,
                          subtitle:
                              '已共享 ${member.sharedAccounts.length} 个账户 · 私有账户已隐藏',
                          selected: _selectedMemberId == member.userId,
                          icon: Icons.person_rounded,
                          badgeBg: t.butter,
                          onTap: () {
                            Navigator.of(sheetCtx).pop();
                            _selectScope(member.userId);
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (members.isEmpty ||
                  !widget.sharedAssetsFeed.isBackendAuthorized) ...[
                const SizedBox(height: 12),
                Container(
                  key: const Key('accounts_sharing_boundary_notice'),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: t.surfaceSunken,
                    borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
                    border: Border.all(
                      color: t.ink.withValues(alpha: 0.25),
                      width: 1.2,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        size: 18,
                        color: t.inkSoft,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          members.isEmpty
                              ? '当前仅展示本账本账户，家人资产共享将于后续版本开放。为保护隐私，共享账本与账单记录不会自动推断为公开账户。'
                              : '当前为只读显式共享视图：仅读取对方已授权共享的账户，私有账户已严格隔离。',
                          style: t.bodySm.copyWith(color: t.inkSoft),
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
  }

  Future<void> _openCalibrationPicker(
    BuildContext context,
    List<Account> accounts,
    Map<String, int> balances,
  ) async {
    final controller = widget.controller;
    if (!controller.isOwner || controller.isReadOnlyBook) {
      showTreazureToast(
        context,
        controller.isReadOnlyBook ? '只读副本不能校准账户余额' : kOwnerOnlyReasonText,
      );
      return;
    }
    if (accounts.isEmpty) {
      await _openCreateAccountTypeSheet(context);
      return;
    }
    if (accounts.length == 1) {
      await _openEditor(context, existing: accounts.first);
      return;
    }

    final t = TreazureTheme.of(context);
    final picked = await showTreazureModalSheet<Account>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      builder: (sheetCtx) => TreazureBottomSheetShell(
        maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.72,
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
                Expanded(child: Text('选择要校准余额的账户', style: t.headlineSm)),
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
    );
    if (picked != null && context.mounted) {
      await _openEditor(context, existing: picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final controller = widget.controller;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        // 会话切换（登录/登出）时自动回落到「我的账户」，避免跨会话残留成员选择。
        if (_lastWorkspaceSessionId != controller.workspaceSessionId) {
          _lastWorkspaceSessionId = controller.workspaceSessionId;
          _selectedMemberId = null;
        }

        final selectedMember = widget.sharedAssetsFeed.memberById(
          _selectedMemberId,
        );
        final isMemberView = selectedMember != null;

        final isOwner = controller.isOwner;
        final ownReadOnly = controller.isReadOnlyBook;
        final canManageOwn = isOwner && !ownReadOnly;
        final masked = controller.privacyMasked;
        final bookCurrency = controller.currentBook?.currency ?? 'CNY';

        final ownAccounts = controller.activeAccounts;
        final ownBalances = controller.accountBalances;
        final deletedNeedMigrate = isMemberView
            ? const <({Account account, int txCount})>[]
            : controller.deletedAccountsWithTransactions();

        // 根据当前视角同步构建唯一一组展示账户与汇总（绝不跨视角混算，绝无旧余额闪回）
        late final String primaryCurrency;
        late final int primaryNet;
        late final int primaryAssets;
        late final int primaryLiabilities;
        late final List<MapEntry<String, int>> otherCurrencies;
        late final List<_AccountDisplayItem> displayItems;

        if (isMemberView) {
          final sharedList = widget.sharedAssetsFeed.sharedAccountsOf(
            selectedMember.userId,
          );
          final summary = SharedAssetsFeed.summarize(sharedList);
          if (summary.netByCurrency.containsKey(bookCurrency) ||
              summary.netByCurrency.isEmpty) {
            primaryCurrency = bookCurrency;
          } else {
            primaryCurrency = summary.netByCurrency.keys.first;
          }
          primaryNet = summary.netByCurrency[primaryCurrency] ?? 0;
          primaryAssets = summary.assetsByCurrency[primaryCurrency] ?? 0;
          primaryLiabilities =
              summary.liabilitiesByCurrency[primaryCurrency] ?? 0;
          otherCurrencies = summary.netByCurrency.entries
              .where((e) => e.key != primaryCurrency)
              .toList(growable: false);
          displayItems = [
            for (final acc in sharedList)
              _AccountDisplayItem(
                id: acc.id,
                name: acc.name,
                accountType: acc.accountType,
                currency: acc.currency,
                balance: acc.balance,
                includeInNet: acc.includeInNet,
                ownAccount: null,
              ),
          ];
        } else {
          final nets = controller.netAssetsByCurrency();
          primaryCurrency = bookCurrency;
          var assetsSum = 0;
          var liabilitiesSum = 0;
          for (final acc in ownAccounts) {
            if (!acc.includeInNet || acc.currency != primaryCurrency) continue;
            final bal = ownBalances[acc.id] ?? acc.initialBalance;
            if (bal >= 0) {
              assetsSum += bal;
            } else {
              liabilitiesSum += -bal;
            }
          }
          primaryAssets = assetsSum;
          primaryLiabilities = liabilitiesSum;
          primaryNet = nets.containsKey(primaryCurrency)
              ? nets[primaryCurrency]!
              : (primaryAssets - primaryLiabilities);
          otherCurrencies = nets.entries
              .where((e) => e.key != primaryCurrency)
              .toList(growable: false);
          displayItems = [
            for (final acc in ownAccounts)
              _AccountDisplayItem(
                id: acc.id,
                name: acc.name,
                accountType: acc.accountType,
                currency: acc.currency,
                balance: ownBalances[acc.id] ?? acc.initialBalance,
                includeInNet: acc.includeInNet,
                ownAccount: acc,
              ),
          ];
        }

        final effectiveReadOnly = isMemberView || ownReadOnly;
        final canManageVisibleAccounts = !isMemberView && canManageOwn;

        // 资产首页合并现金、储蓄卡与电子钱包，编辑页仍使用各自类型。
        final byType = <String, List<_AccountDisplayItem>>{};
        for (final item in displayItems) {
          final group = switch (item.accountType) {
            'CREDIT' || 'INVEST' => item.accountType,
            _ => 'FUNDS',
          };
          byType.putIfAbsent(group, () => []).add(item);
        }

        final scopeKey = selectedMember?.userId ?? 'self';
        final topBarTitle = isMemberView
            ? '${selectedMember.displayName}的共享账户'
            : '我的账户';

        return Scaffold(
          backgroundColor: t.canvas,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                // 1. 固定顶栏（对照 Figma node 3:293）：左「我的账户」切换胶囊 + 右 资产共享 / + / 个人
                Padding(
                  key: const Key('accounts_top_bar'),
                  padding: const EdgeInsets.fromLTRB(
                    TreazureTheme.spaceMd,
                    TreazureTheme.spaceSm,
                    TreazureTheme.spaceMd,
                    TreazureTheme.spaceXs,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: _ScopeSwitcherPill(
                            key: const Key('accounts_member_switcher'),
                            label: topBarTitle,
                            isMemberView: isMemberView,
                            onTap: () => _openMemberAndSharingSheet(context),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        key: const Key('accounts_sharing_button'),
                        height: 38,
                        child: TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: t.ink,
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            minimumSize: const Size(0, 38),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () => _openMemberAndSharingSheet(context),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('资产共享', style: t.labelSm),
                              const Icon(Icons.chevron_right_rounded, size: 14),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _CircleIconAction(
                        key: const Key('accounts_add_button'),
                        tooltip: '添加账户',
                        icon: Icons.add_rounded,
                        backgroundColor: canManageOwn
                            ? t.surface
                            : t.readOnlySurface,
                        foregroundColor: canManageOwn ? t.ink : t.readOnlyInk,
                        borderColor: canManageOwn ? t.ink : t.readOnlyInk,
                        showShadow: canManageOwn,
                        onTap: () {
                          if (!canManageOwn) {
                            showTreazureToast(
                              context,
                              ownReadOnly
                                  ? '只读副本不能新增或修改账户'
                                  : kOwnerOnlyReasonText,
                            );
                            return;
                          }
                          _openCreateAccountTypeSheet(context);
                        },
                      ),
                      const SizedBox(width: 8),
                      _CircleIconAction(
                        key: const Key('accounts_profile_button'),
                        tooltip: '个人',
                        icon: Icons.person_outline_rounded,
                        badgeCount:
                            controller.openConflicts.length +
                            controller.totalRejectedCount,
                        onTap: () => _openProfile(context),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: TreazureRefreshBox(
                    enabled: !ownReadOnly && !controller.isGuest,
                    onRefresh: () async => controller.syncNow(),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: ClampingScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(
                        TreazureTheme.spaceMd,
                        TreazureTheme.spaceXs,
                        TreazureTheme.spaceMd,
                        112,
                      ),
                      children: [
                        // 2. 奶油黄右上缺口异形净资产 Hero 卡（按当前视角同步切换，零旧余额闪回）
                        KeyedSubtree(
                          key: ValueKey('accounts_hero_scope_$scopeKey'),
                          child: NotchedMascotHeroCard(
                            key: const Key('accounts_hero_card'),
                            mascot: OfficialHeroMascot.accounts,
                            readOnly: effectiveReadOnly,
                            backgroundColor: t.butter,
                            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _CompactPrivacyButton(
                                        key: const Key(
                                          'accounts_privacy_toggle',
                                        ),
                                        masked: masked,
                                        onTap: () async {
                                          await controller
                                              .togglePrivacyMasked();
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
                                      if (masked) ...[
                                        const SizedBox(width: 6),
                                        Text(
                                          '已隐藏',
                                          style: t.labelSm.copyWith(
                                            color: effectiveReadOnly
                                                ? t.readOnlyInk
                                                : t.onAccentInk,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                Text(
                                  isMemberView
                                      ? '${selectedMember.displayName} · 已共享净资产'
                                      : (otherCurrencies.isNotEmpty
                                            ? '净资产 ($primaryCurrency)'
                                            : '净资产'),
                                  textAlign: TextAlign.center,
                                  style: t.labelSm.copyWith(
                                    color: effectiveReadOnly
                                        ? t.readOnlyInk
                                        : t.onAccentInk,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Align(
                                  key: const Key('accounts_net_amount'),
                                  alignment: Alignment.center,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: masked
                                        ? Text(
                                            '****',
                                            style: t.amountXl.copyWith(
                                              color: effectiveReadOnly
                                                  ? t.readOnlyInk
                                                  : t.onAccentInk,
                                            ),
                                          )
                                        : MoneyText(
                                            minorUnits: primaryNet,
                                            currency: primaryCurrency,
                                            size: MoneySize.xl,
                                            color: effectiveReadOnly
                                                ? t.readOnlyInk
                                                : t.onAccentInk,
                                          ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: SummaryMoneyCell(
                                        key: const Key('accounts_total_assets'),
                                        label: '总资产',
                                        amountKey: const Key(
                                          'accounts_assets_amount',
                                        ),
                                        masked: masked,
                                        currency: primaryCurrency,
                                        minorUnits: primaryAssets,
                                        fill: effectiveReadOnly
                                            ? t.surface
                                            : Color.alphaBlend(
                                                t.mint.withValues(alpha: .32),
                                                t.butter,
                                              ),
                                        labelColor: effectiveReadOnly
                                            ? t.readOnlyInk
                                            : t.onAccentInk,
                                        valueColor: effectiveReadOnly
                                            ? t.readOnlyInk
                                            : t.onAccentInk,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: SummaryMoneyCell(
                                        key: const Key(
                                          'accounts_total_liabilities',
                                        ),
                                        label: '总负债',
                                        amountKey: const Key(
                                          'accounts_liabilities_amount',
                                        ),
                                        masked: masked,
                                        currency: primaryCurrency,
                                        minorUnits: -primaryLiabilities,
                                        fill: effectiveReadOnly
                                            ? t.surface
                                            : Color.alphaBlend(
                                                t.coralSoft.withValues(
                                                  alpha: .57,
                                                ),
                                                t.butter,
                                              ),
                                        labelColor: effectiveReadOnly
                                            ? t.readOnlyInk
                                            : t.onAccentInk,
                                        valueColor: effectiveReadOnly
                                            ? t.readOnlyInk
                                            : t.onAccentInk,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                if (isMemberView)
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '仅展示对方已共享账户，私有账户已隐藏',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: t.bodySm.copyWith(
                                            color: t.readOnlyInk,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      TactileCard(
                                        key: const Key(
                                          'accounts_back_to_self_button',
                                        ),
                                        radius: TreazureTheme.radiusPill,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        onTap: () => _selectScope(null),
                                        child: Text('切回我的账户', style: t.labelSm),
                                      ),
                                    ],
                                  )
                                else ...[
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _HeroFooterPill(
                                          icon: Icons.currency_exchange_rounded,
                                          backgroundColor: t.mint,
                                          foregroundColor: t.onAccentInk,
                                          label: otherCurrencies.isNotEmpty
                                              ? '跨币种转账'
                                              : '转账',
                                          onTap: () {
                                            if (ownReadOnly) {
                                              showTreazureToast(
                                                context,
                                                '只读副本暂不支持记账',
                                              );
                                              return;
                                            }
                                            showTransactionEditorSheet(
                                              context,
                                              controller: controller,
                                              initialTxType: TxType.transfer,
                                            );
                                          },
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: _HeroFooterPill(
                                          icon: Icons.tune_rounded,
                                          backgroundColor: t.surface,
                                          foregroundColor: t.ink,
                                          label: '余额校准',
                                          onTap: () => _openCalibrationPicker(
                                            context,
                                            ownAccounts,
                                            ownBalances,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      _HeroFooterPill(
                                        key: const Key(
                                          'open_categories_button',
                                        ),
                                        icon: Icons.category_outlined,
                                        backgroundColor: t.surface,
                                        foregroundColor: t.ink,
                                        label: '分类管理',
                                        compact: true,
                                        onTap: () => Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) => CategoriesPage(
                                              controller: controller,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),

                        // 多币种净资产独立卡片（奶油黄底，绝不做汇率折算）
                        if (otherCurrencies.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          TactileCard(
                            key: const Key('accounts_other_currencies_card'),
                            backgroundColor: t.butter,
                            radius: TreazureTheme.radiusXl,
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '其他币种净资产（独立统计，不做汇率折算）',
                                  style: t.labelMd.copyWith(
                                    color: t.onAccentInk,
                                  ),
                                ),
                                const SizedBox(height: 8),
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
                                          color: t.surface,
                                          borderRadius: BorderRadius.circular(
                                            TreazureTheme.radiusPill,
                                          ),
                                          border: Border.all(
                                            color: t.ink,
                                            width: 1.5,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              '${entry.key} ',
                                              style: t.labelSm.copyWith(
                                                color: t.inkSoft,
                                              ),
                                            ),
                                            if (masked)
                                              Text('****', style: t.labelMd)
                                            else
                                              MoneyText(
                                                minorUnits: entry.value,
                                                currency: entry.key,
                                                size: MoneySize.sm,
                                              ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],

                        // 成员共享只读边界提示 或 非所有者/只读明确提示
                        if (isMemberView) ...[
                          const SizedBox(height: TreazureTheme.spaceMd),
                          TactileCard(
                            key: const Key('accounts_member_readonly_banner'),
                            backgroundColor: t.readOnlySurface,
                            readOnly: true,
                            child: Row(
                              children: [
                                Icon(
                                  Icons.visibility_outlined,
                                  size: 18,
                                  color: t.readOnlyInk,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '正在只读查看「${selectedMember.displayName}」的已共享账户；点右上角「+」仍只新增到我的账户。',
                                    style: t.bodySm.copyWith(
                                      color: t.readOnlyInk,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else if (!canManageOwn) ...[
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
                                    ownReadOnly
                                        ? '只读副本不能新增或修改账户'
                                        : kOwnerOnlyReasonText,
                                    style: t.bodySm.copyWith(
                                      color: t.readOnlyInk,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        // 已删除账户离线账单迁移提示（仅本人视角）
                        if (deletedNeedMigrate.isNotEmpty) ...[
                          const SizedBox(height: TreazureTheme.spaceMd),
                          TactileCard(
                            key: const Key('accounts_deleted_migration_banner'),
                            backgroundColor: t.coralSoft,
                            onTap: () => _openDeletedAccountMigrationSheet(
                              context,
                              deletedNeedMigrate,
                              ownAccounts,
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
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: t.coralInk,
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: TreazureTheme.spaceMd),

                        // 3. 按 5 大账户类型分组卡片
                        if (displayItems.isEmpty)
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
                                    isMemberView
                                        ? '「${selectedMember.displayName}」暂未共享任何账户'
                                        : '还没有任何账户，点右上角「+」即可新增到我的账户',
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
                                    key: ValueKey(
                                      'accounts_group_${scopeKey}_$type',
                                    ),
                                    type: type,
                                    title: type == 'FUNDS'
                                        ? '资金'
                                        : accountTypeLabel(type),
                                    items: byType[type]!,
                                    masked: masked,
                                    readOnly: effectiveReadOnly,
                                    canManage: canManageVisibleAccounts,
                                    isMemberView: isMemberView,
                                    badgeBgForType: (type) =>
                                        _badgeBgForType(t, type),
                                    iconForType: _iconForType,
                                    controller: widget.controller,
                                    onTapItem: (item) {
                                      if (isMemberView) {
                                        showTreazureToast(
                                          context,
                                          '对方已共享账户仅支持只读查看',
                                        );
                                        return;
                                      }
                                      if (!canManageOwn) {
                                        showTreazureToast(
                                          context,
                                          ownReadOnly
                                              ? '只读副本不能修改账户'
                                              : kOwnerOnlyReasonText,
                                        );
                                        return;
                                      }
                                      if (item.ownAccount != null) {
                                        _openEditor(
                                          context,
                                          existing: item.ownAccount,
                                        );
                                      }
                                    },
                                  ),
                                ),
                              ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AccountDisplayItem {
  const _AccountDisplayItem({
    required this.id,
    required this.name,
    required this.accountType,
    required this.currency,
    required this.balance,
    required this.includeInNet,
    required this.ownAccount,
  });

  final String id;
  final String name;
  final String accountType;
  final String currency;
  final int balance;
  final bool includeInNet;
  final Account? ownAccount;
}

class _ScopeSwitcherPill extends StatelessWidget {
  const _ScopeSwitcherPill({
    super.key,
    required this.label,
    required this.isMemberView,
    required this.onTap,
  });

  final String label;
  final bool isMemberView;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Semantics(
      label: '切换账户视角：$label',
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(TreazureTheme.radiusPill),
          onTap: onTap,
          child: Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: isMemberView ? t.butter : t.surface,
              borderRadius: BorderRadius.circular(TreazureTheme.radiusPill),
              border: Border.all(
                color: t.ink,
                width: TreazureTheme.strokeHairline,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: t.butter,
                    shape: BoxShape.circle,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.person_outline_rounded,
                      size: 14,
                      color: t.onAccentInk,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.labelLg.copyWith(
                      fontWeight: FontWeight.w800,
                      color: isMemberView ? t.onAccentInk : t.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: isMemberView ? t.onAccentInk : t.ink,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ScopeOptionTile extends StatelessWidget {
  const _ScopeOptionTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.icon,
    required this.badgeBg,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final IconData icon;
  final Color badgeBg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return TactileCard(
      backgroundColor: selected ? t.mint.withValues(alpha: 0.25) : t.surface,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      showShadow: false,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: t.ink, width: 1.5),
            ),
            child: Icon(icon, size: 18, color: t.onAccentInk),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: t.labelLg),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodySm.copyWith(color: t.inkSoft),
                ),
              ],
            ),
          ),
          if (selected)
            Icon(Icons.check_circle_rounded, size: 20, color: t.mintInk),
        ],
      ),
    );
  }
}

class _CompactPrivacyButton extends StatelessWidget {
  const _CompactPrivacyButton({
    super.key,
    required this.masked,
    required this.onTap,
  });

  final bool masked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final label = masked ? '显示金额' : '隐藏金额';
    return Semantics(
      label: label,
      button: true,
      child: Tooltip(
        message: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(TreazureTheme.radiusPill),
            onTap: onTap,
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: t.surface,
                shape: BoxShape.circle,
                border: Border.all(color: t.ink, width: 1.5),
              ),
              child: Icon(
                masked
                    ? Icons.visibility_off_rounded
                    : Icons.visibility_rounded,
                size: 16,
                color: t.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AccountTypeGroupCard extends StatelessWidget {
  const _AccountTypeGroupCard({
    super.key,
    required this.type,
    required this.title,
    required this.items,
    required this.masked,
    required this.readOnly,
    required this.canManage,
    required this.isMemberView,
    required this.badgeBgForType,
    required this.iconForType,
    required this.controller,
    required this.onTapItem,
  });

  final String type;
  final String title;
  final List<_AccountDisplayItem> items;
  final bool masked;
  final bool readOnly;
  final bool canManage;
  final bool isMemberView;
  final Color Function(String) badgeBgForType;
  final IconData Function(String) iconForType;
  final TreazureController controller;
  final ValueChanged<_AccountDisplayItem> onTapItem;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);

    // 组小计按币种独立汇总，绝不跨币种相加
    final subtotalsByCurrency = <String, int>{};
    for (final item in items) {
      subtotalsByCurrency[item.currency] =
          (subtotalsByCurrency[item.currency] ?? 0) + item.balance;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 112),
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.labelLg,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: masked
                    ? Text('****', style: t.labelMd.copyWith(color: t.inkSoft))
                    : Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        alignment: WrapAlignment.end,
                        children: [
                          for (final entry in subtotalsByCurrency.entries)
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '合计 ',
                                    style: t.labelSm.copyWith(
                                      color: t.ink,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  MoneyText(
                                    minorUnits: entry.value,
                                    currency: entry.key,
                                    size: MoneySize.sm,
                                    color: t.ink,
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          TactileCard(
            readOnly: readOnly,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: _AccountRow(
              item: items[i],
              masked: masked,
              readOnly: readOnly,
              canManage: canManage,
              isMemberView: isMemberView,
              badgeBg: badgeBgForType(items[i].accountType),
              icon: iconForType(items[i].accountType),
              isCreditGroup: type == 'CREDIT',
              controller: controller,
              onTap: () => onTapItem(items[i]),
            ),
          ),
        ],
      ],
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({
    required this.item,
    required this.masked,
    required this.readOnly,
    required this.canManage,
    required this.isMemberView,
    required this.badgeBg,
    required this.icon,
    required this.isCreditGroup,
    required this.controller,
    required this.onTap,
  });

  final _AccountDisplayItem item;
  final bool masked;
  final bool readOnly;
  final bool canManage;
  final bool isMemberView;
  final Color badgeBg;
  final IconData icon;
  final bool isCreditGroup;
  final TreazureController controller;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final isNegative = item.balance < 0;
    final balanceColor = isNegative || isCreditGroup
        ? (isNegative ? t.coralInk : t.ink)
        : (item.accountType == 'INVEST' ? t.mintInk : t.ink);

    return InkWell(
      borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: readOnly ? t.readOnlySurface : badgeBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: readOnly ? t.readOnlyInk : t.ink,
                      width: 1.8,
                    ),
                  ),
                  child: Icon(
                    icon,
                    size: 20,
                    color: readOnly ? t.readOnlyInk : t.onAccentInk,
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
                            item.name,
                            style: t.bodyMd.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (!item.includeInNet)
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
                                border: Border.all(color: t.ink, width: 1.2),
                              ),
                              child: Text(
                                '不计入净资产',
                                style: t.labelSm.copyWith(
                                  color: t.onAccentInk,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 120),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: masked
                            ? Text(
                                '****',
                                style: t.headlineSm.copyWith(
                                  color: balanceColor,
                                ),
                              )
                            : MoneyText(
                                minorUnits: item.balance,
                                currency: item.currency,
                                size: MoneySize.md,
                                color: balanceColor,
                              ),
                      ),
                      if (isMemberView)
                        Text(
                          '已共享 · 只读',
                          style: t.bodySm.copyWith(color: t.readOnlyInk),
                        )
                      else if (!canManage && !readOnly)
                        Text(
                          '仅所有者可校准',
                          style: t.bodySm.copyWith(color: t.readOnlyInk),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (isCreditGroup) ...[
              const SizedBox(height: 8),
              _CreditLimitLine(
                item: item,
                masked: masked,
                controller: controller,
                canSet: canManage && !readOnly && !isMemberView,
              ),
            ],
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
    this.backgroundColor,
    this.foregroundColor,
    this.borderColor,
    this.showShadow = true,
    this.badgeCount = 0,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color? borderColor;
  final bool showShadow;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final iconWidget = Icon(icon, size: 19, color: foregroundColor ?? t.ink);
    return Semantics(
      label: tooltip,
      button: true,
      child: Tooltip(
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
                color: backgroundColor ?? t.surface,
                shape: BoxShape.circle,
                border: Border.all(
                  color: borderColor ?? t.ink,
                  width: TreazureTheme.strokeHairline,
                ),
              ),
              child: Center(
                child: badgeCount > 0
                    ? Badge.count(count: badgeCount, child: iconWidget)
                    : iconWidget,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroFooterPill extends StatelessWidget {
  const _HeroFooterPill({
    super.key,
    required this.icon,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.label,
    required this.onTap,
    this.compact = false,
  });

  final IconData icon;
  final Color backgroundColor;
  final Color foregroundColor;
  final String label;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(TreazureTheme.radiusPill),
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 10 : 10,
            vertical: 9,
          ),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(TreazureTheme.radiusPill),
            border: Border.all(color: t.ink, width: 1.6),
            boxShadow: t.hardSm,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 15, color: foregroundColor),
                const SizedBox(width: 4),
                Text(
                  label,
                  maxLines: 1,
                  style: t.labelMd.copyWith(
                    color: foregroundColor,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 信用卡额度行（对齐 Figma `03 资产 node 3:293` 信用额度卡片区）：
/// 额度条 + 总额度 / 可用额度；额度缺失时提供「设置额度」入口而非 0% 空条。
class _CreditLimitLine extends StatelessWidget {
  const _CreditLimitLine({
    required this.item,
    required this.masked,
    required this.controller,
    required this.canSet,
  });

  final _AccountDisplayItem item;
  final bool masked;
  final TreazureController controller;
  final bool canSet;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final limit = item.ownAccount?.creditLimit;
    final repaymentDay = item.ownAccount?.repaymentDay;
    if (limit == null) {
      if (!canSet && repaymentDay == null) return const SizedBox.shrink();
      return Row(
        children: [
          Flexible(
            child: Text(
              repaymentDay != null
                  ? '未设置额度 · 每月 $repaymentDay 日还款'
                  : '未设置额度',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.bodySm.copyWith(color: t.inkSoft),
            ),
          ),
          if (canSet) ...[
            const Spacer(),
            TextButton(
              key: const Key('credit_limit_set_button'),
              onPressed: () => _setCreditLimitSheet(
                context,
                controller: controller,
                account: item.ownAccount!,
              ),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                '设置额度',
                style: t.labelSm.copyWith(
                  color: t.mintInk,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ],
      );
    }

    final used = item.balance < 0 ? -item.balance : 0;
    final over = used > limit;
    final available = over ? 0 : limit - used;
    final fraction = limit <= 0 ? 0.0 : (used / limit).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 8,
          decoration: BoxDecoration(
            color: t.progressTrack,
            borderRadius: BorderRadius.circular(TreazureTheme.radiusPill),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(TreazureTheme.radiusPill),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: fraction,
                child: Container(color: over ? t.progressOver : t.coral),
              ),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            Expanded(
              child: Text(
                masked
                    ? '总额度 ****'
                    : '总额度 ${formatMoney(limit, currency: item.currency)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.bodySm.copyWith(color: t.inkSoft),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                masked
                    ? '可用：****'
                    : over
                    ? '已用 ${formatMoney(used, currency: item.currency)} · 超出额度'
                    : '可用：${formatMoney(available, currency: item.currency)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: t.bodySm.copyWith(color: over ? t.coralInk : t.inkSoft),
              ),
            ),
          ],
        ),
        if (repaymentDay != null) ...[
          const SizedBox(height: 2),
          Text(
            '每月 $repaymentDay 日还款',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.labelSm.copyWith(color: t.inkSoft),
          ),
        ],
      ],
    );
  }
}

/// 设置信用卡额度（已纳入端云同步）。
Future<void> _setCreditLimitSheet(
  BuildContext context, {
  required TreazureController controller,
  required Account account,
}) async {
  await showTreazureModalSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    builder: (ctx) => _CreditLimitSheet(
      controller: controller,
      account: account,
      hostContext: context,
    ),
  );
}

class _CreditLimitSheet extends StatefulWidget {
  const _CreditLimitSheet({
    required this.controller,
    required this.account,
    required this.hostContext,
  });

  final TreazureController controller;
  final Account account;
  final BuildContext hostContext;

  @override
  State<_CreditLimitSheet> createState() => _CreditLimitSheetState();
}

class _CreditLimitSheetState extends State<_CreditLimitSheet> {
  late final TextEditingController _ctrl;
  String? _err;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(
      text: widget.account.creditLimit == null
          ? ''
          : minorUnitsToEditableString(
              widget.account.creditLimit!,
              currency: widget.account.currency,
            ),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final parsed = parseMinorUnitsInput(
      _ctrl.text.trim(),
      currency: widget.account.currency,
    );
    if (parsed == null || parsed <= 0 || parsed > kMaxAmount) {
      setState(() => _err = '额度需为正金额');
      return;
    }
    setState(() {
      _saving = true;
      _err = null;
    });
    try {
      await widget.controller.updateAccount(
        widget.account.id,
        creditLimit: parsed,
      );
      if (mounted) {
        Navigator.of(context).pop();
      }
      if (widget.hostContext.mounted) {
        showTreazureToast(widget.hostContext, '已保存信用卡额度');
      }
    } on LedgerValidationException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _err = e.message;
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _saving = false;
          _err = '保存失败，请稍后重试';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = TreazureTheme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: TreazureBottomSheetShell(
        containerKey: const Key('credit_limit_sheet'),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('设置信用卡额度', style: theme.headlineMd),
              const SizedBox(height: 6),
              Text(
                '用于展示信用额度与计算可用额度，已纳入端云同步。',
                style: theme.bodySm.copyWith(color: theme.inkSoft),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('credit_limit_sheet_field'),
                controller: _ctrl,
                enabled: !_saving,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: '额度 (${widget.account.currency})',
                ),
              ),
              if (_err != null) ...[
                const SizedBox(height: 6),
                Text(
                  _err!,
                  style: theme.bodySm.copyWith(color: theme.coralInk),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TactileButton(
                      label: '取消',
                      variant: TactileButtonVariant.secondary,
                      expanded: true,
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TactileButton(
                      key: const Key('credit_limit_sheet_save_button'),
                      label: _saving ? '保存中…' : '保存',
                      expanded: true,
                      onPressed: _saving ? null : _submit,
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
