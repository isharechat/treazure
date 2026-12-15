/// 核心-5 空间同步与云端快照页（v1-06 / v1-13 / v1-15 / v1-21）。
///
/// 硬规则：
/// - 100% 保留零技术术语原则：指标条仅显示「待上传 / 待确认冲突 / 无法同步」，
///   重置入口文案仅使用「校准与重置本机同步」（严禁出现 Epoch / Soft/Hard Reset 等内部术语）；
/// - 只读副本与游客模式严格隐藏「校准与重置」及云端快照操作入口；
/// - 列表底部预留 112px 内边距以避让悬浮胶囊底栏。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../domain/ledger/money.dart';
import '../../domain/sync/app_terminology.dart';
import '../../domain/sync/pause_reason.dart';
import '../../domain/sync/sync_models.dart';
import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';
import '../widgets/luo_xiaohei_assets.dart';
import '../widgets/tactile_components.dart';
import '../widgets/treazure_plugins.dart';
import 'auth_page.dart';
import 'book_members_page.dart';
import 'books_management_page.dart';
import 'categories_page.dart';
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

  Color _triggerPillColor(TreazureTheme t, String triggerType) {
    switch (triggerType) {
      case 'AUTO_DAILY':
        return t.mint;
      case 'MANUAL':
        return t.butterDeep;
      case 'PRE_RESTORE_GUARD':
        return t.lavenderSoft;
      default:
        return t.butter;
    }
  }

  Future<void> _handleManualBackup(TreazureController c) async {
    if (!c.isOwner) {
      showTreazureToast(context, '只有账本所有者可以创建云端手动备份');
      return;
    }
    if (_creatingBackup) return;
    setState(() => _creatingBackup = true);
    try {
      await c.createManualSnapshot();
      if (mounted) showTreazureToast(context, '已创建云端快照备份');
    } on Object catch (e) {
      if (mounted) {
        await showTreazureErrorDialog(
          context,
          title: '暂时无法创建备份',
          message: '$e',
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

    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final syncState = c.currentSyncState;
        final readOnly = c.isReadOnlyBook;
        final bookName =
            c.currentBook?.name ?? c.activeBookEntry?.displayName ?? '未选账本';
        final pendingCount = c.pendingTransactionCount;
        final conflictCount = c.openConflicts.length;
        final rejectedCount = c.totalRejectedCount;
        final pause = syncState?.pauseReason;
        final isEpochPaused = pause == PauseReason.epochMismatch;
        final lastSyncText = syncState?.lastSyncAtMs == null
            ? '尚未同步'
            : formatDateTimeShort(syncState!.lastSyncAtMs!);
        _syncPulse(c.busy);

        final List<RemoteSnapshot> latestSnapshots = c.snapshots.length <= 3
            ? c.snapshots
            : c.snapshots.sublist(0, 3);

        final statusHeadline = readOnly
            ? '只读副本 · 已停止同步'
            : (c.isGuest
                  ? '本机离线模式'
                  : (c.busy
                        ? '正在与云端空间对齐…'
                        : (isEpochPaused
                              ? '账本已恢复，等待重新连接'
                              : (pendingCount == 0
                                    ? '云端已同步'
                                    : '还有 $pendingCount 笔等待上传'))));

        final statusHeadlineColor = readOnly
            ? t.readOnlyInk
            : (isEpochPaused ? t.butter : t.mint);

        return Scaffold(
          backgroundColor: t.canvas,
          body: SafeArea(
            bottom: false,
            child: TreazureRefreshBox(
              enabled: !readOnly && !c.isGuest,
              onRefresh: () async => c.syncNow(),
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
                // 1. 顶栏：云朵 + 空间同步 + Treazure 徽章 + 罗小黑头像按钮
                Row(
                  children: [
                    Icon(Icons.cloud_outlined, size: 26, color: t.ink),
                    const SizedBox(width: 8),
                    Text(
                      '空间同步',
                      style: t.headlineLg.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: t.surfaceSunken,
                        borderRadius: BorderRadius.circular(
                          TreazureTheme.radiusSm,
                        ),
                      ),
                      child: Text('Treazure', style: t.labelMd),
                    ),
                    const Spacer(),
                    InkWell(
                      borderRadius: BorderRadius.circular(
                        TreazureTheme.radiusPill,
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => AuthPage(controller: c),
                        ),
                      ),
                      child: const LuoIllustration(
                        asset: LuoAsset.luoXiaoheiAvatarSync,
                        width: 44,
                        height: 44,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: TreazureTheme.spaceMd),

                // 2. 深黑空间同步 Hero 卡（3px 可可描边 + 3/4px 硬阴影 + 奶油黄 3 列指标条）
                RepaintBoundary(
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    decoration: BoxDecoration(
                      color: readOnly ? t.readOnlySurface : t.heroNight,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: readOnly ? t.readOnlyInk : t.ink,
                        width: TreazureTheme.strokeBold,
                      ),
                      boxShadow: readOnly ? const [] : t.hardLg,
                    ),
                    child: Column(
                      children: [
                        RepaintBoundary(
                          child: ScaleTransition(
                            scale: _pulseCtrl,
                            child: const LuoIllustration(
                              asset: LuoAsset.spatialSyncHero,
                              width: 260,
                              height: 142,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (!readOnly && !isEpochPaused && !c.isGuest)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: Icon(
                                  pendingCount == 0
                                      ? Icons.check_rounded
                                      : Icons.sync_rounded,
                                  size: 22,
                                  color: statusHeadlineColor,
                                ),
                              ),
                            Flexible(
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 180),
                                child: Text(
                                  statusHeadline,
                                  key: ValueKey('sync_status_$statusHeadline'),
                                  textAlign: TextAlign.center,
                                  style: t.headlineMd.copyWith(
                                    color: statusHeadlineColor,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      const SizedBox(height: 4),
                      Text(
                        '当前账本：$bookName · 最近同步：$lastSyncText',
                        textAlign: TextAlign.center,
                        style: t.bodySm.copyWith(
                          color: readOnly
                              ? t.readOnlyInk
                              : const Color(0xFFB8B2A6),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // 3 列奶油黄指标条（绝对零技术术语：待上传 / 待确认冲突 / 无法同步）
                      Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 11,
                          horizontal: 6,
                        ),
                        decoration: BoxDecoration(
                          color: readOnly ? t.surface : t.butter,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: readOnly ? t.readOnlyInk : t.ink,
                            width: 1.5,
                          ),
                        ),
                        child: IntrinsicHeight(
                          child: Row(
                            children: [
                              _MetricCell(
                                label: '待上传',
                                value: '$pendingCount',
                                ink: readOnly
                                    ? t.readOnlyInk
                                    : const Color(0xFF18140F),
                              ),
                              VerticalDivider(
                                width: 12,
                                thickness: 1,
                                color: readOnly
                                    ? t.divider
                                    : const Color(0xFFE2D49A),
                              ),
                              _MetricCell(
                                label: '待确认冲突',
                                value: '$conflictCount',
                                ink: readOnly
                                    ? t.readOnlyInk
                                    : const Color(0xFF18140F),
                              ),
                              VerticalDivider(
                                width: 12,
                                thickness: 1,
                                color: readOnly
                                    ? t.divider
                                    : const Color(0xFFE2D49A),
                              ),
                              _MetricCell(
                                label: '无法同步',
                                value: '$rejectedCount',
                                ink: readOnly
                                    ? t.readOnlyInk
                                    : const Color(0xFF18140F),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (!readOnly && !c.isGuest) ...[
                        const SizedBox(height: 14),
                        TactileButton(
                          key: const Key('sync_center_sync_now_button'),
                          label: isEpochPaused ? '前往重新连接向导' : '立即同步',
                          icon: Icons.sync_rounded,
                          expanded: true,
                          onPressed: c.busy
                              ? null
                              : () {
                                  if (isEpochPaused) {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            EpochAlignWizardPage(controller: c),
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
                ),
                const SizedBox(height: TreazureTheme.spaceLg),

                // 3. 云端快照 · 嘿咻守护（非只读、已登录显示）
                if (!readOnly && !c.isGuest) ...[
                  Row(
                    children: [
                      Text('云端快照 · 嘿咻守护', style: t.headlineSm),
                      const SizedBox(width: 6),
                      const LuoIllustration(
                        asset: LuoAsset.heixiuMiniBadge,
                        width: 26,
                        height: 20,
                      ),
                      const Spacer(),
                      InkWell(
                        borderRadius: BorderRadius.circular(
                          TreazureTheme.radiusPill,
                        ),
                        onTap: _creatingBackup
                            ? null
                            : () => _handleManualBackup(c),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: t.butterDeep,
                            borderRadius: BorderRadius.circular(
                              TreazureTheme.radiusPill,
                            ),
                            border: Border.all(
                              color: t.ink,
                              width: TreazureTheme.strokeRegular,
                            ),
                            boxShadow: t.hardSm,
                          ),
                          child: Text(
                            _creatingBackup ? '备份中…' : '+ 手动备份',
                            style: t.labelMd.copyWith(
                              color: const Color(0xFF1E1610),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TactileCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: TreazureTheme.spaceMd,
                      vertical: 6,
                    ),
                    child: Column(
                      children: [
                        if (latestSnapshots.isNotEmpty)
                          for (var i = 0; i < latestSnapshots.length; i++) ...[
                            if (i > 0) Divider(height: 1, color: t.divider),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _triggerPillColor(
                                              t,
                                              latestSnapshots[i].triggerType,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              TreazureTheme.radiusPill,
                                            ),
                                            border: Border.all(
                                              color: t.ink,
                                              width: 1.2,
                                            ),
                                          ),
                                          child: Text(
                                            snapshotTriggerLabel(
                                              latestSnapshots[i].triggerType,
                                            ),
                                            style: t.labelSm.copyWith(
                                              color: const Color(0xFF1E1610),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          '${formatDateTimeShort(latestSnapshots[i].createdAtMs)} · 账单 ${latestSnapshots[i].rowCounts['transactions'] ?? 0} 笔',
                                          style: t.bodySm,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  OutlinedButton(
                                    onPressed: () => Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            SnapshotsPage(controller: c),
                                      ),
                                    ),
                                    child: const Text('预览'),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        if (latestSnapshots.isNotEmpty)
                          Divider(height: 1, color: t.divider),
                        ListTile(
                          key: const Key('sync_center_snapshots_tile'),
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.history_rounded),
                          title: const Text('云端备份与还原预览'),
                          subtitle: Text(
                            c.isOwner
                                ? '可只读预览历史备份、创建备份或还原覆盖'
                                : '可只读预览历史备份（仅所有者可还原）',
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => SnapshotsPage(controller: c),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: TreazureTheme.spaceLg),
                ],

                // 4. 待处理与异常
                Text('待处理与核对', style: t.headlineSm),
                const SizedBox(height: 10),
                TactileCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: TreazureTheme.spaceMd,
                    vertical: 4,
                  ),
                  child: Column(
                    children: [
                      ListTile(
                        key: const Key('sync_center_conflicts_tile'),
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.compare_arrows_rounded),
                        title: const Text('待确认冲突与合并记录'),
                        subtitle: Text(
                          conflictCount == 0
                              ? '当前无待合并冲突'
                              : '$conflictCount 笔待合并 · 记录保留 90 天',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ConflictsPage(controller: c),
                          ),
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        key: const Key('sync_center_rejected_tile'),
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.build_circle_outlined),
                        title: const Text('无法同步的账单'),
                        subtitle: Text(
                          rejectedCount == 0
                              ? '没有需要修正的记录'
                              : '$rejectedCount 条记录等待重新选择关联项',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => RejectedRowsPage(controller: c),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: TreazureTheme.spaceLg),

                // 5. 数据管理（多账本 / 二级分类 / 成员 / 校准与重置 / 导出 / 账号 / 主题）
                Text('数据管理', style: t.headlineSm),
                const SizedBox(height: 10),
                TactileCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: TreazureTheme.spaceMd,
                    vertical: 6,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.menu_book_outlined),
                        title: Text('多账本管理 (${c.books.length}个)'),
                        subtitle: const Text('切换、新建或通过邀请码加入共享账本'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => BooksManagementPage(controller: c),
                          ),
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.category_outlined),
                        title: Text(
                          '二级分类管理 (${c.activeCategories.length}个)',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => CategoriesPage(controller: c),
                          ),
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.group_outlined),
                        title: const Text('成员与共享管理'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => BookMembersPage(controller: c),
                          ),
                        ),
                      ),
                      if (!readOnly && !c.isGuest) ...[
                        const Divider(height: 1),
                        Container(
                          key: const Key('sync_center_reset_card'),
                          child: ListTile(
                            key: const Key('sync_center_reset_tile'),
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.tune_rounded),
                            title: const Text('校准与重置本机同步'),
                            subtitle: const Text('提供安全校准与清空重拉，重拉前支持导出完整备份'),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => SyncResetPage(controller: c),
                              ),
                            ),
                          ),
                        ),
                      ],
                      const Divider(height: 1),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.download_outlined),
                        title: const Text('导出当前账本 CSV / JSON 备份'),
                        subtitle: const Text('含未上传账单、冲突双方版本与近 7 天日志'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () async {
                          final csv = await c.exportBookCsv();
                          if (context.mounted) {
                            await showExportPreviewSheet(
                              context,
                              title: '导出账本数据（CSV）',
                              subtitle: '包含账本流水与待确认冲突两版记录',
                              content: csv,
                            );
                          }
                        },
                      ),
                      const Divider(height: 1),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.person_outline),
                        title: Text(
                          c.isGuest
                              ? '登录或注册云端账号'
                              : '当前账号：${c.currentDisplayName}',
                        ),
                        subtitle: Text(
                          c.isGuest
                              ? '当前为本地游客，登录后可同步并共享账本'
                              : '@${c.authSession!.username}',
                        ),
                        trailing: c.isGuest
                            ? TactileButton(
                                label: '去登录',
                                compact: true,
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => AuthPage(controller: c),
                                  ),
                                ),
                              )
                            : TextButton(
                                onPressed: () async {
                                  final ok = await showCriticalConfirmDialog(
                                    context,
                                    title: '退出当前账号？',
                                    confirmLabel: '退出登录',
                                    body: const Text(
                                      '退出后本地数据文件仍会保留在设备中，随时重新登录即可恢复同步。',
                                    ),
                                  );
                                  if (ok) await c.logout();
                                },
                                child: const Text('退出登录'),
                              ),
                      ),
                      const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text('外观主题', style: t.labelLg),
                            const SizedBox(height: 8),
                            TreazureSlidingSegment<ThemeMode>(
                              value: c.themeMode,
                              onChanged: c.setThemeMode,
                              backgroundColor: t.surfaceSunken,
                              borderColor: t.ink,
                              itemPadding: const EdgeInsets.symmetric(
                                vertical: 7,
                                horizontal: 6,
                              ),
                              textStyle: t.labelMd,
                              options: [
                                TreazureSlidingSegmentOption<ThemeMode>(
                                  value: ThemeMode.system,
                                  label: '跟随系统',
                                  activeColor: t.butter,
                                  activeTextColor: t.onAccentInk,
                                  inactiveTextColor: t.inkSoft,
                                ),
                                TreazureSlidingSegmentOption<ThemeMode>(
                                  value: ThemeMode.light,
                                  label: '暖白',
                                  activeColor: t.mint,
                                  activeTextColor: t.onAccentInk,
                                  inactiveTextColor: t.inkSoft,
                                ),
                                TreazureSlidingSegmentOption<ThemeMode>(
                                  value: ThemeMode.dark,
                                  label: '夜手账',
                                  activeColor: t.heroBlack,
                                  activeTextColor: t.butterLight,
                                  inactiveTextColor: t.inkSoft,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                if (readOnly) ...[
                  const SizedBox(height: TreazureTheme.spaceSm),
                  TactileCard(
                    readOnly: true,
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            '只读副本已脱离同步，如需清理本地存储可在「切换账本」中导出后删除副本',
                          ),
                        ),
                        const SizedBox(width: 8),
                        const LuoIllustration(
                          asset: LuoAsset.luoXiaoheiSit,
                          width: 58,
                          height: 54,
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

class _MetricCell extends StatelessWidget {
  const _MetricCell({
    required this.label,
    required this.value,
    required this.ink,
  });

  final String label;
  final String value;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: t.labelSm.copyWith(color: ink.withValues(alpha: 0.85)),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: t.headlineMd.copyWith(
              color: ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
