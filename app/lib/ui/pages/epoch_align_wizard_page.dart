/// 账本被恢复后的重连对齐向导（v1-17）。
///
/// 覆盖：
/// - 区分本机无未同步改动（一键同步最新账本）与有未同步改动（三选一）
/// - 分类统计：离线新建 / 修改旧账单 / 删除旧账单
/// - 三选一按安全度排序：
///   1) 推荐：导出并同步最新账本（零隐性丢账）
///   2) 仅带入离线新建（支持为关联账户已被删除的新建账单同屏重选新账户）
///   3) 放弃本机未同步修改并对齐（强二次确认）
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../data/local/app_database.dart';
import '../../data/sync/sync_outcome.dart';
import '../../domain/ledger/money.dart';
import '../../domain/sync/app_terminology.dart';
import '../../domain/sync/sync_api.dart';
import '../theme/treazure_theme.dart';
import '../widgets/money_widgets.dart';
import '../widgets/tactile_components.dart';
import '../widgets/treazure_plugins.dart';
import '../widgets/yaya_illustrations.dart';

class EpochAlignWizardPage extends StatefulWidget {
  const EpochAlignWizardPage({super.key, required this.controller});

  final TreazureController controller;

  @override
  State<EpochAlignWizardPage> createState() => _EpochAlignWizardPageState();
}

class _EpochAlignWizardPageState extends State<EpochAlignWizardPage> {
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
              '有 ${res.rejectedCarryOver.length} 笔离线新建账单原账户或分类已在新账本中不存在，已暂停带入；请在下方重选账户后再试。';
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
    } on Object catch (e) {
      if (mounted) setState(() => _error = e.toString());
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

    return Scaffold(
      appBar: AppBar(title: const Text('重新连接账本')),
      body: bd == null
          ? const TreazureLoadingView(message: '正在读取本机未上传明细…')
          : ListView(
              padding: const EdgeInsets.all(TreazureTheme.spaceMd),
              children: [
                TactileCard(
                  backgroundColor: t.butter,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const YayaGuardIllustration(
                        scene: YayaScene.epochAlign,
                        width: 90,
                        height: 60,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              headline,
                              style: t.headlineSm.copyWith(
                                color: t.onAccentInk,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '为了防止本机旧记录意外覆盖刚恢复好的账本，这本账已暂停自动同步；其余账本和本机未上传记录均完好保留。',
                              style: t.bodySm.copyWith(color: t.onAccentInk),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: TreazureTheme.spaceMd),
                if (_error != null)
                  StickyBanner(
                    title: _error!,
                    accentColor: t.coralSoft,
                    icon: Icons.error_outline,
                  ),

                if (!bd.hasChanges) ...[
                  TactileCard(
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
                  // 有本地未同步改动：分类展示 + 三选一
                  TactileCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('本机尚未上传的改动清单', style: t.headlineSm),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            StatusPill(
                              label: '离线新建 ${bd.offlineCreatedTxs.length} 笔',
                              accentColor: t.mint,
                            ),
                            StatusPill(
                              label: '修改旧账单 ${bd.modifiedSyncedTxs.length} 笔',
                              accentColor: t.butter,
                            ),
                            StatusPill(
                              label: '删除旧账单 ${bd.deletedSyncedTxs.length} 笔',
                              accentColor: t.coralSoft,
                            ),
                          ],
                        ),
                        if (bd.modifiedSyncedTxs.isNotEmpty ||
                            bd.deletedSyncedTxs.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            '提示：修改或删除旧账单跨越了备份节点，直接强并可能算错历史余额，因此只能导出留存、不允许跨备份重放。',
                            style: t.bodySm,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: TreazureTheme.spaceSm),

                  // 选项 1：推荐导出并同步
                  TactileCard(
                    borderColor: t.mintDeep,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            StatusPill(label: '推荐', accentColor: t.mint),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text('导出并同步最新账本', style: t.headlineSm),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '先将本机全部未上传账单与冲突记录导出留存，再同步云端最新账本，零隐性丢账风险。',
                          style: t.bodySm,
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: t.butter,
                            borderRadius: BorderRadius.circular(
                              TreazureTheme.radiusMd,
                            ),
                            border: Border.all(
                              color: t.ink,
                              width: TreazureTheme.strokeHairline,
                            ),
                          ),
                          child: Text(
                            '1. 导出未上传留底  ->  2. 拉取云端最新账本  ->  3. 恢复正常同步',
                            style: t.labelSm.copyWith(color: t.onAccentInk),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TactileButton(
                          key: const Key('align_export_and_sync_button'),
                          label: _running ? '处理中…' : '导出并同步最新账本',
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
                  const SizedBox(height: TreazureTheme.spaceSm),

                  // 选项 2：仅带入离线新建（支持缺失账户重选）
                  if (bd.offlineCreatedTxs.isNotEmpty) ...[
                    TactileCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('仅带入离线新建账单', style: t.headlineSm),
                          const SizedBox(height: 4),
                          Text(
                            '把离线新记的账单带入恢复后的账本；若原账户已被删除，请在此先重选账户。',
                            style: t.bodySm,
                          ),
                          const SizedBox(height: 10),
                          for (final tx in bd.offlineCreatedTxs)
                            _carryOverTile(context, tx, activeAccs),
                          const SizedBox(height: 10),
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
                    const SizedBox(height: TreazureTheme.spaceSm),
                  ],

                  // 选项 3：放弃本机未同步修改
                  TactileCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('放弃本机未同步修改并对齐', style: t.headlineSm),
                        const SizedBox(height: 4),
                        Text(
                          '直接丢弃本机未上传记录并以云端最新账本为准（执行前会再次确认）。',
                          style: t.bodySm,
                        ),
                        const SizedBox(height: 10),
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
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _carryOverTile(
    BuildContext context,
    LedgerTransaction tx,
    List<Account> activeAccs,
  ) {
    final t = TreazureTheme.of(context);
    final selected = _selectedNewIds.contains(tx.id);
    final remap = _remaps[tx.id];
    final currentAccountId = remap?.accountId ?? tx.accountId;
    final accountMissing = !activeAccs.any((a) => a.id == currentAccountId);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: t.surfaceSunken,
        borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
        border: Border.all(
          color: accountMissing ? t.coralInk : t.divider,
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
                currency: widget.controller.currentBook?.currency ?? 'CNY',
                size: MoneySize.sm,
              ),
            ],
          ),
          if (accountMissing && activeAccs.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '原关联账户已不存在，请重选账户：',
              style: t.bodySm.copyWith(color: t.coralInk),
            ),
            const SizedBox(height: 4),
            TreazureDropdownField<String?>(
              label: '重选归属账户',
              hintText: '选择归属账户',
              sheetTitle: '为离线账单重选账户',
              value: _remaps[tx.id]?.accountId,
              options: [
                for (final a in activeAccs)
                  TreazureDropdownOption<String?>(value: a.id, label: a.name),
              ],
              onChanged: (v) {
                if (v != null) {
                  setState(() {
                    _remaps[tx.id] = (
                      accountId: v,
                      categoryId: tx.categoryId,
                    );
                  });
                }
              },
            ),
          ],
        ],
      ),
    );
  }
}
