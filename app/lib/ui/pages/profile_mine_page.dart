/// 主导航第 4 页「我的」（04 我的 · 对齐官方正式稿 node 38:4406，390×869）。
///
/// 覆盖：
/// - 顶栏：我的 + Treazure 浅胶囊 + 38×38 圆角方形设置钮
/// - 个人身份卡：薄荷圆环头像 + 昵称与奶油黄角色胶囊 + 当前账本
/// - 浅薄荷绿「空间同步中心」主卡片：
///   - 游客未登录态：明确可继续本地记账，零联网，提供清晰「登录 / 注册 / 连接配置」入口
///   - 已登录态：「立即同步」停留在原卡，仅在真实同步开始（isSyncingNow）时原地展示上传中且防双击；
///     绝不将普通 controller.busy 误判为上传中；完成后原卡按真实结果分别显示
///     已同步 / 待确认冲突 / 无法同步 / 断网或服务不可达 / 登录过期 / 账本已恢复 / 只读副本，
///     仅在用户主动点击「去处理」或「重试」时才导航或再次请求，绝不伪造百分比、网络状态或时间。
/// - 同步与异常核对三行卡片（圆角方形糖果图标）
/// - 「账本与数据」+ 嘿咻 + 三栏横排胶囊卡（多账本管理 / 二级分类 / 成员与共享）
/// - 独立「设置」卡片
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../domain/ledger/money.dart';
import '../../domain/sync/pause_reason.dart';
import '../theme/treazure_theme.dart';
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
import 'settings_page.dart';
import 'snapshots_page.dart';
import 'sync_center_page.dart';

class ProfileMinePage extends StatelessWidget {
  const ProfileMinePage({super.key, required this.controller});

  final TreazureController controller;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final c = controller;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final syncState = c.currentSyncState;
        final readOnly = c.isReadOnlyBook;
        final bookName =
            c.currentBook?.name ?? c.activeBookEntry?.displayName ?? '未选账本';
        final bookCurrency = c.currentBook?.currency ?? 'CNY';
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

        final roleLabel = c.isOwner ? '所有者' : '成员';

        final statusInfo = _resolveSyncCardStatus(
          isGuest: c.isGuest,
          readOnly: readOnly,
          isSyncingNow: isSyncingNow,
          isAuthRequired: isAuthRequired,
          isEpochPaused: isEpochPaused,
          hasSyncError: hasSyncError,
          conflictCount: conflictCount,
          rejectedCount: rejectedCount,
          pendingCount: pendingCount,
          t: t,
        );

        final spaceCardBg = readOnly
            ? t.readOnlySurface
            : c.isGuest
            ? (isDark ? t.surface : const Color(0xFFFFF0CC))
            : (isDark ? const Color(0xFF1F3021) : const Color(0xFFE6F7E2));

