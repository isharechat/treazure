/// 14 空间同步页（对齐正式原型 390×869）：
/// 顶栏返回方钮 + 账本名白胶囊 + 浅绿同步状态 Hero 卡（云朵罗小黑+嘿咻、上次同步/最近备份、
/// 奶油黄三列指标条：待上传/待确认冲突/无法同步、全宽立即同步绿按钮）+
/// 云端快照卡（最新快照摘要 + 手动备份/还原预览）+ 待处理与核对卡 + 校准与重置本机同步卡。
///
/// 硬规则：
/// - 100% 保留零技术术语原则（仅「待上传 / 待确认冲突 / 无法同步」「校准与重置本机同步」）；
/// - 只读副本与游客模式严格隐藏「校准与重置」及云端快照操作入口；
/// - 仅账本所有者可执行手动备份，不做默认放行。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../domain/ledger/money.dart';
import '../../domain/sync/app_terminology.dart';
import '../../domain/sync/pause_reason.dart';
import '../../domain/sync/sync_api.dart';
import '../theme/treazure_theme.dart';
import '../widgets/luo_xiaohei_assets.dart';
import '../widgets/tactile_components.dart';
import '../widgets/treazure_plugins.dart';
import 'auth_page.dart';
import 'books_management_page.dart';
import 'conflicts_page.dart';
import 'epoch_align_wizard_page.dart';
import 'rejected_rows_page.dart';
import 'snapshots_page.dart';
import 'sync_reset_page.dart';

class SyncCenterPage extends StatefulWidget {
  const SyncCenterPage({super.key, required this.controller});

  final TreazureController controller;

  @override
  State<SyncCenterPage> createState() => _SyncCenterPageState();
}

