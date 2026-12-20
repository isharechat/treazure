/// 15 云端快照与只读预览页（对齐正式原型 390×869，v1-14 / v1-18）。
///
/// 覆盖：
/// - 展示全部备份（含「还原前自动备份」对所有成员可见）
/// - 手动创建 / 上传备份仅所有者可用
/// - 独立只读预览页：奶油黄异形头图（罗小黑+嘿咻）+ 本机与快照对比表 + 还原影响三列卡 +
///   红色安全提醒条 + 底部「取消预览 / 继续还原」双按钮（还原前强二次确认，不默认执行）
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
  bool _creating = false;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    widget.controller.loadSnapshots();
  }

  Future<void> _createSnapshot() async {
    if (_creating) return;
    setState(() => _creating = true);
    try {
      await widget.controller.createManualSnapshot();
      if (mounted) showTreazureToast(context, '已创建云端备份');
    } on SyncApiException catch (e) {
      if (mounted) {
        setState(() => _error = humanizeApiError(e.code, e.message));
      }
    } on Object {
      if (mounted) {
        setState(() => _error = '创建云端备份失败，请稍后重试');
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _refreshSnapshots() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      await widget.controller.loadSnapshots();
    } on SyncApiException catch (e) {
      if (mounted) {
        setState(() => _error = humanizeApiError(e.code, e.message));
      }
    } on Object {
      if (mounted) {
        setState(() => _error = '刷新备份列表失败，请稍后重试');
      }
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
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
    } on Object {
      if (mounted) {
        setState(() => _error = '打开预览失败，请稍后重试');
      }
    }
  }

  Future<void> _uploadJsonDialog() async {
    final jsonCtrl = TextEditingController();
    String? err;
    var uploading = false;
    await showTreazureDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final t = TreazureTheme.of(ctx);
          return AlertDialog(
            backgroundColor: t.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(TreazureTheme.radiusXl),
              side: BorderSide(
                color: t.ink,
                width: TreazureTheme.strokeRegular,
              ),
            ),
            title: Text('上传本地快照 JSON', style: t.headlineMd),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '粘贴之前从云端导出的备份 JSON 内容，校验通过后即可加入云端备份列表。',
                  style: t.bodySm,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: jsonCtrl,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    hintText: '{ "book_id": ... }',
                  ),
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
                label: uploading ? '上传中…' : '上传备份',
                compact: true,
                onPressed: uploading
                    ? null
                    : () async {
                        final raw = jsonCtrl.text.trim();
                        if (raw.isEmpty) {
                          setState(() => err = '请先粘贴快照 JSON');
                          return;
                        }
                        setState(() {
                          uploading = true;
                          err = null;
                        });
                        try {
                          await widget.controller.uploadSnapshotJson(raw);
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        } on SyncApiException catch (e) {
                          if (ctx.mounted) {
                            setState(
                              () => err = humanizeApiError(e.code, e.message),
                            );
                          }
                        } on Object {
                          if (ctx.mounted) {
                            setState(
                              () => err = '上传失败，请检查快照 JSON 后重试',
                            );
                          }
                        } finally {
                          if (ctx.mounted) {
                            setState(() => uploading = false);
                          }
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
          backgroundColor: t.canvas,
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                // 顶栏：返回方钮 + 云端快照 + 刷新方钮
                Row(
                  children: [
                    _SquareHeaderButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: '返回',
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text('云端快照', style: t.headlineMd)),
                    _SquareHeaderButton(
                      icon: Icons.refresh_rounded,
                      tooltip: '刷新备份列表',
                      onTap: _refreshSnapshots,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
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
                          label: _creating ? '备份创建中…' : '立即创建云端备份',
                          icon: Icons.backup_outlined,
                          expanded: true,
                          onPressed:
                              (isOwner && !_creating) ? _createSnapshot : null,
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
                const SizedBox(height: 16),

                if (list.isEmpty)
                  TactileCard(
                    radius: TreazureTheme.radiusXl,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '云端暂无备份记录，每天有新记账时会自动生成一份备份',
                            style: t.bodyMd,
                          ),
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
                        radius: TreazureTheme.radiusXl,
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
          ),
        );
      },
    );
  }
}

