/// 17 重新连接账本向导页（对齐正式原型 390×869，v1-17）。
///
/// 覆盖：
/// - 区分本机无未同步改动（一键同步最新账本）与有未同步改动（三选一）
/// - 奶油黄云朵角色头图 + 三列未上传改动统计（离线新建 / 修改旧账单 / 删除旧账单）
/// - 三选一按安全度排序：
///   1) 浅绿推荐卡：导出并同步最新账本（零隐性丢账）
///   2) 白色卡片：仅带入离线新建账单（支持缺失账户同屏重选）
///   3) 底部淡红危险按钮：放弃本机未同步修改（强二次确认，不默认执行）
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../data/local/app_database.dart';
import '../../data/sync/sync_outcome.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/money.dart';
import '../../domain/sync/app_terminology.dart';
import '../../domain/sync/sync_api.dart';
import '../theme/treazure_theme.dart';
import '../widgets/luo_xiaohei_assets.dart';
import '../widgets/money_widgets.dart';
import '../widgets/tactile_components.dart';
import '../widgets/treazure_plugins.dart';

class EpochAlignWizardPage extends StatefulWidget {
  const EpochAlignWizardPage({super.key, required this.controller});

  final TreazureController controller;

  @override
  State<EpochAlignWizardPage> createState() => _EpochAlignWizardPageState();
}

class _EpochAlignWizardPageState extends State<EpochAlignWizardPage> {
  static const String _kUncategorizedSentinel = '__uncategorized__';