class _SyncCenterPageState extends State<SyncCenterPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  bool _creatingBackup = false;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
      lowerBound: 0.96,
      upperBound: 1.04,
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  void _syncPulse(bool active) {
    if (active && !_pulseCtrl.isAnimating) {
      _pulseCtrl.repeat(reverse: true);
    } else if (!active && _pulseCtrl.isAnimating) {
      _pulseCtrl.stop();
      _pulseCtrl.value = 1.0;
    }
  }

  Future<void> _handleManualBackup(TreazureController c) async {
    final hasRole =
        (c.currentSyncState?.role ?? c.activeBookEntry?.role) != null;
    if (c.isGuest || c.isReadOnlyBook || !hasRole || !c.isOwner) {
      showTreazureToast(context, '只有账本所有者可以创建云端手动备份');
      return;
    }
    if (_creatingBackup) return;

    final t = TreazureTheme.of(context);
    final bookName =
        c.currentBook?.name ?? c.activeBookEntry?.displayName ?? '当前账本';
    final latestSnapshot = c.snapshots.isEmpty ? null : c.snapshots.first;
    final lastBackupText = latestSnapshot == null
        ? '尚未备份'
        : formatDateTimeShort(latestSnapshot.createdAtMs);

    final confirmed = await showCriticalConfirmDialog(
      context,
      title: '创建云端备份',
      confirmLabel: '立即备份',
      cancelLabel: '取消',
      dangerous: false,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: t.surfaceSunken,
              borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
              border: Border.all(
                color: t.divider,
                width: TreazureTheme.strokeHairline,
              ),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Text('账本', style: t.labelSm.copyWith(color: t.inkSoft)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        bookName,
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.labelMd,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Divider(height: 1, thickness: 1, color: t.divider),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text('最近备份', style: t.labelSm.copyWith(color: t.inkSoft)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        lastBackupText,
                        textAlign: TextAlign.right,
                        style: t.labelMd,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '这份备份会保留当前云端的账户、分类和流水，不包含本机尚未上传的修改。',
            style: t.bodySm,
          ),
        ],
      ),
    );
    if (!confirmed || !mounted) return;

    setState(() => _creatingBackup = true);
    try {
      await c.createManualSnapshot();
      if (mounted) showTreazureToast(context, '已创建云端快照备份');
    } on SyncApiException catch (e) {
      if (mounted) {
        await showTreazureErrorDialog(
          context,
          title: '暂时无法创建备份',
          message: humanizeApiError(e.code, e.message),
        );
      }
    } on Object catch (_) {
      if (mounted) {
        await showTreazureErrorDialog(
          context,
          title: '暂时无法创建备份',
          message: '创建云端备份失败，请稍后重试',
        );
      }
    } finally {
      if (mounted) setState(() => _creatingBackup = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;
    final canPop = Navigator.of(context).canPop();

    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final syncState = c.currentSyncState;
        final readOnly = c.isReadOnlyBook;
        final hasRole =
            (syncState?.role ?? c.activeBookEntry?.role) != null;
        final isOwner = !c.isGuest && !readOnly && hasRole && c.isOwner;
        final bookName =
            c.currentBook?.name ?? c.activeBookEntry?.displayName ?? '未选账本';
        final pendingCount = c.pendingTransactionCount;
        final conflictCount = c.openConflicts.length;
        final rejectedCount = c.totalRejectedCount;
        final pause = syncState?.pauseReason;
        final isEpochPaused = pause == PauseReason.epochMismatch;
        final isAuthRequired = !c.isGuest && c.authRequired;
        final isSyncingNow = !c.isGuest && !readOnly && c.isSyncingNow;
        final activeSyncResult = c.lastSyncResultForActiveBook;
        final hasSyncError =
            !c.isGuest &&
            !readOnly &&
            !isSyncingNow &&
            !isAuthRequired &&
            !isEpochPaused &&
            (activeSyncResult?.error != null ||
                c.backoffRemainingSeconds != null);
        final lastSyncText = syncState?.lastSyncAtMs == null
            ? '尚未同步'
            : formatDateTimeShort(syncState!.lastSyncAtMs!);
        final latestSnapshot = c.snapshots.isEmpty ? null : c.snapshots.first;
        final lastBackupText = latestSnapshot == null
            ? '尚未备份'
            : formatDateTimeShort(latestSnapshot.createdAtMs);
        _syncPulse(isSyncingNow);

        final statusInfo = _resolveSyncCenterStatus(
          readOnly: readOnly,
          isGuest: c.isGuest,
          isSyncingNow: isSyncingNow,
          isAuthRequired: isAuthRequired,
          isEpochPaused: isEpochPaused,
          hasSyncError: hasSyncError,
          conflictCount: conflictCount,
          rejectedCount: rejectedCount,
          pendingCount: pendingCount,
          t: t,
        );
        final statusHeadline = statusInfo.headline;

        return Scaffold(
          backgroundColor: t.canvas,
          body: SafeArea(
            child: TreazureRefreshBox(
              enabled: !readOnly && !c.isGuest && !isSyncingNow && !isAuthRequired,
              onRefresh: () async => c.syncNow(),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: ClampingScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: [
                  // 顶栏：返回方钮 + 空间同步 + 右侧当前账本名白胶囊
                  Row(
                    children: [
                      if (canPop) ...[
                        const TreazureBackButton(),
                        const SizedBox(width: 12),
                      ],
                      Expanded(child: Text('空间同步', style: t.headlineMd)),
                      InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                BooksManagementPage(controller: c),
                          ),
                        ),
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 132),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: t.surface,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: t.ink,
                              width: TreazureTheme.strokeHairline,
                            ),
                          ),
                          child: Text(
                            bookName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.labelMd,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // 1. 浅绿空间同步 Hero 卡（云朵罗小黑+嘿咻 + 奶油黄 3 列指标条 + 全宽立即同步）
                  TactileCard(
                    radius: 22,
                    backgroundColor: readOnly ? t.readOnlySurface : t.softMint,
                    readOnly: readOnly,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            RepaintBoundary(
                              child: ScaleTransition(
                                scale: _pulseCtrl,
                                child: const LuoIllustration(
                                  asset: LuoAsset.spatialSyncHero,
                                  width: 108,
                                  height: 84,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  AnimatedSwitcher(
                                    key: const Key('sync_center_status_headline'),
                                    duration: const Duration(milliseconds: 180),
                                    child: Text(
                                      statusHeadline,
                                      key: ValueKey(
                                        'sync_status_$statusHeadline',
                                      ),
                                      style: t.headlineSm.copyWith(
                                        color: statusInfo.headlineColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '上次同步  ·  $lastSyncText',
                                    style: t.bodySm,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '最近备份  ·  $lastBackupText',
                                    style: t.bodySm,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // 奶油黄 3 列指标条（严格零技术术语；冲突/无法同步可直达对应页面）
                        Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 6,
                            horizontal: 4,
                          ),
                          decoration: BoxDecoration(
                            color: readOnly ? t.surface : t.butter,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: readOnly ? t.readOnlyInk : t.ink,
                              width: TreazureTheme.strokeHairline,
                            ),
                          ),
                          child: IntrinsicHeight(
                            child: Row(
                              children: [
                                _MetricCell(
                                  key: const Key('sync_center_metric_pending'),
                                  label: '待上传',
                                  value: '$pendingCount',
                                  labelColor: readOnly
                                      ? t.readOnlyInk
                                      : t.onAccentInk.withValues(alpha: 0.78),
                                  valueColor: readOnly
                                      ? t.readOnlyInk
                                      : t.onAccentInk,
                                ),
                                VerticalDivider(
                                  width: 10,
                                  thickness: 1,
                                  color: readOnly
                                      ? t.divider
                                      : t.ink.withValues(alpha: 0.16),
                                ),
                                _MetricCell(
                                  key: const Key('sync_center_metric_conflicts'),
                                  label: '待确认冲突',
                                  value: '$conflictCount',
                                  labelColor: readOnly
                                      ? t.readOnlyInk
                                      : t.onAccentInk.withValues(alpha: 0.78),
                                  valueColor: readOnly
                                      ? t.readOnlyInk
                                      : (conflictCount > 0
                                            ? (t.isDark
                                                  ? t.progressOver
                                                  : t.coralInk)
                                            : t.onAccentInk),
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          ConflictsPage(controller: c),
                                    ),
                                  ),
                                ),
                                VerticalDivider(
                                  width: 10,
                                  thickness: 1,
                                  color: readOnly
                                      ? t.divider
                                      : t.ink.withValues(alpha: 0.16),
                                ),
                                _MetricCell(
                                  key: const Key('sync_center_metric_rejected'),
                                  label: '无法同步',
                                  value: '$rejectedCount',
                                  labelColor: readOnly
                                      ? t.readOnlyInk
                                      : t.onAccentInk.withValues(alpha: 0.78),
                                  valueColor: readOnly
                                      ? t.readOnlyInk
                                      : (rejectedCount > 0
                                            ? (t.isDark
                                                  ? t.progressOver
                                                  : t.coralInk)
                                            : t.onAccentInk),
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          RejectedRowsPage(controller: c),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (!readOnly && !c.isGuest) ...[
                          const SizedBox(height: 14),
                          TactileButton(
                            key: const Key('sync_center_sync_now_button'),
                            label: isSyncingNow
                                ? '上传中…'
                                : (isAuthRequired
                                      ? '重新登录'
                                      : (isEpochPaused
                                            ? '前往重新连接向导'
                                            : (hasSyncError
                                                  ? '重试同步'
                                                  : '立即同步'))),
                            icon: isAuthRequired
                                ? Icons.login_rounded
                                : Icons.sync_rounded,
                            expanded: true,
                            onPressed: isSyncingNow
                                ? null
                                : () {
                                    if (isAuthRequired) {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => AuthPage(
                                            controller: c,
                                            isReauth: true,
                                          ),
                                        ),
                                      );
                                    } else if (isEpochPaused) {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              EpochAlignWizardPage(
                                                controller: c,
                                              ),
                                        ),
                                      );
                                    } else {
                                      c.syncNow();
                                    }
                                  },
                          ),
                        ] else if (c.isGuest) ...[
                          const SizedBox(height: 14),
                          TactileButton(
                            label: '登录或注册云端账号',
                            icon: Icons.login_rounded,
                            variant: TactileButtonVariant.butter,
                            expanded: true,
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => AuthPage(controller: c),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // 2. 云端快照区块（非只读、已登录显示）
                  if (!readOnly && !c.isGuest) ...[
                    Row(
                      children: [
                        Text('云端快照', style: t.labelLg),
                        const Spacer(),
                        Text(
                          '仅所有者可备份',
                          style: t.labelSm.copyWith(color: t.inkSoft),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TactileCard(
                      radius: TreazureTheme.radiusXl,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: t.lavenderSoft,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: t.ink, width: 1.8),
                                ),
                                child: Icon(
                                  Icons.cloud_outlined,
                                  size: 20,
                                  color: t.isDark ? t.ink : t.onAccentInk,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      latestSnapshot != null
                                          ? '${formatDateTimeShort(latestSnapshot.createdAtMs)}  ·  ${snapshotTriggerLabel(latestSnapshot.triggerType)}'
                                          : '暂无云端快照',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: t.labelLg,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      latestSnapshot != null
                                          ? '${latestSnapshot.rowCounts['transactions'] ?? 0} 笔账单  ·  ${latestSnapshot.rowCounts['accounts'] ?? c.activeAccounts.length} 个账户'
                                          : '可随时创建云端快照或进入还原预览',
                                      style: t.bodySm,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: TactileButton(
                                  key: const Key(
                                    'sync_center_manual_backup_button',
                                  ),
                                  label: _creatingBackup ? '备份中…' : '手动备份',
                                  icon: Icons.cloud_upload_outlined,
                                  variant: TactileButtonVariant.secondary,
                                  compact: true,
                                  expanded: true,
                                  onPressed: (!isOwner || _creatingBackup)
                                      ? null
                                      : () => _handleManualBackup(c),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TactileButton(
                                  key: const Key('sync_center_snapshots_tile'),
                                  label: '还原预览',
                                  icon: Icons.history_rounded,
                                  variant: TactileButtonVariant.butter,
                                  compact: true,
                                  expanded: true,
                                  onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          SnapshotsPage(controller: c),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],

                  // 3. 待处理与核对
                  Text('待处理与核对', style: t.labelLg),
                  const SizedBox(height: 8),
                  TactileCard(
                    radius: TreazureTheme.radiusXl,
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        _SyncEntryRow(
                          key: const Key('sync_center_conflicts_tile'),
                          icon: Icons.compare_arrows_rounded,
                          iconBg: t.butter,
                          title: '待确认冲突与合并记录',
                          subtitle: conflictCount == 0
                              ? '当前无待合并冲突 · 合并记录保留 90 天'
                              : '$conflictCount 笔待确认 · 合并记录保留 90 天',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ConflictsPage(controller: c),
                            ),
                          ),
                        ),
                        Divider(height: 1, thickness: 1.2, color: t.divider),
                        _SyncEntryRow(
                          key: const Key('sync_center_rejected_tile'),
                          icon: Icons.error_outline_rounded,
                          iconBg: t.coralSoft,
                          iconColor: t.isDark ? t.ink : t.onAccentInk,
                          title: '无法同步的账单',
                          subtitle: rejectedCount == 0
                              ? '没有需要修正的记录'
                              : '$rejectedCount 笔需要重新选择账户或分类',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => RejectedRowsPage(controller: c),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 4. 校准与重置本机同步（只读副本与游客严格隐藏）
                  if (!readOnly && !c.isGuest) ...[
                    const SizedBox(height: 14),
                    TactileCard(
                      key: const Key('sync_center_reset_card'),
                      radius: TreazureTheme.radiusXl,
                      padding: EdgeInsets.zero,
                      child: _SyncEntryRow(
                        key: const Key('sync_center_reset_tile'),
                        icon: Icons.tune_rounded,
                        iconBg: t.sky.withValues(alpha: 0.45),
                        iconColor: t.isDark ? t.ink : t.onAccentInk,
                        title: '校准与重置本机同步',
                        subtitle: '先尝试校准，清空重拉前可导出备份',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => SyncResetPage(controller: c),
                          ),
                        ),
                      ),
                    ),
                  ],

                  if (readOnly) ...[
                    const SizedBox(height: 14),
                    TactileCard(
                      radius: TreazureTheme.radiusXl,
                      readOnly: true,
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              '只读副本已脱离同步，如需清理本地存储可在「多账本管理」中导出后删除副本。',
                            ),
                          ),
                          const SizedBox(width: 8),
                          const LuoIllustration(
                            asset: LuoAsset.luoXiaoheiSit,
                            width: 54,
                            height: 50,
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
      },
    );
  }
}

class _SyncCenterStatusInfo {
  const _SyncCenterStatusInfo({
    required this.headline,
    required this.headlineColor,
  });

  final String headline;
  final Color headlineColor;
}

_SyncCenterStatusInfo _resolveSyncCenterStatus({
  required bool readOnly,
  required bool isGuest,
  required bool isSyncingNow,
  required bool isAuthRequired,
  required bool isEpochPaused,
  required bool hasSyncError,
  required int conflictCount,
  required int rejectedCount,
  required int pendingCount,
  required TreazureTheme t,
}) {
  if (readOnly) {
    return _SyncCenterStatusInfo(
      headline: '只读副本 · 已停止同步',
      headlineColor: t.readOnlyInk,
    );
  }
  if (isGuest) {
    return _SyncCenterStatusInfo(
      headline: '本机离线模式',
      headlineColor: t.ink,
    );
  }
  if (isSyncingNow) {
    return _SyncCenterStatusInfo(
      headline: '正在与云端空间对齐…',
      headlineColor: t.isDark ? t.mint : t.mintInk,
    );
  }
  if (isAuthRequired) {
    return _SyncCenterStatusInfo(
      headline: '登录已过期，请重新登录',
      headlineColor: t.coralInk,
    );
  }
  if (isEpochPaused) {
    return _SyncCenterStatusInfo(
      headline: '账本已恢复，等待重新连接',
      headlineColor: t.coralInk,
    );
  }
  if (hasSyncError) {
    return _SyncCenterStatusInfo(
      headline: '同步未完成 · 网络或服务暂不可达',
      headlineColor: t.coralInk,
    );
  }
  if (conflictCount > 0) {
    return _SyncCenterStatusInfo(
      headline: '有 $conflictCount 笔待确认冲突',
      headlineColor: t.coralInk,
    );
  }
  if (rejectedCount > 0) {
    return _SyncCenterStatusInfo(
      headline: '有 $rejectedCount 条记录无法同步',
      headlineColor: t.coralInk,
    );
  }
  if (pendingCount > 0) {
    return _SyncCenterStatusInfo(
      headline: '$pendingCount 笔账单待上传',
      headlineColor: t.ink,
    );
  }
  return _SyncCenterStatusInfo(
    headline: '云端已同步',
    headlineColor: t.ink,
  );
}

class _SyncEntryRow extends StatelessWidget {
  const _SyncEntryRow({
    super.key,
    required this.icon,
    required this.iconBg,
    this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color? iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: t.ink, width: 1.8),
              ),
              child: Icon(icon, size: 20, color: iconColor ?? t.onAccentInk),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: t.labelLg),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodySm,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.chevron_right_rounded, size: 20, color: t.inkSoft),
          ],
        ),
      ),
    );
  }
}

class _MetricCell extends StatelessWidget {
  const _MetricCell({
    super.key,
    required this.label,
    required this.value,
    required this.labelColor,
    required this.valueColor,
    this.onTap,
  });

  final String label;
  final String value;
  final Color labelColor;
  final Color valueColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: t.labelSm.copyWith(color: labelColor),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: t.headlineMd.copyWith(
              color: valueColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
    return Expanded(
      child: onTap == null
          ? content
          : Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: onTap,
                child: content,
              ),
            ),
    );
  }
}