/// 快照只读预览页（对齐 15-figma.png，v1-18）。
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
  RestoreImpact? _impact;
  bool _loadingImpact = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _prefetchImpact();
  }

  Future<void> _prefetchImpact() async {
    final c = widget.controller;
    if (!c.isOwner || c.isReadOnlyBook || c.isGuest) return;
    try {
      final impact = await c.fetchRestoreImpact(widget.snapshot.id);
      if (mounted) setState(() => _impact = impact);
    } on Object {
      // 离线或无权限时不阻塞只读预览。
    }
  }

  Future<void> _confirmRestoreFlow() async {
    setState(() {
      _loadingImpact = true;
      _error = null;
    });
    RestoreImpact? impact = _impact;
    try {
      impact = await widget.controller.fetchRestoreImpact(widget.snapshot.id);
      if (mounted) setState(() => _impact = impact);
    } on SyncApiException catch (e) {
      if (mounted) {
        setState(() {
          _loadingImpact = false;
          _error = humanizeApiError(e.code, e.message);
        });
      }
      return;
    } on Object {
      if (mounted) {
        setState(() {
          _loadingImpact = false;
          _error = '计算还原影响失败，请稍后重试';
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
          Text(
            '• 将丢弃 ${impact.willDisappearCount} 笔新增记录、回退 ${impact.willRevertCount} 笔修改、恢复 ${impact.willResurrectCount} 笔已删记录；',
          ),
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
        Navigator.of(context).maybePop();
      }
    } on SyncApiException catch (e) {
      if (mounted) {
        setState(() => _error = humanizeApiError(e.code, e.message));
      }
    }
  }

  Future<void> _cancelPreview() async {
    await widget.controller.cancelRestorePreview();
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final heroButterBg = t.isDark ? t.surface : const Color(0xFFFBF0B2);

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        final preview = c.previewData;
        final masked = c.privacyMasked;
        final isOwner = c.isOwner && !c.isReadOnlyBook;
        final snapAccountCurrency = preview == null
            ? const <String, String>{}
            : {
                for (final a in preview.accounts) a.id: a.currency,
              };
        final bookName = c.currentBook?.name ?? '当前账本';
        final memberCount = c.activeBookEntry?.memberCount ?? 1;
        final snapTime = formatDateTimeShort(widget.snapshot.createdAtMs);
        final snapMonthTime = formatMonthDayTime(widget.snapshot.createdAtMs);
        final activeSnapAccounts = preview == null
            ? const []
            : preview.accounts
                  .where((a) => !a.isDeleted)
                  .toList(growable: false);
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
            backgroundColor: t.canvas,
            body: SafeArea(
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 顶栏：返回方钮 + 云端快照 + 备份列表白胶囊
                          Row(
                            children: [
                              _SquareHeaderButton(
                                icon: Icons.arrow_back_rounded,
                                tooltip: '返回',
                                onTap: () => Navigator.of(context).maybePop(),
                              ),
                              const SizedBox(width: 12),
                              Expanded(child: Text('云端快照', style: t.headlineMd)),
                              InkWell(
                                borderRadius: BorderRadius.circular(999),
                                onTap: () => Navigator.of(context).maybePop(),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: t.surface,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: t.ink,
                                      width: TreazureTheme.strokeRegular,
                                    ),
                                    boxShadow: t.hardSm,
                                  ),
                                  child: Text('备份列表', style: t.labelMd),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          // 奶油黄异形只读预览头图（含罗小黑+嘿咻，保留既有测试键与语义）
                          NotchedMascotHeroCard(
                            key: const Key('preview_readonly_banner'),
                            backgroundColor: heroButterBg,
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: t.surface,
                                        borderRadius: BorderRadius.circular(999),
                                        border: Border.all(
                                          color: t.ink,
                                          width: TreazureTheme.strokeHairline,
                                        ),
                                      ),
                                      child: Text('只读预览', style: t.labelSm),
                                    ),
                                    const SizedBox(width: 8),
                                    InkWell(
                                      borderRadius: BorderRadius.circular(999),
                                      onTap: _cancelPreview,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: t.surface.withValues(
                                            alpha: 0.85,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                          border: Border.all(
                                            color: t.ink,
                                            width: TreazureTheme.strokeHairline,
                                          ),
                                        ),
                                        child: Text('取消还原', style: t.labelSm),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Padding(
                                  padding: const EdgeInsets.only(right: 92),
                                  child: Text(
                                    snapMonthTime,
                                    style: t.headlineLg.copyWith(
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '$bookName  ·  ${snapshotTriggerLabel(widget.snapshot.triggerType)}',
                                  style: t.bodySm.copyWith(color: t.inkSoft),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '正在预览 $snapTime 快照（只读）· 不改动本机账本',
                                  style: t.bodySm.copyWith(color: t.inkSoft),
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

                          if (preview == null)
                            const Padding(
                              padding: EdgeInsets.all(24),
                              child: TreazureLoadingView(message: '正在读取历史快照…'),
                            )
                          else ...[
                            Text('本机与快照对比', style: t.labelLg),
                            const SizedBox(height: 8),
                            _SnapshotCompareTable(
                              currentAccounts: c.activeAccounts.length,
                              snapshotAccounts: activeSnapAccounts.length,
                              currentCategories: c.activeCategories.length,
                              snapshotCategories: activeSnapCategoriesCount,
                              currentTransactions: c.activeTransactions.length,
                              snapshotTransactions: activeSnapTxs.length,
                            ),
                            const SizedBox(height: 18),

                            // 还原影响卡片
                            Row(
                              children: [
                                Text('还原影响', style: t.labelLg),
                                const Spacer(),
                                Text(
                                  '$bookName  ·  $memberCount 位成员',
                                  style: t.bodySm,
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            _RestoreImpactCard(impact: _impact),
                            const SizedBox(height: 14),

                            // 淡红安全提醒条
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: t.coralSoft,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: t.coralInk.withValues(alpha: 0.25),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.shield_outlined,
                                    size: 18,
                                    color: t.coralInk,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '还原会覆盖云端账本，未上传的本机记录会保留。',
                                      style: t.labelSm.copyWith(
                                        color: t.coralInk,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),

                            // 底部双按钮：取消预览 / 继续还原
                            Row(
                              children: [
                                Expanded(
                                  child: TactileButton(
                                    key: const Key('preview_cancel_button'),
                                    label: '取消预览',
                                    variant: TactileButtonVariant.secondary,
                                    expanded: true,
                                    onPressed: _cancelPreview,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TactileButton(
                                    key: const Key(
                                      'preview_continue_restore_button',
                                    ),
                                    label: _loadingImpact ? '计算中…' : '继续还原',
                                    icon: Icons.history_rounded,
                                    variant: TactileButtonVariant.butter,
                                    expanded: true,
                                    onPressed: (isOwner && !_loadingImpact)
                                        ? _confirmRestoreFlow
                                        : null,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              isOwner
                                  ? '仅账本所有者可还原，下一步需要再次确认。'
                                  : '可编辑成员仅可只读浏览备份内容；只有账本所有者可以确认还原覆盖云端。',
                              style: t.labelSm.copyWith(color: t.inkSoft),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 18),

                            Text('备份中的账户余额', style: t.labelLg),
                            const SizedBox(height: 8),
                            for (final acc in activeSnapAccounts)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: TactileCard(
                                  radius: TreazureTheme.radiusXl,
                                  readOnly: true,
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(acc.name, style: t.labelLg),
                                      ),
                                      masked
                                          ? Text(
                                              '****',
                                              key: Key(
                                                'preview_balance_masked_${acc.id}',
                                              ),
                                              style: t.amountMd,
                                            )
                                          : MoneyText(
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
                              style: t.labelLg,
                            ),
                            const SizedBox(height: 8),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (preview != null)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                      sliver: SliverList.builder(
                        itemCount: activeSnapTxs.length > 50
                            ? 51
                            : activeSnapTxs.length,
                        itemBuilder: (context, index) {
                          if (index >= 50) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                key: const Key(
                                  'snapshot_preview_truncation_hint',
                                ),
                                '仅预览前 50 笔，共 ${activeSnapTxs.length} 笔',
                                style: t.labelSm.copyWith(color: t.inkSoft),
                                textAlign: TextAlign.center,
                              ),
                            );
                          }
                          final tx = activeSnapTxs[index];
                          return RepaintBoundary(
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: TactileCard(
                                radius: TreazureTheme.radiusXl,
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
                                            formatDateTimeShort(
                                              tx.occurredAtMs,
                                            ),
                                            style: t.bodySm,
                                          ),
                                        ],
                                      ),
                                    ),
                                    masked
                                        ? Text(
                                            '****',
                                            key: Key(
                                              'preview_tx_masked_${tx.id}',
                                            ),
                                            style: t.amountMd,
                                          )
                                        : MoneyText(
                                            minorUnits:
                                                tx.txType == TxType.expense
                                                ? -tx.amount
                                                : tx.amount,
                                            currency:
                                                snapAccountCurrency[
                                                  tx.accountId
                                                ] ??
                                                preview.book?.currency ??
                                                'CNY',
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
          ),
        );
      },
    );
  }
}

class _RestoreImpactCard extends StatelessWidget {
  const _RestoreImpactCard({required this.impact});

  final RestoreImpact? impact;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final disappear = impact == null ? '--' : '${impact!.willDisappearCount} 笔';
    final revert = impact == null ? '--' : '${impact!.willRevertCount} 笔';
    final resurrect = impact == null ? '--' : '${impact!.willResurrectCount} 笔';
    final members = impact?.willDisappearByMember ?? const [];

    return TactileCard(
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
                  _metricCol(t, '移除新增', disappear, t.coralInk),
                  VerticalDivider(width: 1, thickness: 1, color: t.divider),
                  _metricCol(t, '回退修改', revert, t.ink),
                  VerticalDivider(width: 1, thickness: 1, color: t.divider),
                  _metricCol(t, '恢复已删', resurrect, t.mintInk),
                ],
              ),
            ),
          ),
          if (members.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              members.map((m) => '${m.displayName} ${m.count} 笔').join('  ·  '),
              style: t.labelLg,
            ),
          ],
          const SizedBox(height: 6),
          Text('还原前会自动备份，成员权限不变。', style: t.bodySm),
        ],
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
      radius: TreazureTheme.radiusXl,
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          _compareRow(t, '项目', '当前本机', '历史快照', isHeader: true),
          Divider(height: 1, color: t.divider),
          _compareRow(
            t,
            '有效账户',
            '$currentAccounts 个',
            '$snapshotAccounts 个',
            highlightRight: currentAccounts != snapshotAccounts,
          ),
          Divider(height: 1, color: t.divider),
          _compareRow(
            t,
            '收支分类',
            '$currentCategories 个',
            '$snapshotCategories 个',
            highlightRight: currentCategories != snapshotCategories,
          ),
          Divider(height: 1, color: t.divider),
          _compareRow(
            t,
            '账单流水',
            '$currentTransactions 笔',
            '$snapshotTransactions 笔',
            highlightRight: currentTransactions != snapshotTransactions,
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
    bool highlightRight = false,
  }) {
    final baseStyle = isHeader
        ? t.labelSm.copyWith(color: t.inkSoft)
        : t.labelLg.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(child: Text(label, style: baseStyle)),
          Expanded(
            child: Text(left, textAlign: TextAlign.center, style: baseStyle),
          ),
          Expanded(
            child: Text(
              right,
              textAlign: TextAlign.right,
              style: highlightRight
                  ? baseStyle.copyWith(color: t.coralInk)
                  : baseStyle,
            ),
          ),
        ],
      ),
    );
  }
}

class _SquareHeaderButton extends StatelessWidget {
  const _SquareHeaderButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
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
          child: Icon(icon, size: 20, color: t.ink),
        ),
      ),
    );
  }
}