  LocalUnsyncedBreakdown? _breakdown;
  final Set<String> _selectedNewIds = {};
  final Map<String, ({String accountId, String? categoryId})> _remaps = {};
  String? _error;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    _loadBreakdown();
  }

  Future<void> _loadBreakdown() async {
    final bd = await widget.controller.inspectUnsyncedBreakdown();
    if (mounted) {
      setState(() {
        _breakdown = bd;
        _selectedNewIds
          ..clear()
          ..addAll(bd.offlineCreatedTxs.map((t) => t.id));
      });
    }
  }

  Future<void> _runChoice(
    EpochAlignmentChoice choice, {
    bool skipConfirm = false,
  }) async {
    if (choice == EpochAlignmentChoice.discardAndAlign && !skipConfirm) {
      final bd = _breakdown;
      final ok = await showCriticalConfirmDialog(
        context,
        title: '确认放弃本机未同步的修改？',
        confirmLabel: '放弃未同步修改并立即对齐',
        body: Text(
          '本机还有 ${bd?.totalDirtyRows ?? 0} 条未上传改动和 ${bd?.openConflicts ?? 0} 笔待确认冲突。继续执行将清空这些本地未上传内容，直接拉取云端最新账本。',
        ),
      );
      if (!ok) return;
    }

    setState(() {
      _running = true;
      _error = null;
    });

    try {
      String? exportedJson;
      final res = await widget.controller.alignAfterEpochMismatch(
        choice: choice,
        carryOverIds: _selectedNewIds.toList(),
        remappedParents: _remaps,
        onRescueExport: (export) async {
          exportedJson = await widget.controller.exportRescueJson();
        },
      );
      if (!mounted) return;
      if (exportedJson != null) {
        await showExportPreviewSheet(
          context,
          title: '已为你导出本机未同步记录',
          subtitle: '账本已同步到云端最新状态，以下备份可复制留底',
          content: exportedJson!,
        );
      } else if (res.rejectedCarryOver.isNotEmpty) {
        setState(() {
          _error =
              '有 ${res.rejectedCarryOver.length} 笔离线新建账单原账户或分类已在新账本中不存在，已暂停带入；请在下方重选账户或分类后再试。';
        });
        await _loadBreakdown();
        return;
      }
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      }
    } on SyncApiException catch (e) {
      if (mounted) {
        setState(() => _error = humanizeApiError(e.code, e.message));
      }
    } on Object catch (_) {
      if (mounted) {
        setState(() => _error = '重新连接账本失败，本机数据已安全保留，请稍后重试');
      }
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;
    final bookName = c.currentBook?.name ?? '当前账本';
    final headline = epochMismatchHeadline(c.lastEpochChange, bookName);
    final bd = _breakdown;
    final activeAccs = c.activeAccounts;
    final activeCats = c.activeCategories;

    return Scaffold(
      backgroundColor: t.canvas,
      body: SafeArea(
        child: bd == null
            ? const TreazureLoadingView(message: '正在读取本机未上传明细…')
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: [
                  // 顶栏：返回方钮 + 重新连接账本
                  Row(
                    children: [
                      const TreazureBackButton(),
                      const SizedBox(width: 12),
                      Expanded(child: Text('重新连接账本', style: t.headlineMd)),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // 奶油黄云朵角色说明卡
                  TactileCard(
                    radius: TreazureTheme.radiusXl,
                    backgroundColor: t.softButter,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const LuoIllustration(
                          asset: LuoAsset.spatialSyncHero,
                          width: 92,
                          height: 76,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                headline,
                                style: t.headlineSm.copyWith(
                                  color: t.isDark ? t.ink : t.onAccentInk,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '本机已暂停自动同步，避免旧记录覆盖刚还原的账本。其他账本仍可正常使用。',
                                style: t.bodySm.copyWith(color: t.inkSoft),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (_error != null)
                    StickyBanner(
                      title: _error!,
                      accentColor: t.coralSoft,
                      icon: Icons.error_outline,
                    ),

                  if (!bd.hasChanges) ...[
                    TactileCard(
                      radius: TreazureTheme.radiusXl,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('本机无未上传修改，可直接同步最新账本', style: t.headlineSm),
                          const SizedBox(height: 6),
                          Text(
                            '你本机没有尚未上传的改动，一键对齐后即可继续正常记账。',
                            style: t.bodySm,
                          ),
                          const SizedBox(height: 14),
                          TactileButton(
                            key: const Key('align_one_tap_sync_button'),
                            label: _running ? '同步中…' : '立即同步',
                            expanded: true,
                            onPressed: _running
                                ? null
                                : () => _runChoice(
                                    EpochAlignmentChoice.discardAndAlign,
                                    skipConfirm: true,
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    // 本机尚未上传的改动三列统计
                    Row(
                      children: [
                        Text('本机尚未上传的改动', style: t.labelLg),
                        const Spacer(),
                        Text(
                          '共 ${bd.totalDirtyRows} 笔',
                          style: t.bodySm.copyWith(color: t.inkSoft),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TactileCard(
                      radius: TreazureTheme.radiusXl,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: t.surfaceSunken,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: t.ink,
                                width: TreazureTheme.strokeHairline,
                              ),
                            ),
                            child: IntrinsicHeight(
                              child: Row(
                                children: [
                                  _metricCol(
                                    t,
                                    '离线新建',
                                    '${bd.offlineCreatedTxs.length} 笔',
                                    t.isDark ? t.mint : t.mintInk,
                                  ),
                                  VerticalDivider(
                                    width: 1,
                                    thickness: 1,
                                    color: t.divider,
                                  ),
                                  _metricCol(
                                    t,
                                    '修改旧账单',
                                    '${bd.modifiedSyncedTxs.length} 笔',
                                    t.ink,
                                  ),
                                  VerticalDivider(
                                    width: 1,
                                    thickness: 1,
                                    color: t.divider,
                                  ),
                                  _metricCol(
                                    t,
                                    '删除旧账单',
                                    '${bd.deletedSyncedTxs.length} 笔',
                                    t.ink,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            '只能带入离线新建的账单。对旧账单的修改和删除可导出留存，不能直接应用到已还原的账本。',
                            style: t.bodySm,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // 选项 1：浅绿推荐卡（导出并同步）
                    TactileCard(
                      radius: TreazureTheme.radiusXl,
                      backgroundColor: t.softMint,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text('导出并同步最新账本', style: t.headlineSm),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: t.mint,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: t.ink,
                                    width: TreazureTheme.strokeHairline,
                                  ),
                                ),
                                child: Text(
                                  '推荐',
                                  style: t.labelSm.copyWith(
                                    color: t.onAccentInk,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '先导出全部未上传改动与冲突记录，再从云端拉取最新账本。导出的记录可供后续核对。',
                            style: t.bodySm,
                          ),
                          const SizedBox(height: 12),
                          TactileButton(
                            key: const Key('align_export_and_sync_button'),
                            label: _running ? '处理中…' : '导出并同步',
                            icon: Icons.download_outlined,
                            expanded: true,
                            onPressed: _running
                                ? null
                                : () => _runChoice(
                                    EpochAlignmentChoice.exportAndAlign,
                                  ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 选项 2：仅带入离线新建账单
                    if (bd.offlineCreatedTxs.isNotEmpty) ...[
                      TactileCard(
                        radius: TreazureTheme.radiusXl,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: t.butter,
                                    borderRadius: BorderRadius.circular(11),
                                    border: Border.all(
                                      color: t.ink,
                                      width: 1.6,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.checklist_rounded,
                                    size: 20,
                                    color: t.onAccentInk,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text('仅带入离线新建账单', style: t.labelLg),
                                      Text(
                                        '选择要带入的账单，必要时重新指定账户或分类',
                                        style: t.bodySm,
                                      ),
                                    ],
                                  ),
                                ),
                                StatusPill(
                                  label:
                                      '离线新建 ${bd.offlineCreatedTxs.length} 笔',
                                  accentColor: t.mint,
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            for (final tx in bd.offlineCreatedTxs)
                              _carryOverTile(
                                context,
                                tx,
                                activeAccs,
                                activeCats,
                              ),
                            const SizedBox(height: 8),
                            TactileButton(
                              key: const Key('align_keep_new_only_button'),
                              label: '仅带入选中新建并同步',
                              variant: TactileButtonVariant.secondary,
                              expanded: true,
                              onPressed: _running || _selectedNewIds.isEmpty
                                  ? null
                                  : () => _runChoice(
                                      EpochAlignmentChoice.keepNewOnly,
                                    ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // 选项 3：放弃本机未同步修改（需再次确认）
                    TactileButton(
                      key: const Key('align_discard_button'),
                      label: '放弃本机未同步修改',
                      variant: TactileButtonVariant.danger,
                      expanded: true,
                      onPressed: _running
                          ? null
                          : () => _runChoice(
                              EpochAlignmentChoice.discardAndAlign,
                            ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '此操作会丢弃未上传的内容，执行前需再次确认。',
                      style: t.labelSm.copyWith(color: t.inkSoft),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ),
      ),
    );
  }

  Widget _metricCol(TreazureTheme t, String label, String value, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text(label, style: t.labelSm.copyWith(color: t.inkSoft)),
          const SizedBox(height: 4),
          Text(
            value,
            style: t.headlineSm.copyWith(
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  String _categoryOptionLabel(Category cat, Map<String, Category> catById) {
    final parentId = cat.parentId;
    if (parentId == null) return cat.name;
    final parent = catById[parentId];
    return parent == null ? cat.name : '${parent.name} / ${cat.name}';
  }

  Widget _carryOverTile(
    BuildContext context,
    LedgerTransaction tx,
    List<Account> activeAccs,
    List<Category> activeCats,
  ) {
    final t = TreazureTheme.of(context);
    final selected = _selectedNewIds.contains(tx.id);
    final hasRemap = _remaps.containsKey(tx.id);
    final remap = _remaps[tx.id];
    final currentAccountId = hasRemap ? remap!.accountId : tx.accountId;
    final currentCategoryId = hasRemap ? remap!.categoryId : tx.categoryId;

    final originalAccountMissing = !activeAccs.any((a) => a.id == tx.accountId);
    final accountMissing = !activeAccs.any((a) => a.id == currentAccountId);

    final originalCategoryMissing =
        tx.txType != TxType.transfer &&
        tx.categoryId != null &&
        !activeCats.any((cat) => cat.id == tx.categoryId);
    final categoryMissing =
        tx.txType != TxType.transfer &&
        currentCategoryId != null &&
        !activeCats.any((cat) => cat.id == currentCategoryId);

    final hasUnresolved = accountMissing || categoryMissing;
    final txCurrency =
        widget.controller.accountById(tx.accountId)?.currency ??
        widget.controller.accountById(currentAccountId)?.currency ??
        widget.controller.currentBook?.currency ??
        'CNY';

    final matchingCats = [
      for (final cat in activeCats)
        if (cat.txType == tx.txType) cat,
    ];
    final activeCatById = {for (final cat in activeCats) cat.id: cat};

    final String? selectedCategoryValue;
    if (!hasRemap || categoryMissing) {
      selectedCategoryValue = null;
    } else if (currentCategoryId == null) {
      selectedCategoryValue = _kUncategorizedSentinel;
    } else {
      selectedCategoryValue = currentCategoryId;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: t.surfaceSunken,
        borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
        border: Border.all(
          color: hasUnresolved ? t.coralInk : t.divider,
          width: TreazureTheme.strokeHairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Checkbox(
                value: selected,
                onChanged: (v) => setState(() {
                  if (v == true) {
                    _selectedNewIds.add(tx.id);
                  } else {
                    _selectedNewIds.remove(tx.id);
                  }
                }),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tx.note?.isNotEmpty == true ? tx.note! : '离线新建账单',
                      style: t.labelMd,
                    ),
                    Text(formatDateTimeShort(tx.occurredAtMs), style: t.bodySm),
                  ],
                ),
              ),
              MoneyText(
                minorUnits: tx.amount,
                currency: txCurrency,
                size: MoneySize.sm,
              ),
            ],
          ),
          if (originalAccountMissing) ...[
            const SizedBox(height: 6),
            if (activeAccs.isEmpty)
              Text(
                '当前账本暂无可用账户，无法直接带入此账单；请先选择「导出并同步最新账本」保留记录，或在同步后新建账户再补记。',
                key: Key('align_no_active_accounts_hint_${tx.id}'),
                style: t.bodySm.copyWith(color: t.coralInk),
              )
            else ...[
              Text(
                accountMissing ? '原关联账户已不存在，请重选账户：' : '已重新指定归属账户：',
                style: t.bodySm.copyWith(
                  color: accountMissing ? t.coralInk : t.inkSoft,
                ),
              ),
              const SizedBox(height: 4),
              TreazureDropdownField<String?>(
                key: Key('align_remap_account_${tx.id}'),
                label: '重选归属账户',
                hintText: '选择归属账户',
                sheetTitle: '为离线账单重选账户',
                value: accountMissing ? null : currentAccountId,
                options: [
                  for (final a in activeAccs)
                    TreazureDropdownOption<String?>(value: a.id, label: a.name),
                ],
                onChanged: (v) {
                  if (v != null) {
                    setState(() {
                      _remaps[tx.id] = (
                        accountId: v,
                        categoryId: currentCategoryId,
                      );
                    });
                  }
                },
              ),
            ],
          ],
          if (originalCategoryMissing) ...[
            const SizedBox(height: 8),
            Text(
              categoryMissing ? '原关联分类已不存在，请重选分类：' : '已重新指定归属分类：',
              style: t.bodySm.copyWith(
                color: categoryMissing ? t.coralInk : t.inkSoft,
              ),
            ),
            const SizedBox(height: 4),
            TreazureDropdownField<String?>(
              key: Key('align_remap_category_${tx.id}'),
              label: '重选归属分类',
              hintText: '选择归属分类',
              sheetTitle: '为离线账单重选分类',
              value: selectedCategoryValue,
              options: [
                const TreazureDropdownOption<String?>(
                  value: _kUncategorizedSentinel,
                  label: '未分类',
                ),
                for (final cat in matchingCats)
                  TreazureDropdownOption<String?>(
                    value: cat.id,
                    label: _categoryOptionLabel(cat, activeCatById),
                  ),
              ],
              onChanged: (v) {
                if (v == null) return;
                setState(() {
                  _remaps[tx.id] = (
                    accountId: currentAccountId,
                    categoryId: v == _kUncategorizedSentinel ? null : v,
                  );
                });
              },
            ),
          ],
        ],
      ),
    );
  }
}