        return Scaffold(
          backgroundColor: t.canvas,
          body: SafeArea(
            bottom: false,
            child: TreazureRefreshBox(
              enabled: !readOnly && !c.isGuest && !isSyncingNow,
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
                  if (c.isGuest)
                    Row(
                      children: [
                        if (Navigator.of(context).canPop()) ...[
                          SizedBox(
                            width: 38,
                            height: 38,
                            child: TactileCard(
                              key: const Key('mine_back_button'),
                              radius: TreazureTheme.radiusPill,
                              borderWidth: TreazureTheme.strokeHairline,
                              showShadow: false,
                              padding: EdgeInsets.zero,
                              onTap: () => Navigator.of(context).maybePop(),
                              child: Center(
                                child: Icon(
                                  Icons.arrow_back_rounded,
                                  size: 20,
                                  color: t.ink,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: InkWell(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => AuthPage(controller: c),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: t.surface,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: t.ink),
                                  ),
                                  child: Icon(
                                    Icons.person_outline_rounded,
                                    color: t.ink,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text('未登录', style: t.headlineSm),
                                ),
                                const SizedBox(width: 8),
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: t.butter,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    child: Text(
                                      '本地账户',
                                      style: t.labelSm.copyWith(
                                        color: t.onAccentInk,
                                      ),
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: t.inkSoft,
                                  size: 18,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    )
                  else ...[
                    // 1. 顶栏：我的 + Treazure 胶囊 + 38×38 圆角方形设置按钮
                    Row(
                      children: [
                        if (Navigator.of(context).canPop()) ...[
                          SizedBox(
                            width: 38,
                            height: 38,
                            child: TactileCard(
                              key: const Key('mine_back_button'),
                              radius: TreazureTheme.radiusPill,
                              borderWidth: TreazureTheme.strokeHairline,
                              showShadow: false,
                              padding: EdgeInsets.zero,
                              onTap: () => Navigator.of(context).maybePop(),
                              child: Center(
                                child: Icon(
                                  Icons.arrow_back_rounded,
                                  size: 20,
                                  color: t.ink,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Text(
                          '我的',
                          style: t.headlineLg.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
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
                        SizedBox(
                          width: 38,
                          height: 38,
                          child: TactileCard(
                            key: const Key('mine_settings_button'),
                            radius: TreazureTheme.radiusPill,
                            borderWidth: TreazureTheme.strokeHairline,
                            showShadow: false,
                            padding: EdgeInsets.zero,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => SettingsPage(controller: c),
                              ),
                            ),
                            child: Center(
                              child: Icon(
                                Icons.settings_outlined,
                                size: 20,
                                color: t.ink,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // 2. 个人身份卡片
                    TactileCard(
                      radius: 20,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => c.isGuest
                              ? AuthPage(controller: c)
                              : SettingsPage(controller: c),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 50,
                            height: 50,
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: t.mint.withValues(alpha: 0.35),
                              shape: BoxShape.circle,
                              border: Border.all(color: t.ink, width: 1.8),
                            ),
                            child: const LuoIllustration(
                              asset: LuoAsset.luoXiaoheiAvatarSync,
                              width: 42,
                              height: 42,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        c.currentDisplayName,
                                        style: t.headlineSm,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: t.butter,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        border: Border.all(
                                          color: t.ink,
                                          width: 1.3,
                                        ),
                                      ),
                                      child: Text(
                                        roleLabel,
                                        style: t.labelSm.copyWith(
                                          color: t.onAccentInk,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  c.isGuest
                                      ? '当前账本：$bookName ($bookCurrency) · 可继续本地记账'
                                      : '@${c.authSession!.username} · 当前账本：$bookName ($bookCurrency)',
                                  style: t.bodySm,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(Icons.chevron_right_rounded, color: t.inkSoft),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  // 3. 浅薄荷绿「空间同步中心」卡片（原地同步状态 + 明确操作入口）
                  RepaintBoundary(
                    child: Container(
                      key: const Key('mine_space_card'),
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                      decoration: BoxDecoration(
                        color: spaceCardBg,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: readOnly ? t.readOnlyInk : t.ink,
                          width: TreazureTheme.strokeRegular,
                        ),
                        boxShadow: readOnly ? const [] : t.hardMd,
                      ),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final isCompactWidth = constraints.maxWidth < 290;
                          final metricsStrip = _SpaceMetricsBar(
                            readOnly: readOnly,
                            pendingCount: pendingCount,
                            conflictCount: conflictCount,
                            rejectedCount: rejectedCount,
                          );

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: t.surface,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        border: Border.all(
                                          color: readOnly
                                              ? t.readOnlyInk
                                              : t.ink,
                                          width: 1.5,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 7,
                                            height: 7,
                                            decoration: BoxDecoration(
                                              color: statusInfo.dotColor,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Flexible(
                                            child: Text(
                                              '空间同步中心',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: t.labelSm.copyWith(
                                                color: t.ink,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  const SizedBox(width: 8),
                                  TextButton(
                                    key: Key(
                                      c.isGuest
                                          ? 'mine_guest_server_config_button'
                                          : 'mine_open_sync_center_button',
                                    ),
                                    onPressed: () => Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => c.isGuest
                                            ? AuthPage(
                                                controller: c,
                                                initialExpandServer: true,
                                              )
                                            : SyncCenterPage(controller: c),
                                      ),
                                    ),
                                    style: TextButton.styleFrom(
                                      foregroundColor: t.ink,
                                      minimumSize: const Size(0, 32),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                      ),
                                    ),
                                    child: Text(
                                      c.isGuest ? '连接配置 ›' : '同步详情 ›',
                                      style: t.labelSm,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  if (c.isGuest)
                                    CloudMascotIllustration(
                                      width: isCompactWidth ? 84 : 116,
                                    )
                                  else
                                    LuoIllustration(
                                      asset: LuoAsset.spatialSyncHero,
                                      width: isCompactWidth ? 76 : 100,
                                      height: isCompactWidth ? 68 : 88,
                                    ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            if (isSyncingNow) ...[
                                              SizedBox(
                                                key: const Key(
                                                  'mine_sync_in_progress_indicator',
                                                ),
                                                width: 14,
                                                height: 14,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: t.mintInk,
                                                    ),
                                              ),
                                              const SizedBox(width: 6),
                                            ],
                                            Expanded(
                                              child: Text(
                                                statusInfo.headline,
                                                key: const Key(
                                                  'mine_sync_status_headline',
                                                ),
                                                style: t.labelLg.copyWith(
                                                  color:
                                                      statusInfo.headlineColor,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          c.isGuest
                                              ? '无需登录，也能在本机记账\n登录后可开启云同步'
                                              : '最近同步：$lastSyncText',
                                          style: t.bodySm,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              if (!c.isGuest) ...[
                                const SizedBox(height: 8),
                                metricsStrip,
                              ],

                              // 原地真实结果提示与显式处理/重试动作（绝不自动跳转或伪造状态）
                              if (statusInfo.outcomeMessage != null &&
                                  statusInfo.actionKind !=
                                      _SyncOutcomeActionKind.none) ...[
                                const SizedBox(height: 10),
                                _SyncOutcomeBanner(
                                  message: statusInfo.outcomeMessage!,
                                  actionLabel: statusInfo.actionLabel!,
                                  actionKey: statusInfo.actionKey!,
                                  onAction: () => _handleOutcomeAction(
                                    context,
                                    c,
                                    statusInfo.actionKind,
                                  ),
                                ),
                              ],

                              if (!readOnly && !c.isGuest) ...[
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TactileButton(
                                        key: const Key('mine_sync_now_button'),
                                        label: isSyncingNow
                                            ? '上传中…'
                                            : (isEpochPaused
                                                  ? '前往重新连接'
                                                  : '立即同步'),
                                        icon: Icons.sync_rounded,
                                        compact: true,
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
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: TactileButton(
                                        label: '云端快照',
                                        icon: Icons.history_rounded,
                                        variant: TactileButtonVariant.secondary,
                                        compact: true,
                                        expanded: true,
                                        onPressed: () => Navigator.of(context)
                                            .push(
                                              MaterialPageRoute(
                                                builder: (_) => SnapshotsPage(
                                                  controller: c,
                                                ),
                                              ),
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ] else if (c.isGuest) ...[
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TactileButton(
                                        key: const Key(
                                          'mine_guest_login_button',
                                        ),
                                        label: '登录并同步',
                                        compact: true,
                                        expanded: true,
                                        onPressed: () => Navigator.of(context)
                                            .push(
                                              MaterialPageRoute(
                                                builder: (_) => AuthPage(
                                                  controller: c,
                                                  initialRegister: false,
                                                ),
                                              ),
                                            ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: TactileButton(
                                        key: const Key(
                                          'mine_guest_register_button',
                                        ),
                                        label: '注册账号',
                                        variant: TactileButtonVariant.secondary,
                                        compact: true,
                                        expanded: true,
                                        onPressed: () => Navigator.of(context)
                                            .push(
                                              MaterialPageRoute(
                                                builder: (_) => AuthPage(
                                                  controller: c,
                                                  initialRegister: true,
                                                ),
                                              ),
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (c.isGuest)
                    _GuestProfileActions(controller: c)
                  else ...[
                    // 4. 同步与异常核对三行白卡（38×38 圆角方形糖果图标）
                    TactileCard(
                      radius: 20,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      child: Column(
                        children: [
                          if (!readOnly && !c.isGuest) ...[
                            _MineFeatureRow(
                              key: const Key('sync_center_snapshots_tile'),
                              icon: Icons.history_rounded,
                              iconBg: t.lavenderSoft,
                              title: '云端快照与还原预览',
                              subtitle: c.isOwner
                                  ? '可只读预览历史备份、创建备份或还原覆盖'
                                  : '可只读预览历史备份（仅所有者可还原）',
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => SnapshotsPage(controller: c),
                                ),
                              ),
                            ),
                            Divider(height: 1, color: t.divider),
                          ],
                          _MineFeatureRow(
                            icon: Icons.compare_arrows_rounded,
                            iconBg: t.butter,
                            title: '待确认冲突与合并记录',
                            subtitle: conflictCount == 0
                                ? '当前无待合并冲突'
                                : '$conflictCount 笔待合并 · 记录保留 90 天',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ConflictsPage(controller: c),
                              ),
                            ),
                          ),
                          Divider(height: 1, color: t.divider),
                          _MineFeatureRow(
                            icon: Icons.build_circle_outlined,
                            iconBg: t.coralSoft,
                            title: '无法同步的账单',
                            subtitle: rejectedCount == 0
                                ? '没有需要修正的记录'
                                : '$rejectedCount 条记录等待重新选择关联项',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => RejectedRowsPage(controller: c),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // 5. 「账本与数据」+ 嘿咻 + 三栏横排胶囊卡
                    Row(
                      children: [
                        Text('账本与数据', style: t.headlineSm),
                        const SizedBox(width: 6),
                        const LuoIllustration(
                          asset: LuoAsset.heixiuFront,
                          width: 24,
                          height: 20,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TactileCard(
                      radius: 18,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 10,
                      ),
                      child: IntrinsicHeight(
                        child: Row(
                          children: [
                            _QuickDataSegment(
                              label: '多账本管理',
                              sublabel: '${c.books.length}个',
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      BooksManagementPage(controller: c),
                                ),
                              ),
                            ),
                            VerticalDivider(
                              width: 1,
                              thickness: 1.2,
                              color: t.divider,
                            ),
                            _QuickDataSegment(
                              label: '二级分类',
                              sublabel: '${c.activeCategories.length}个',
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => CategoriesPage(controller: c),
                                ),
                              ),
                            ),
                            VerticalDivider(
                              width: 1,
                              thickness: 1.2,
                              color: t.divider,
                            ),
                            _QuickDataSegment(
                              label: '成员与共享',
                              sublabel:
                                  '${c.activeBookEntry?.memberCount ?? 1}人',
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      BookMembersPage(controller: c),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 6. 独立「设置」卡片
                    TactileCard(
                      key: const Key('mine_settings_tile'),
                      radius: 20,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => SettingsPage(controller: c),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: t.mint.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: t.ink, width: 1.6),
                            ),
                            child: Icon(
                              Icons.settings_outlined,
                              size: 20,
                              color: t.onAccentInk,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('设置', style: t.labelLg),
                                const SizedBox(height: 2),
                                Text(
                                  '默认币种、隐私遮罩、服务器地址与导出',
                                  style: t.bodySm,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, color: t.inkSoft),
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

  void _handleOutcomeAction(
    BuildContext context,
    TreazureController c,
    _SyncOutcomeActionKind kind,
  ) {
    switch (kind) {
      case _SyncOutcomeActionKind.none:
        return;
      case _SyncOutcomeActionKind.reauth:
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => AuthPage(controller: c, isReauth: true),
          ),
        );
      case _SyncOutcomeActionKind.epochAlign:
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => EpochAlignWizardPage(controller: c),
          ),
        );
      case _SyncOutcomeActionKind.retry:
        c.syncNow();
      case _SyncOutcomeActionKind.conflicts:
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => ConflictsPage(controller: c)));
      case _SyncOutcomeActionKind.rejected:
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => RejectedRowsPage(controller: c)),
        );
    }
  }
}

enum _SyncOutcomeActionKind {
  none,
  reauth,
  epochAlign,
  retry,
  conflicts,
  rejected,
}

class _GuestProfileActions extends StatelessWidget {
  const _GuestProfileActions({required this.controller});

  final TreazureController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    void open(Widget page) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _GuestActionGroup(
          title: '账本与共享',
          children: [
            _GuestActionRow(
              label: '账本管理',
              onTap: () => open(BooksManagementPage(controller: c)),
            ),
            _GuestActionRow(
              label: '分类管理',
              onTap: () => open(CategoriesPage(controller: c)),
            ),
            _GuestActionRow(
              label: '成员与共享（需登录）',
              onTap: () => open(AuthPage(controller: c)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _GuestActionGroup(
          title: '备份与同步',
          children: [
            _GuestActionRow(
              label: '云端备份与恢复（需登录）',
              onTap: () => open(AuthPage(controller: c)),
            ),
            _GuestActionRow(
              label: '账单导出',
              onTap: () async {
                try {
                  final csv = await c.exportBookCsv();
                  if (!context.mounted) return;
                  await showExportPreviewSheet(
                    context,
                    title: '导出账本数据（CSV）',
                    subtitle: '已生成当前账本完整备份',
                    content: csv,
                  );
                } on Object {
                  if (context.mounted) showTreazureToast(context, '暂时无法导出账单');
                }
              },
            ),
            _GuestActionRow(
              label: '同步服务器',
              onTap: () =>
                  open(AuthPage(controller: c, initialExpandServer: true)),
            ),
            _GuestActionRow(
              label: '登录后管理同步',
              onTap: () => open(AuthPage(controller: c)),
            ),
            _GuestActionRow(
              label: '查看连接状态',
              onTap: () => open(SyncCenterPage(controller: c)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _GuestActionGroup(
          title: '隐私与账号',
          children: [
            _GuestActionRow(
              key: const Key('mine_settings_button'),
              label: '默认隐藏金额',
              onTap: () => open(SettingsPage(controller: c)),
            ),
            _GuestActionRow(
              label: '登录 / 注册',
              onTap: () => open(AuthPage(controller: c)),
            ),
          ],
        ),
      ],
    );
  }
}

class _GuestActionGroup extends StatelessWidget {
  const _GuestActionGroup({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: t.labelSm.copyWith(color: t.inkSoft)),
        const SizedBox(height: 4),
        TactileCard(
          radius: 18,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) Divider(height: 1, color: t.divider),
                children[i],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _GuestActionRow extends StatelessWidget {
  const _GuestActionRow({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Row(
          children: [
            Expanded(child: Text(label, style: t.labelMd)),
            Icon(Icons.chevron_right_rounded, size: 16, color: t.inkSoft),
          ],
        ),
      ),
    );
  }
}

class _SyncCardStatusInfo {
  const _SyncCardStatusInfo({
    required this.headline,
    required this.headlineColor,
    required this.dotColor,
    this.outcomeMessage,
    this.actionLabel,
    this.actionKey,
    this.actionKind = _SyncOutcomeActionKind.none,
  });

  final String headline;
  final Color headlineColor;
  final Color dotColor;
  final String? outcomeMessage;
  final String? actionLabel;
  final Key? actionKey;
  final _SyncOutcomeActionKind actionKind;
}

_SyncCardStatusInfo _resolveSyncCardStatus({
  required bool isGuest,
  required bool readOnly,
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
    return _SyncCardStatusInfo(
      headline: '只读副本 · 已停止同步',
      headlineColor: t.readOnlyInk,
      dotColor: t.readOnlyInk,
    );
  }
  if (isGuest) {
    return _SyncCardStatusInfo(
      headline: '未开启云同步',
      headlineColor: t.ink,
      dotColor: t.mintDeep,
    );
  }
  if (isSyncingNow) {
    return _SyncCardStatusInfo(
      headline: '正在上传与同步…',
      headlineColor: t.mintInk,
      dotColor: t.mintDeep,
    );
  }
  if (isAuthRequired) {
    return _SyncCardStatusInfo(
      headline: '登录已过期，请重新登录',
      headlineColor: t.coralInk,
      dotColor: t.coralInk,
      outcomeMessage: '自动同步已暂停，本地账单已安全保留',
      actionLabel: '去处理',
      actionKey: const Key('mine_sync_handle_auth_button'),
      actionKind: _SyncOutcomeActionKind.reauth,
    );
  }
  if (isEpochPaused) {
    return _SyncCardStatusInfo(
      headline: '账本已恢复，等待重新连接',
      headlineColor: t.coralInk,
      dotColor: t.butterDeep,
      outcomeMessage: '云端账本已还原，需手动确认对齐方式',
      actionLabel: '去处理',
      actionKey: const Key('mine_sync_handle_epoch_button'),
      actionKind: _SyncOutcomeActionKind.epochAlign,
    );
  }
  if (hasSyncError) {
    return _SyncCardStatusInfo(
      headline: '同步未完成 · 网络或服务暂不可达',
      headlineColor: t.coralInk,
      dotColor: t.coralInk,
      outcomeMessage: '连接失败，本地账单已保留，可稍后重试',
      actionLabel: '重试',
      actionKey: const Key('mine_sync_retry_button'),
      actionKind: _SyncOutcomeActionKind.retry,
    );
  }
  if (conflictCount > 0) {
    return _SyncCardStatusInfo(
      headline: '有 $conflictCount 笔待确认冲突',
      headlineColor: t.coralInk,
      dotColor: t.butterDeep,
      outcomeMessage: '多端修改了同一记录，请手动核对保留版本',
      actionLabel: '去处理',
      actionKey: const Key('mine_sync_handle_conflict_button'),
      actionKind: _SyncOutcomeActionKind.conflicts,
    );
  }
  if (rejectedCount > 0) {
    return _SyncCardStatusInfo(
      headline: '有 $rejectedCount 条记录无法同步',
      headlineColor: t.coralInk,
      dotColor: t.coralInk,
      outcomeMessage: '关联账户或分类已变更，需手动修正后重传',
      actionLabel: '去处理',
      actionKey: const Key('mine_sync_handle_rejected_button'),
      actionKind: _SyncOutcomeActionKind.rejected,
    );
  }
  if (pendingCount > 0) {
    return _SyncCardStatusInfo(
      headline: '还有 $pendingCount 笔等待上传',
      headlineColor: t.mintInk,
      dotColor: t.mintDeep,
    );
  }
  return _SyncCardStatusInfo(
    headline: '✓ 云端已同步',
    headlineColor: t.mintInk,
    dotColor: t.mintDeep,
  );
}

class _SpaceMetricsBar extends StatelessWidget {
  const _SpaceMetricsBar({
    required this.readOnly,
    required this.pendingCount,
    required this.conflictCount,
    required this.rejectedCount,
  });

  final bool readOnly;
  final int pendingCount;
  final int conflictCount;
  final int rejectedCount;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
      decoration: BoxDecoration(
        color: readOnly ? t.surface : t.butter,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: readOnly ? t.readOnlyInk : t.ink, width: 1.5),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            _SpaceMetric(
              label: '待上传',
              value: '$pendingCount',
              ink: readOnly ? t.readOnlyInk : t.onAccentInk,
            ),
            VerticalDivider(
              width: 8,
              thickness: 1,
              color: readOnly ? t.divider : t.ink.withValues(alpha: 0.16),
            ),
            _SpaceMetric(
              label: '待确认冲突',
              value: '$conflictCount',
              ink: readOnly
                  ? t.readOnlyInk
                  : (conflictCount > 0 ? t.coralInk : t.onAccentInk),
            ),
            VerticalDivider(
              width: 8,
              thickness: 1,
              color: readOnly ? t.divider : t.ink.withValues(alpha: 0.16),
            ),
            _SpaceMetric(
              label: '无法同步',
              value: '$rejectedCount',
              ink: readOnly
                  ? t.readOnlyInk
                  : (rejectedCount > 0 ? t.coralInk : t.onAccentInk),
            ),
          ],
        ),
      ),
    );
  }
}

class _SyncOutcomeBanner extends StatelessWidget {
  const _SyncOutcomeBanner({
    required this.message,
    required this.actionLabel,
    required this.actionKey,
    required this.onAction,
  });

  final String message;
  final String actionLabel;
  final Key actionKey;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Container(
      key: const Key('mine_sync_outcome_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.ink, width: 1.5),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 18, color: t.coralInk),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: t.bodySm.copyWith(color: t.ink),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          TactileButton(
            key: actionKey,
            label: actionLabel,
            variant: TactileButtonVariant.butter,
            compact: true,
            onPressed: onAction,
          ),
        ],
      ),
    );
  }
}

class _MineFeatureRow extends StatelessWidget {
  const _MineFeatureRow({
    super.key,
    required this.icon,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: t.ink, width: 1.6),
              ),
              child: Icon(icon, size: 19, color: t.onAccentInk),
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
                    style: t.bodySm,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: t.inkSoft),
          ],
        ),
      ),
    );
  }
}

class _QuickDataSegment extends StatelessWidget {
  const _QuickDataSegment({
    required this.label,
    required this.sublabel,
    required this.onTap,
  });

  final String label;
  final String sublabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: t.labelMd.copyWith(fontWeight: FontWeight.w800),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(sublabel, style: t.labelSm.copyWith(color: t.inkSoft)),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpaceMetric extends StatelessWidget {
  const _SpaceMetric({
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
            textAlign: TextAlign.center,
            style: t.labelSm.copyWith(
              fontSize: 10,
              color: ink.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: t.labelLg.copyWith(
              color: ink,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
