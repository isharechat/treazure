/// 主导航第 4 页「我的」（04 我的 · 对齐官方正式稿 node 3:412 / 38:2032 / 38:4409）。
///
/// 覆盖：
/// - 顶栏：共用 `TreazureBackButton` + 身份条（游客：未登录+本地账户→登录；已登录：头像+昵称+云账户→个人资料弹窗）
/// - 空间同步中心主卡片（使用 `t.softMint` / `t.softButter` / `t.readOnlySurface` Token）：
///   - 游客未登录态：明确可继续本地记账，零联网，提供清晰「登录并同步 / 注册账号 / 连接配置」入口
///   - 已登录态：「立即同步」停留在原卡，仅在真实同步开始（isSyncingNow）时原地展示上传中且防双击；
///     绝不将普通 controller.busy 误判为上传中；完成后原卡按真实结果分别显示
///     已同步 / 待确认冲突 / 无法同步 / 断网或服务不可达 / 登录过期 / 账本已恢复 / 只读副本，
///     仅在用户主动点击「去处理」或「重试」时才导航或再次请求，绝不伪造百分比、网络状态或时间。
///   - 三项指标条（待上传 / 待确认冲突 / 无法同步）均支持点击直达对应页面。
/// - 已登录 / 游客统一平铺三组列表（账本与共享 / 备份与同步 / 隐私与账号），
///   全部抽屉复用 `showTreazureModalSheet` + `TreazureBottomSheetShell`。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../domain/ledger/money.dart';
import '../../domain/sync/app_terminology.dart';
import '../../domain/sync/pause_reason.dart';
import '../../domain/sync/sync_api.dart';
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
import 'settings_page.dart';
import 'snapshots_page.dart';
import 'sync_center_page.dart';
import 'sync_reset_page.dart';

class ProfileMinePage extends StatelessWidget {
  const ProfileMinePage({super.key, required this.controller});

  final TreazureController controller;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final c = controller;

    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final syncState = c.currentSyncState;
        final readOnly = c.isReadOnlyBook;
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
            ? t.softButter
            : t.softMint;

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
                  // 1. 统一顶栏：共用返回按钮 + 身份入口条（游客跳登录，已登录弹个人资料）
                  Row(
                    children: [
                      if (Navigator.of(context).canPop()) ...[
                        const TreazureBackButton(key: Key('mine_back_button')),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: _IdentityHeaderBar(
                          controller: c,
                          onTap: () {
                            if (c.isGuest) {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => AuthPage(controller: c),
                                ),
                              );
                            } else {
                              _openProfileSheet(context, c);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // 2. 「空间同步中心」主卡片（原地同步状态 + 可点击三项指标 + 明确操作入口）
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
                            onTapPending: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => SyncCenterPage(controller: c),
                              ),
                            ),
                            onTapConflicts: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ConflictsPage(controller: c),
                              ),
                            ),
                            onTapRejected: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => RejectedRowsPage(controller: c),
                              ),
                            ),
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
                                      style: t.labelSm.copyWith(color: t.ink),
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
                                                      color: t.isDark
                                                          ? t.mint
                                                          : t.mintInk,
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
                  const SizedBox(height: 14),

                  // 3. 收敛后的平铺分组列表（已登录与游客采用统一三组信息架构）
                  if (c.isGuest)
                    _GuestProfileActions(controller: c)
                  else
                    _LoggedInProfileActions(controller: c, readOnly: readOnly),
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

String _themeModeLabel(ThemeMode mode) => switch (mode) {
  ThemeMode.light => '暖白手账',
  ThemeMode.dark => '夜手账',
  ThemeMode.system => '跟随系统',
};

