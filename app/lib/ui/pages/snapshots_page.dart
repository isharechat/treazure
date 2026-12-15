/// 云端备份列表、只读预览横幅与还原强确认（v1-14 / v1-18）。
///
/// 覆盖：
/// - 展示全部备份（含「还原前自动备份」对所有成员可见）
/// - 手动创建 / 上传备份仅所有者可用
/// - 进入独立只读预览库并展示顶部常驻奶油黄横幅（取消即无损删除预览库解除锁定）
/// - 还原确认前调用 `restore/impact` 展示按成员分组丢弃影响 + 持久化 `restoreRequestId`
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/money.dart';
import '../../domain/sync/app_terminology.dart';
import '../../domain/sync/sync_api.dart';
import '../../domain/sync/sync_models.dart';
import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';
import '../widgets/luo_xiaohei_assets.dart';
import '../widgets/money_widgets.dart';
import '../widgets/tactile_components.dart';
import '../widgets/treazure_plugins.dart';
import '../widgets/yaya_illustrations.dart';

class SnapshotsPage extends StatefulWidget {
  const SnapshotsPage({super.key, required this.controller});

  final TreazureController controller;

  @override
  State<SnapshotsPage> createState() => _SnapshotsPageState();
}

class _SnapshotsPageState extends State<SnapshotsPage> {
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.controller.loadSnapshots();
  }

  Future<void> _enterPreview(RemoteSnapshot snap) async {
    try {
      await widget.controller.startRestorePreview(snap.id);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SnapshotPreviewPage(
            controller: widget.controller,
            snapshot: snap,
          ),
        ),
      );
    } on SyncApiException catch (e) {
      if (mounted) {
        setState(() => _error = humanizeApiError(e.code, e.message));
      }
    } on Object catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _uploadJsonDialog() async {
    final jsonCtrl = TextEditingController();
    String? err;
    await showTreazureDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final t = TreazureTheme.of(ctx);
          return AlertDialog(
            title: const Text('上传本地快照 JSON'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('粘贴之前从云端导出的备份 JSON 内容，校验通过后即可加入云端备份列表。'),
                const SizedBox(height: 10),
                TextField(
                  controller: jsonCtrl,
                  maxLines: 6,
                  decoration: const InputDecoration(hintText: '{ "book_id": ... }'),
                ),
                if (err != null) ...[
                  const SizedBox(height: 8),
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
                label: '上传备份',
                compact: true,
                onPressed: () async {
                  final raw = jsonCtrl.text.trim();
                  if (raw.isEmpty) {
                    setState(() => err = '请先粘贴快照 JSON');
                    return;
                  }
                  try {
                    await widget.controller.uploadSnapshotJson(raw);
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  } on SyncApiException catch (e) {
                    setState(() => err = humanizeApiError(e.code, e.message));
                  } on Object catch (e) {
                    setState(() => err = e.toString());
                  }
                },
              ),
            ],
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
        final isOwner = c.isOwner && !c.isReadOnlyBook;
        final list = c.snapshots;

        return Scaffold(
          appBar: AppBar(
            title: const Text('云端备份与恢复'),
            actions: [
              IconButton(
                tooltip: '刷新备份列表',
                onPressed: c.loadSnapshots,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(TreazureTheme.spaceMd),
            children: [
              if (_error != null)
                StickyBanner(
                  title: _error!,
                  accentColor: t.coralSoft,
                  icon: Icons.error_outline,
                  actionLabel: '知道了',
                  onAction: () => setState(() => _error = null),
                ),
              if (c.isPreviewing)
                StickyBanner(
                  key: const Key('snapshots_active_preview_banner'),
                  title: '你正在只读预览备份中',
                  subtitle: '本机未上传账单均安全保留，可返回预览页或取消恢复。',
                  accentColor: t.butter,
                  leadingIllustration: const YayaGuardIllustration(
                    scene: YayaScene.restoreBanner,
                    width: 64,
                    height: 48,
                  ),
                  actionLabel: '继续查看预览',
                  onAction: () {
                    final previewId = c.previewData?.snapshotId;
                    RemoteSnapshot? target;
                    if (previewId != null) {
                      for (final snap in list) {
                        if (snap.id == previewId) {
                          target = snap;
                          break;
                        }
                      }
                    }
                    target ??= list.isNotEmpty ? list.first : null;
                    if (target != null) {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => SnapshotPreviewPage(
                            controller: c,
                            snapshot: target!,
                          ),
                        ),
                      );
                    }
                  },
                  secondaryLabel: '取消还原',
                  onSecondary: c.cancelRestorePreview,
                ),

              OwnerOnlyGate(
                isOwner: isOwner,
                reason: '只有账本所有者可以手动创建或上传备份',
                child: Row(
                  children: [
                    Expanded(
                      child: TactileButton(
                        key: const Key('snapshots_create_button'),
                        label: '立即创建云端备份',
                        icon: Icons.backup_outlined,
                        expanded: true,
                        onPressed: isOwner ? c.createManualSnapshot : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TactileButton(
                        label: '上传备份文件',
                        icon: Icons.upload_file_outlined,
                        variant: TactileButtonVariant.secondary,
                        expanded: true,
                        onPressed: isOwner ? _uploadJsonDialog : null,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: TreazureTheme.spaceMd),

              if (list.isEmpty)
                TactileCard(
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text('云端暂无备份记录，每天有新记账时会自动生成一份备份'),
                      ),
                      const YayaGuardIllustration(
                        scene: YayaScene.restoreBanner,
                        width: 68,
                        height: 52,
                      ),
                    ],
                  ),
                )
              else
                for (final snap in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TactileCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              StatusPill(
                                label: snapshotTriggerLabel(snap.triggerType),
                                accentColor:
                                    snap.triggerType == 'PRE_RESTORE_GUARD'
                                    ? t.butter
                                    : t.lavenderSoft,
                              ),
                              const Spacer(),
                              Text(
                                formatDateTimeShort(snap.createdAtMs),
                                style: t.bodySm,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '含账户 ${snap.rowCounts['accounts'] ?? 0} 个 · 账单 ${snap.rowCounts['transactions'] ?? 0} 笔',
                            style: t.bodyMd,
                          ),
                          const SizedBox(height: 10),
                          TactileButton(
                            key: Key('snapshot_preview_btn_${snap.id}'),
                            label: '只读预览这份备份',
                            compact: true,
                            variant: TactileButtonVariant.secondary,
                            onPressed: () => _enterPreview(snap),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }
}

/// 快照只读预览页（v1-18）。
class SnapshotPreviewPage extends StatefulWidget {
  const SnapshotPreviewPage({
    super.key,
    required this.controller,
    required this.snapshot,
  });

  final TreazureController controller;
  final RemoteSnapshot snapshot;

  @override
  State<SnapshotPreviewPage> createState() => _SnapshotPreviewPageState();
}

class _SnapshotPreviewPageState extends State<SnapshotPreviewPage> {
  bool _loadingImpact = false;
  String? _error;

  Future<void> _confirmRestoreFlow() async {
    setState(() {
      _loadingImpact = true;
      _error = null;
    });
    RestoreImpact? impact;
    try {
      impact = await widget.controller.fetchRestoreImpact(widget.snapshot.id);
    } on SyncApiException catch (e) {
      if (mounted) {
        setState(() {
          _loadingImpact = false;
          _error = humanizeApiError(e.code, e.message);
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() => _loadingImpact = false);

    final confirmed = await showCriticalConfirmDialog(
      context,
      title: '确认还原并覆盖云端账本？',
      confirmLabel: '我已了解，确认还原并覆盖云端',
      cancelLabel: '返回继续只读预览',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '还原到 ${formatDateTimeShort(widget.snapshot.createdAtMs)} 的备份后：',
          ),
          const SizedBox(height: 8),
          Text('• 将丢弃 ${impact.willDisappearCount} 笔新增记录、回退 ${impact.willRevertCount} 笔修改、恢复 ${impact.willResurrectCount} 笔已删记录；'),
          if (impact.willDisappearByMember.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: TreazureTheme.of(context).coralSoft,
                borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
                border: Border.all(
                  color: TreazureTheme.of(context).coralInk,
                  width: TreazureTheme.strokeHairline,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const LuoIllustration(
                        asset: LuoAsset.syncShieldBadge,
                        width: 22,
                        height: 22,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '受影响的成员记录：',
                        style: TreazureTheme.of(context).labelMd.copyWith(
                          color: TreazureTheme.of(context).coralInk,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  for (final m in impact.willDisappearByMember)
                    Text(
                      '  - ${m.displayName}：${m.count} 笔',
                      style: TreazureTheme.of(context).bodySm.copyWith(
                        color: TreazureTheme.of(context).coralInk,
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          const Text('• 还原前系统会自动保存一份「还原前自动备份」，他人离线未上传的新账单不会丢失。'),
          const SizedBox(height: 10),
          TactileButton(
            label: '先导出本机未上传备份',
            compact: true,
            variant: TactileButtonVariant.secondary,
            onPressed: () async {
              final json = await widget.controller.exportRescueJson();
              if (mounted) {
                await showExportPreviewSheet(
                  context,
                  title: '本机未上传记录备份',
                  subtitle: '还原前先复制留底',
                  content: json,
                );
              }
            },
          ),
        ],
      ),
    );
    if (!confirmed) return;

    try {
      await widget.controller.confirmRestore(widget.snapshot.id);
      if (mounted) {
        Navigator.of(context).pop();
      }
    } on SyncApiException catch (e) {
      if (mounted) {
        setState(() => _error = humanizeApiError(e.code, e.message));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        final preview = c.previewData;
        final isOwner = c.isOwner && !c.isReadOnlyBook;
        final snapTime = formatDateTimeShort(widget.snapshot.createdAtMs);
        final activeSnapAccounts = preview == null
            ? const []
            : preview.accounts.where((a) => !a.isDeleted).toList(growable: false);
        final activeSnapCategoriesCount = preview == null
            ? 0
            : preview.categories.where((cat) => !cat.isDeleted).length;
        final activeSnapTxs = preview == null
            ? const []
            : preview.transactions
                  .where((x) => !x.isDeleted)
                  .toList(growable: false);

        return PopScope(
          canPop: true,
          child: Scaffold(
            appBar: AppBar(title: const Text('备份只读预览')),
            body: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    TreazureTheme.spaceMd,
                    TreazureTheme.spaceMd,
                    TreazureTheme.spaceMd,
                    0,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        StickyBanner(
                          key: const Key('preview_readonly_banner'),
                          title: '正在预览 $snapTime 快照（只读）· 不改动本机账本',
                          subtitle: '预览期间本机未上传账单完好保留，取消即无损返回。',
                          accentColor: t.butter,
                          leadingIllustration: const YayaGuardIllustration(
                            scene: YayaScene.restoreBanner,
                            width: 68,
                            height: 52,
                          ),
                          actionLabel: '取消还原',
                          onAction: () async {
                            await c.cancelRestorePreview();
                            if (context.mounted) Navigator.of(context).pop();
                          },
                          secondaryLabel: isOwner
                              ? (_loadingImpact ? '计算影响中…' : '确认还原并覆盖云端')
                              : null,
                          onSecondary: (isOwner && !_loadingImpact)
                              ? _confirmRestoreFlow
                              : null,
                        ),
                        if (_error != null)
                          StickyBanner(
                            title: _error!,
                            accentColor: t.coralSoft,
                            icon: Icons.error_outline,
                          ),
                        if (!isOwner)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              '可编辑成员仅可只读浏览备份内容；只有账本所有者可以确认还原覆盖云端。',
                              style: t.bodySm.copyWith(color: t.readOnlyInk),
                            ),
                          ),
                        if (preview == null)
                          const Padding(
                            padding: EdgeInsets.all(24),
                            child: TreazureLoadingView(message: '正在读取历史快照…'),
                          )
                        else ...[
                          _SnapshotCompareTable(
                            currentAccounts: c.activeAccounts.length,
                            snapshotAccounts: activeSnapAccounts.length,
                            currentCategories: c.activeCategories.length,
                            snapshotCategories: activeSnapCategoriesCount,
                            currentTransactions: c.activeTransactions.length,
                            snapshotTransactions: activeSnapTxs.length,
                          ),
                          const SizedBox(height: TreazureTheme.spaceMd),
                          Text('备份中的账户余额', style: t.headlineSm),
                          const SizedBox(height: 8),
                          for (final acc in activeSnapAccounts)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: TactileCard(
                                readOnly: true,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(acc.name, style: t.labelLg),
                                    ),
                                    MoneyText(
                                      minorUnits:
                                          preview.balances[acc.id] ??
                                          acc.initialBalance,
                                      currency: acc.currency,
                                      size: MoneySize.md,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          const SizedBox(height: 12),
                          Text(
                            '备份中的流水（共 ${activeSnapTxs.length} 笔）',
                            style: t.headlineSm,
                          ),
                          const SizedBox(height: 8),
                        ],
                      ],
                    ),
                  ),
                ),
                if (preview != null)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      TreazureTheme.spaceMd,
                      0,
                      TreazureTheme.spaceMd,
                      TreazureTheme.spaceMd,
                    ),
                    sliver: SliverList.builder(
                      itemCount: activeSnapTxs.length > 50
                          ? 50
                          : activeSnapTxs.length,
                      itemBuilder: (context, index) {
                        final tx = activeSnapTxs[index];
                        return RepaintBoundary(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: TactileCard(
                              readOnly: true,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          tx.note?.isNotEmpty == true
                                              ? tx.note!
                                              : txTypeLabel(tx.txType),
                                          style: t.labelMd,
                                        ),
                                        Text(
                                          formatDateTimeShort(tx.occurredAtMs),
                                          style: t.bodySm,
                                        ),
                                      ],
                                    ),
                                  ),
                                  MoneyText(
                                    minorUnits: tx.txType == TxType.expense
                                        ? -tx.amount
                                        : tx.amount,
                                    currency: preview.book?.currency ?? 'CNY',
                                    size: MoneySize.md,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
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

class _SnapshotCompareTable extends StatelessWidget {
  const _SnapshotCompareTable({
    required this.currentAccounts,
    required this.snapshotAccounts,
    required this.currentCategories,
    required this.snapshotCategories,
    required this.currentTransactions,
    required this.snapshotTransactions,
  });

  final int currentAccounts;
  final int snapshotAccounts;
  final int currentCategories;
  final int snapshotCategories;
  final int currentTransactions;
  final int snapshotTransactions;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return TactileCard(
      padding: const EdgeInsets.all(TreazureTheme.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const LuoIllustration(
                asset: LuoAsset.heixiuMiniBadge,
                width: 24,
                height: 20,
              ),
              const SizedBox(width: 6),
              Text('本机与备份数据对比', style: t.headlineSm),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: t.surfaceSunken,
              borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
              border: Border.all(
                color: t.ink,
                width: TreazureTheme.strokeHairline,
              ),
            ),
            child: Column(
              children: [
                _compareRow(
                  t,
                  '项目',
                  '当前本机',
                  '历史备份',
                  isHeader: true,
                ),
                Divider(height: 1, color: t.divider),
                _compareRow(t, '有效账户', '$currentAccounts 个', '$snapshotAccounts 个'),
                Divider(height: 1, color: t.divider),
                _compareRow(
                  t,
                  '收支分类',
                  '$currentCategories 个',
                  '$snapshotCategories 个',
                ),
                Divider(height: 1, color: t.divider),
                _compareRow(
                  t,
                  '账单流水',
                  '$currentTransactions 笔',
                  '$snapshotTransactions 笔',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _compareRow(
    TreazureTheme t,
    String label,
    String left,
    String right, {
    bool isHeader = false,
  }) {
    final style = isHeader
        ? t.labelSm.copyWith(color: t.inkSoft)
        : t.labelMd.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Expanded(
            child: Text(left, textAlign: TextAlign.center, style: style),
          ),
          Expanded(
            child: Text(right, textAlign: TextAlign.right, style: style),
          ),
        ],
      ),
    );
  }
}