Future<void> _openThemeSheet(BuildContext context, TreazureController c) async {
  await showTreazureModalSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => ListenableBuilder(
      listenable: c,
      builder: (ctx, _) {
        final t = TreazureTheme.of(ctx);
        return TreazureBottomSheetShell(
          containerKey: const Key('mine_theme_sheet'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('手账外观主题', style: t.headlineMd),
              const SizedBox(height: 6),
              Text('可随时切换暖白、夜手账或跟随系统外观。', style: t.bodySm),
              const SizedBox(height: 14),
              TreazureSlidingSegment<ThemeMode>(
                key: const Key('mine_theme_segment'),
                value: c.themeMode,
                onChanged: c.setThemeMode,
                backgroundColor: t.surfaceSunken,
                borderColor: t.ink,
                itemPadding: const EdgeInsets.symmetric(
                  vertical: 8,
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
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    ),
  );
}

Future<void> _openProfileSheet(
  BuildContext context,
  TreazureController c,
) async {
  final saved = await showTreazureModalSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _ProfileEditSheet(controller: c),
  );
  if (saved == true && context.mounted) {
    showTreazureToast(context, '昵称已保存到云端');
  }
}

/// 个人资料编辑弹层（F27）：昵称可编辑，保存走 `PATCH /api/v1/auth/me`。
///
/// 头像选择 UI 尚未实现，avatarKey 仅保留为 API 可选参数；
/// 失败时在弹层内展示人性化错误，不关闭弹层。
class _ProfileEditSheet extends StatefulWidget {
  const _ProfileEditSheet({required this.controller});

  final TreazureController controller;

  @override
  State<_ProfileEditSheet> createState() => _ProfileEditSheetState();
}

class _ProfileEditSheetState extends State<_ProfileEditSheet> {
  late final TextEditingController _nameCtrl;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.controller.currentDisplayName);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  bool get _canSave {
    final trimmed = _nameCtrl.text.trim();
    if (trimmed.isEmpty || trimmed.runes.length > 64) return false;
    return trimmed != widget.controller.currentDisplayName.trim();
  }

  Future<void> _save() async {
    if (_saving || !_canSave) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.controller.updateProfile(
        displayName: _nameCtrl.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on SyncApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = humanizeApiError(e.code, e.message);
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = '保存失败，请稍后重试';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;
    final username = c.authSession?.username ?? '';
    final roleLabel = c.isOwner ? '当前账本所有者' : '当前账本成员';
    return TreazureBottomSheetShell(
      containerKey: const Key('mine_profile_sheet'),
      padding: EdgeInsets.fromLTRB(
        16,
        10,
        16,
        14 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('个人资料', style: t.headlineMd),
          const SizedBox(height: 4),
          Text('修改昵称后点按保存，将同步到云端。', style: t.bodySm),
          const SizedBox(height: 14),
          TextField(
            key: const Key('mine_profile_display_name_field'),
            controller: _nameCtrl,
            enabled: !_saving,
            maxLength: 64,
            decoration: const InputDecoration(
              labelText: '昵称',
              hintText: '1–64 个字符',
              counterText: '',
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (username.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text('@$username · $roleLabel', style: t.bodySm),
          ],
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(TreazureTheme.radiusLg),
              border: Border.all(
                color: t.divider,
                width: TreazureTheme.strokeHairline,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: t.softMint,
                    shape: BoxShape.circle,
                    border: Border.all(color: t.ink, width: 1.5),
                  ),
                  child: const LuoIllustration(
                    asset: LuoAsset.luoXiaoheiAvatarSync,
                    width: 28,
                    height: 28,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text('头像：默认角色', style: t.listTitle)),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: t.bodySm.copyWith(color: t.coralInk),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TactileButton(
                  label: '取消',
                  variant: TactileButtonVariant.secondary,
                  compact: true,
                  expanded: true,
                  onPressed: _saving
                      ? null
                      : () => Navigator.of(context).pop(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TactileButton(
                  key: const Key('mine_profile_save_button'),
                  label: _saving ? '保存中…' : '保存',
                  compact: true,
                  expanded: true,
                  onPressed: (_saving || !_canSave) ? null : _save,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

Future<void> _openExportSheet(
  BuildContext context,
  TreazureController c,
) async {
  final format = await showTreazureModalSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) {
      final t = TreazureTheme.of(ctx);
      return TreazureBottomSheetShell(
        containerKey: const Key('mine_export_sheet'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('账单导出', style: t.headlineMd),
            const SizedBox(height: 4),
            Text('选择需要导出的备份格式，仅在本地生成。', style: t.bodySm),
            const SizedBox(height: 12),
            TactileCard(
              radius: 18,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Column(
                children: [
                  _MineActionRow(
                    key: const Key('mine_export_csv_option'),
                    label: '导出账单表格（CSV）',
                    onTap: () => Navigator.of(ctx).pop('csv'),
                  ),
                  Divider(height: 1, color: t.divider),
                  _MineActionRow(
                    key: const Key('mine_export_json_option'),
                    label: '导出完整备份（JSON）',
                    onTap: () => Navigator.of(ctx).pop('json'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
          ],
        ),
      );
    },
  );

  if (format == null || !context.mounted) return;
  try {
    if (format == 'csv') {
      final csv = await c.exportBookCsv();
      if (!context.mounted) return;
      await showExportPreviewSheet(
        context,
        title: '导出账本数据（CSV）',
        subtitle: '已生成当前账本完整备份',
        content: csv,
      );
    } else {
      final json = await c.exportRescueJson();
      if (!context.mounted) return;
      await showExportPreviewSheet(
        context,
        title: '导出完整备份（JSON）',
        subtitle: '含当前账本完整数据与待确认冲突版本',
        content: json,
      );
    }
  } on Object {
    if (context.mounted) showTreazureToast(context, '暂时无法导出账单');
  }
}

Future<void> _exportSyncLogs(BuildContext context, TreazureController c) async {
  try {
    final logs = await c.exportSyncLogs();
    if (!context.mounted) return;
    await showExportPreviewSheet(
      context,
      title: '近 7 天同步日志',
      subtitle: '仅保存在本机，不会自动上传',
      content: logs,
    );
  } on Object {
    if (context.mounted) showTreazureToast(context, '暂时无法导出同步日志');
  }
}

Future<void> _openServerSheet(
  BuildContext context,
  TreazureController c,
) async {
  await showTreazureModalSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _ServerConfigSheet(controller: c),
  );
}

Future<void> _confirmAndLogout(
  BuildContext context,
  TreazureController c,
) async {
  final ok = await showCriticalConfirmDialog(
    context,
    title: '退出当前账号？',
    confirmLabel: '确认退出',
    body: const Text('退出后本机账本文件仍会安全保留，随时重新登录即可恢复同步。'),
  );
  if (!ok) return;
  try {
    await c.logout();
    if (context.mounted) {
      showTreazureToast(context, '已退出当前账号');
    }
  } on Object {
    if (context.mounted) {
      showTreazureToast(context, '退出账号失败，请稍后重试');
    }
  }
}

class _ServerConfigSheet extends StatefulWidget {
  const _ServerConfigSheet({required this.controller});

  final TreazureController controller;

  @override
  State<_ServerConfigSheet> createState() => _ServerConfigSheetState();
}

class _ServerConfigSheetState extends State<_ServerConfigSheet> {
  late final TextEditingController _serverCtrl;
  bool _testing = false;
  String? _feedback;
  bool? _ok;

  @override
  void initState() {
    super.initState();
    _serverCtrl = TextEditingController(text: widget.controller.apiBaseUrl);
  }

  @override
  void dispose() {
    _serverCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveAndTest() async {
    final raw = _serverCtrl.text.trim();
    final parsed = Uri.tryParse(raw);
    if (raw.isEmpty ||
        parsed == null ||
        !(parsed.isScheme('http') || parsed.isScheme('https')) ||
        parsed.host.isEmpty) {
      setState(() {
        _ok = false;
        _feedback = '请输入包含有效协议与主机的服务器地址';
      });
      return;
    }
    setState(() {
      _testing = true;
      _feedback = null;
    });
    try {
      await widget.controller.setApiBaseUrl(raw);
      final reachable = await widget.controller.testServerConnection(raw);
      if (!mounted) return;
      setState(() {
        _ok = reachable;
        _feedback = reachable ? '服务器连接正常，已保存地址' : '已保存地址，但当前暂时无法连接服务器';
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _ok = false;
        _feedback = '保存或测试连接失败，请检查地址后重试';
      });
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return TreazureBottomSheetShell(
      containerKey: const Key('mine_server_sheet'),
      padding: EdgeInsets.fromLTRB(
        16,
        10,
        16,
        14 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('同步服务器', style: t.headlineMd),
          const SizedBox(height: 6),
          Text('修改同步服务地址并测试实时连通性。', style: t.bodySm),
          const SizedBox(height: 12),
          TextField(
            key: const Key('mine_server_url_field'),
            controller: _serverCtrl,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: '同步服务地址',
              hintText: '输入 http:// 或 https:// 地址',
            ),
          ),
          if (_feedback != null) ...[
            const SizedBox(height: 8),
            Text(
              _feedback!,
              style: t.bodySm.copyWith(
                color: _ok == true
                    ? (t.isDark ? t.mint : t.mintInk)
                    : t.coralInk,
              ),
            ),
          ],
          const SizedBox(height: 12),
          TactileButton(
            key: const Key('mine_test_server_button'),
            label: _testing ? '正在测试连接…' : '保存并测试连接',
            variant: TactileButtonVariant.butter,
            expanded: true,
            onPressed: _testing ? null : _saveAndTest,
          ),
        ],
      ),
    );
  }
}

class _IdentityHeaderBar extends StatelessWidget {
  const _IdentityHeaderBar({required this.controller, required this.onTap});

  final TreazureController controller;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final isGuest = controller.isGuest;
    return InkWell(
      key: const Key('mine_identity_header'),
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            if (isGuest)
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: t.surface,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: t.ink,
                    width: TreazureTheme.strokeHairline,
                  ),
                ),
                child: Icon(
                  Icons.person_outline_rounded,
                  color: t.ink,
                  size: 22,
                ),
              )
            else
              Container(
                width: 40,
                height: 40,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: t.softMint,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: t.ink,
                    width: TreazureTheme.strokeHairline,
                  ),
                ),
                child: const LuoIllustration(
                  asset: LuoAsset.luoXiaoheiAvatarSync,
                  width: 32,
                  height: 32,
                ),
              ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                isGuest ? '未登录' : controller.currentDisplayName,
                style: t.headlineSm,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            DecoratedBox(
              decoration: BoxDecoration(
                color: t.butter,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                child: Text(
                  isGuest ? '本地账户' : '云账户',
                  style: t.labelSm.copyWith(color: t.onAccentInk),
                ),
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.chevron_right_rounded, color: t.inkSoft, size: 18),
          ],
        ),
      ),
    );
  }
}

class _LoggedInProfileActions extends StatelessWidget {
  const _LoggedInProfileActions({
    required this.controller,
    required this.readOnly,
  });

  final TreazureController controller;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final c = controller;
    void open(Widget page) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _MineActionGroup(
          title: '账本与共享',
          children: [
            _MineActionRow(
              key: const Key('mine_books_row'),
              label: '账本管理',
              trailingText: '${c.books.length}个',
              onTap: () => open(BooksManagementPage(controller: c)),
            ),
            _MineActionRow(
              key: const Key('mine_categories_row'),
              label: '分类管理',
              trailingText: '${c.activeCategories.length}个',
              onTap: () => open(CategoriesPage(controller: c)),
            ),
            _MineActionRow(
              key: const Key('mine_members_row'),
              label: '成员与共享',
              trailingText: '${c.activeBookEntry?.memberCount ?? 1}人',
              onTap: () => open(BookMembersPage(controller: c)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _MineActionGroup(
          title: '备份与同步',
          children: [
            if (!readOnly)
              _MineActionRow(
                key: const Key('sync_center_snapshots_tile'),
                label: '备份与恢复',
                onTap: () => open(SnapshotsPage(controller: c)),
              ),
            _MineActionRow(
              key: const Key('mine_export_row'),
              label: '账单导出',
              onTap: () => _openExportSheet(context, c),
            ),
            _MineActionRow(
              key: const Key('mine_server_row'),
              label: '同步服务器',
              onTap: () => _openServerSheet(context, c),
            ),
            if (!readOnly)
              _MineActionRow(
                key: const Key('sync_center_reset_card'),
                label: '校准与重置本机同步',
                onTap: () => open(SyncResetPage(controller: c)),
              ),
            _MineActionRow(
              key: const Key('mine_export_logs_row'),
              label: '导出同步日志',
              onTap: () => _exportSyncLogs(context, c),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _MineActionGroup(
          title: '隐私与账号',
          children: [
            _MineActionRow(
              key: const Key('mine_theme_row'),
              label: '手账外观主题',
              trailingText: _themeModeLabel(c.themeMode),
              onTap: () => _openThemeSheet(context, c),
            ),
            _MineSwitchRow(
              key: const Key('mine_privacy_row'),
              switchKey: const Key('mine_privacy_switch'),
              label: '默认隐藏金额',
              value: c.privacyMasked,
              onChanged: (_) => c.togglePrivacyMasked(),
            ),
            _MineActionRow(
              key: const Key('mine_logout_row'),
              label: '退出账号',
              labelColor: t.coralInk,
              onTap: () => _confirmAndLogout(context, c),
            ),
          ],
        ),
      ],
    );
  }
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
        _MineActionGroup(
          title: '账本与共享',
          children: [
            _MineActionRow(
              label: '账本管理',
              trailingText: '${c.books.length}个',
              onTap: () => open(BooksManagementPage(controller: c)),
            ),
            _MineActionRow(
              label: '分类管理',
              trailingText: '${c.activeCategories.length}个',
              onTap: () => open(CategoriesPage(controller: c)),
            ),
            _MineActionRow(
              label: '成员与共享（需登录）',
              onTap: () => open(AuthPage(controller: c)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _MineActionGroup(
          title: '备份与同步',
          children: [
            _MineActionRow(
              label: '云端备份与恢复（需登录）',
              onTap: () => open(AuthPage(controller: c)),
            ),
            _MineActionRow(
              key: const Key('mine_export_row'),
              label: '账单导出',
              onTap: () => _openExportSheet(context, c),
            ),
            _MineActionRow(
              label: '同步服务器',
              onTap: () =>
                  open(AuthPage(controller: c, initialExpandServer: true)),
            ),
            _MineActionRow(
              label: '登录后管理同步',
              onTap: () => open(AuthPage(controller: c)),
            ),
            _MineActionRow(
              label: '查看连接状态',
              onTap: () => open(SyncCenterPage(controller: c)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _MineActionGroup(
          title: '隐私与账号',
          children: [
            _MineActionRow(
              key: const Key('mine_theme_row'),
              label: '手账外观主题',
              trailingText: _themeModeLabel(c.themeMode),
              onTap: () => _openThemeSheet(context, c),
            ),
            _MineActionRow(
              key: const Key('mine_settings_button'),
              label: '默认隐藏金额',
              trailingText: c.privacyMasked ? '已开启' : '未开启',
              onTap: () => open(SettingsPage(controller: c)),
            ),
            _MineActionRow(
              label: '登录 / 注册',
              onTap: () => open(AuthPage(controller: c)),
            ),
          ],
        ),
      ],
    );
  }
}

class _MineActionGroup extends StatelessWidget {
  const _MineActionGroup({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: t.labelSm.copyWith(color: t.inkSoft)),
        const SizedBox(height: 6),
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

class _MineActionRow extends StatelessWidget {
  const _MineActionRow({
    super.key,
    required this.label,
    required this.onTap,
    this.trailingText,
    this.labelColor,
  });

  final String label;
  final VoidCallback onTap;
  final String? trailingText;
  final Color? labelColor;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 42),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: t.controlLabel.copyWith(color: labelColor ?? t.ink),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (trailingText != null) ...[
              const SizedBox(width: 8),
              Text(trailingText!, style: t.bodySm),
            ],
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 16, color: t.inkSoft),
          ],
        ),
      ),
    );
  }
}

class _MineSwitchRow extends StatelessWidget {
  const _MineSwitchRow({
    super.key,
    required this.switchKey,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final Key switchKey;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return InkWell(
      onTap: () => onChanged(!value),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: t.controlLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Switch(key: switchKey, value: value, onChanged: onChanged),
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
  final mintText = t.isDark ? t.mint : t.mintInk;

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
      headlineColor: mintText,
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
      headlineColor: mintText,
      dotColor: t.mintDeep,
    );
  }
  return _SyncCardStatusInfo(
    headline: '✓ 云端已同步',
    headlineColor: mintText,
    dotColor: t.mintDeep,
  );
}

class _SpaceMetricsBar extends StatelessWidget {
  const _SpaceMetricsBar({
    required this.readOnly,
    required this.pendingCount,
    required this.conflictCount,
    required this.rejectedCount,
    required this.onTapPending,
    required this.onTapConflicts,
    required this.onTapRejected,
  });

  final bool readOnly;
  final int pendingCount;
  final int conflictCount;
  final int rejectedCount;
  final VoidCallback onTapPending;
  final VoidCallback onTapConflicts;
  final VoidCallback onTapRejected;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
      decoration: BoxDecoration(
        color: readOnly ? t.surface : t.butter,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: readOnly ? t.readOnlyInk : t.ink, width: 1.5),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: IntrinsicHeight(
          child: Row(
            children: [
              _SpaceMetric(
                itemKey: const Key('mine_metric_pending'),
                label: '待上传',
                value: '$pendingCount',
                ink: readOnly ? t.readOnlyInk : t.onAccentInk,
                onTap: onTapPending,
              ),
              VerticalDivider(
                width: 8,
                thickness: 1,
                color: readOnly ? t.divider : t.ink.withValues(alpha: 0.16),
              ),
              _SpaceMetric(
                itemKey: const Key('mine_metric_conflicts'),
                label: '待确认冲突',
                value: '$conflictCount',
                ink: readOnly
                    ? t.readOnlyInk
                    : (conflictCount > 0 ? t.coralInk : t.onAccentInk),
                onTap: onTapConflicts,
              ),
              VerticalDivider(
                width: 8,
                thickness: 1,
                color: readOnly ? t.divider : t.ink.withValues(alpha: 0.16),
              ),
              _SpaceMetric(
                itemKey: const Key('mine_metric_rejected'),
                label: '无法同步',
                value: '$rejectedCount',
                ink: readOnly
                    ? t.readOnlyInk
                    : (rejectedCount > 0 ? t.coralInk : t.onAccentInk),
                onTap: onTapRejected,
              ),
            ],
          ),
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

class _SpaceMetric extends StatelessWidget {
  const _SpaceMetric({
    required this.itemKey,
    required this.label,
    required this.value,
    required this.ink,
    required this.onTap,
  });

  final Key itemKey;
  final String label;
  final String value;
  final Color ink;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Expanded(
      child: InkWell(
        key: itemKey,
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.labelSm.copyWith(color: ink.withValues(alpha: 0.8)),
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
        ),
      ),
    );
  }
}
