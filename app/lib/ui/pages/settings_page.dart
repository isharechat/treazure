/// 09 设置页（对齐正式原型 390×869）：顶栏主题切换胶囊 + 记账与隐私 / 同步与数据 /
/// 账号与关于三组圆角方图标卡片 + 底部退出账号强确认。
///
/// 硬规则：
/// - 所有开关与配置均通过 `TreazureController` 真实持久化；
/// - 严格遵守零技术术语原则；
/// - 只读副本与游客模式隐藏「校准与重置本机同步」入口；
/// - 退出登录等关键操作走强确认弹窗。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';
import '../widgets/luo_xiaohei_assets.dart';
import '../widgets/tactile_components.dart';
import 'auth_page.dart';
import 'books_management_page.dart';
import 'sync_reset_page.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.controller});

  final TreazureController controller;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController _serverCtrl;
  bool _testingServer = false;
  String? _serverFeedback;
  bool? _serverOk;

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

  String _themePillLabel(ThemeMode mode) => switch (mode) {
    ThemeMode.light => '暖白手账',
    ThemeMode.dark => '夜手账',
    ThemeMode.system => '跟随系统',
  };

  Future<void> _openThemeSheet(BuildContext context) async {
    final c = widget.controller;
    await showTreazureModalSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => ListenableBuilder(
        listenable: c,
        builder: (ctx, _) {
          final t = TreazureTheme.of(ctx);
          return SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: TactileCard(
                radius: TreazureTheme.radiusXl,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('手账外观主题', style: t.headlineMd),
                    const SizedBox(height: 6),
                    Text('可随时切换暖白、夜手账或跟随系统外观。', style: t.bodySm),
                    const SizedBox(height: 12),
                    TreazureSlidingSegment<ThemeMode>(
                      key: const Key('settings_theme_segment'),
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
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openServerSheet(BuildContext context) async {
    _serverCtrl.text = widget.controller.apiBaseUrl;
    await showTreazureModalSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final t = TreazureTheme.of(ctx);
          return SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                16 + MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: TactileCard(
                radius: TreazureTheme.radiusXl,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('服务器地址配置', style: t.headlineMd),
                    const SizedBox(height: 6),
                    Text('修改同步服务地址并测试实时连通性。', style: t.bodySm),
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('settings_server_url_field'),
                      controller: _serverCtrl,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: '同步服务地址',
                        hintText: '输入 http:// 或 https:// 地址',
                      ),
                    ),
                    if (_serverFeedback != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _serverFeedback!,
                        style: t.bodySm.copyWith(
                          color: _serverOk == true ? t.mintInk : t.coralInk,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TactileButton(
                      key: const Key('settings_test_server_button'),
                      label: _testingServer ? '正在测试连接…' : '保存并测试连接',
                      variant: TactileButtonVariant.butter,
                      expanded: true,
                      onPressed: _testingServer
                          ? null
                          : () async {
                              await _saveAndTestServer();
                              if (ctx.mounted) setSheetState(() {});
                            },
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _saveAndTestServer() async {
    final raw = _serverCtrl.text.trim();
    final parsed = Uri.tryParse(raw);
    if (raw.isEmpty ||
        parsed == null ||
        !(parsed.isScheme('http') || parsed.isScheme('https')) ||
        parsed.host.isEmpty) {
      setState(() {
        _serverOk = false;
        _serverFeedback = '请输入包含有效协议与主机的服务器地址';
      });
      return;
    }
    setState(() {
      _testingServer = true;
      _serverFeedback = null;
    });
    try {
      await widget.controller.setApiBaseUrl(raw);
      final ok = await widget.controller.testServerConnection(raw);
      if (!mounted) return;
      setState(() {
        _serverOk = ok;
        _serverFeedback = ok ? '服务器连接正常，已保存地址' : '已保存地址，但当前暂时无法连接服务器';
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _serverOk = false;
        _serverFeedback = '保存或测试失败：$e';
      });
    } finally {
      if (mounted) setState(() => _testingServer = false);
    }
  }

  Future<void> _openAboutDialog(BuildContext context) async {
    // F13：关于弹窗改用统一 TactileCard 风格强确认壳。
    await showCriticalConfirmDialog(
      context,
      title: '关于 Treazure',
      body: const Text(
        '暖白手账 · 多人协作记账。\n离线优先本地持久化，支持多币种独立统计、多人共享账本、云端备份与冲突安全合并。',
      ),
      confirmLabel: '知道了',
      cancelLabel: '关闭',
      dangerous: false,
    );
  }

  /// F13：导出备份提供 CSV / JSON 双格式选择，全部包裹异常兜底。
  Future<void> _openExportSheet(BuildContext context) async {
    final c = widget.controller;
    Future<void> exportAs({required bool asCsv}) async {
      try {
        if (asCsv) {
          final csv = await c.exportBookCsv();
          if (context.mounted) {
            await showExportPreviewSheet(
              context,
              title: '导出账本数据（CSV）',
              subtitle: '已生成当前账本完整备份，含待确认冲突双版本',
              content: csv,
            );
          }
        } else {
          final json = await c.exportRescueJson();
          if (context.mounted) {
            await showExportPreviewSheet(
              context,
              title: '导出账本数据（JSON 救援备份）',
              subtitle: '用于跨设备迁移或救援恢复的完整快照',
              content: json,
            );
          }
        }
      } on Object {
        if (context.mounted) showTreazureToast(context, '导出失败，请稍后重试');
      }
    }

    await showTreazureModalSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        final t = TreazureTheme.of(ctx);
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: TactileCard(
              radius: TreazureTheme.radiusXl,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('导出数据备份', style: t.headlineMd),
                  const SizedBox(height: 6),
                  Text('选择一种格式导出当前账本数据，均保存在本机。', style: t.bodySm),
                  const SizedBox(height: 14),
                  TactileButton(
                    key: const Key('settings_export_csv_button'),
                    label: '导出 CSV 备份',
                    icon: Icons.table_chart_outlined,
                    expanded: true,
                    onPressed: () async {
                      Navigator.of(ctx).pop();
                      await exportAs(asCsv: true);
                    },
                  ),
                  const SizedBox(height: 10),
                  TactileButton(
                    key: const Key('settings_export_json_button'),
                    label: '导出 JSON 救援备份',
                    icon: Icons.data_object_rounded,
                    variant: TactileButtonVariant.secondary,
                    expanded: true,
                    onPressed: () async {
                      Navigator.of(ctx).pop();
                      await exportAs(asCsv: false);
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;

    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final readOnly = c.isReadOnlyBook;
        final bookName =
            c.currentBook?.name ?? c.activeBookEntry?.displayName ?? '未选账本';
        final bookCurrency = c.currentBook?.currency ?? 'CNY';
        final activeRole = c.currentSyncState?.role ?? c.activeBookEntry?.role;
        final roleLabel = c.isGuest
            ? '游客'
            : (readOnly
                  ? '只读副本'
                  : (activeRole != null && c.isOwner ? '所有者' : '成员'));

        return Scaffold(
          backgroundColor: t.canvas,
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                // 顶部导航栏：返回方钮 + 设置标题 + 右侧薄荷绿主题胶囊
                Row(
                  children: [
                    const TreazureBackButton(),
                    const SizedBox(width: 12),
                    Expanded(child: Text('设置', style: t.headlineMd)),
                    GestureDetector(
                      key: const Key('settings_theme_pill'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _openThemeSheet(context),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: t.mint,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: t.ink,
                            width: TreazureTheme.strokeRegular,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const LuoIllustration(
                              asset: LuoAsset.heixiuMiniBadge,
                              width: 18,
                              height: 18,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _themePillLabel(c.themeMode),
                              style: t.labelMd.copyWith(color: t.onAccentInk),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // 1. 记账与隐私
                Text('记账与隐私', style: t.labelLg),
                const SizedBox(height: 8),
                TactileCard(
                  radius: TreazureTheme.radiusXl,
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _SettingsItemRow(
                        icon: Icons.menu_book_outlined,
                        iconBg: t.butterLight,
                        title: '默认账本与币种',
                        subtitle: '$bookName · $bookCurrency（按币种独立统计）',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => BooksManagementPage(controller: c),
                          ),
                        ),
                      ),
                      Divider(height: 1, thickness: 1.2, color: t.divider),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            _SettingsSquareIcon(
                              icon: Icons.visibility_off_outlined,
                              bg: t.lavenderSoft,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('默认隐藏金额', style: t.labelLg),
                                  const SizedBox(height: 2),
                                  Text(
                                    '打开明细与资产页时显示 ****',
                                    style: t.bodySm,
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              key: const Key('settings_privacy_switch'),
                              value: c.privacyMasked,
                              onChanged: (_) => c.togglePrivacyMasked(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 2. 同步与数据
                Text('同步与数据', style: t.labelLg),
                const SizedBox(height: 8),
                TactileCard(
                  radius: TreazureTheme.radiusXl,
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _SettingsItemRow(
                        icon: Icons.dns_outlined,
                        iconBg: t.mint.withValues(alpha: 0.35),
                        title: '服务器地址配置',
                        subtitle: c.apiBaseUrl,
                        trailingBadge: _serverOk == null
                            ? null
                            : StatusPill(
                                label: _serverOk! ? '已连通' : '未连通',
                                accentColor: _serverOk! ? t.mint : t.coralSoft,
                              ),
                        onTap: () => _openServerSheet(context),
                      ),
                      if (!readOnly && !c.isGuest) ...[
                        Divider(height: 1, thickness: 1.2, color: t.divider),
                        _SettingsItemRow(
                          key: const Key('settings_reset_sync_tile'),
                          icon: Icons.tune_rounded,
                          iconBg: t.butterLight,
                          title: '校准与重置本机同步',
                          subtitle: '校准或清空重拉，重拉前可先导出备份',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => SyncResetPage(controller: c),
                            ),
                          ),
                        ),
                      ],
                      Divider(height: 1, thickness: 1.2, color: t.divider),
                      _SettingsItemRow(
                        key: const Key('settings_export_csv_tile'),
                        icon: Icons.download_outlined,
                        iconBg: t.teal.withValues(alpha: 0.35),
                        title: '导出数据备份（CSV / JSON）',
                        subtitle: '含当前账本流水与待确认冲突的两个版本',
                        onTap: () => _openExportSheet(context),
                      ),
                      Divider(height: 1, thickness: 1.2, color: t.divider),
                      _SettingsItemRow(
                        key: const Key('settings_export_logs_tile'),
                        icon: Icons.article_outlined,
                        iconBg: t.surfaceSunken,
                        title: '导出近 7 天同步日志',
                        subtitle: '用于排查同步问题，不含账号与密码',
                        onTap: () async {
                          try {
                            final logs = await c.exportSyncLogs();
                            if (context.mounted) {
                              await showExportPreviewSheet(
                                context,
                                title: '近 7 天同步日志',
                                subtitle: '仅保存在本机，不会自动上传',
                                content: logs,
                              );
                            }
                          } on Object {
                            if (context.mounted) {
                              showTreazureToast(context, '导出失败，请稍后重试');
                            }
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 3. 账号与关于
                Text('账号与关于', style: t.labelLg),
                const SizedBox(height: 8),
                TactileCard(
                  radius: TreazureTheme.radiusXl,
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _SettingsItemRow(
                        icon: Icons.person_outline_rounded,
                        iconBg: t.mint,
                        title: c.isGuest
                            ? '当前为本机游客模式'
                            : '当前账号 · ${c.currentDisplayName}',
                        subtitle: c.isGuest
                            ? '登录后即可开启多端同步与多人共享账本'
                            : '@${c.authSession!.username}',
                        trailingBadge: StatusPill(
                          label: roleLabel,
                          accentColor: t.butter,
                        ),
                        showChevron: c.isGuest,
                        onTap: c.isGuest
                            ? () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => AuthPage(controller: c),
                                ),
                              )
                            : null,
                      ),
                      Divider(height: 1, thickness: 1.2, color: t.divider),
                      _SettingsItemRow(
                        customIcon: Container(
                          width: 38,
                          height: 38,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: t.butterLight,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: t.ink, width: 1.8),
                          ),
                          child: const LuoIllustration(
                            asset: LuoAsset.luoXiaoheiSit,
                            width: 26,
                            height: 26,
                          ),
                        ),
                        title: '关于 Treazure',
                        subtitle: '${_themePillLabel(c.themeMode)} · 多人协作记账',
                        onTap: () => _openAboutDialog(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // 4. 底部账号操作按钮
                if (c.isGuest)
                  TactileButton(
                    label: '登录或注册云端账号',
                    expanded: true,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => AuthPage(controller: c),
                      ),
                    ),
                  )
                else ...[
                  TactileButton(
                    key: const Key('settings_logout_button'),
                    label: '退出当前账号',
                    variant: TactileButtonVariant.danger,
                    expanded: true,
                    onPressed: () async {
                      final ok = await showCriticalConfirmDialog(
                        context,
                        title: '退出当前账号？',
                        confirmLabel: '确认退出',
                        body: const Text(
                          '退出后本机账本文件仍会安全保留，随时重新登录即可恢复同步。',
                        ),
                      );
                      if (!ok) return;
                      try {
                        await c.logout();
                      } on Object {
                        if (context.mounted) {
                          showTreazureToast(context, '退出失败，请稍后重试');
                        }
                        return;
                      }
                      if (!context.mounted) return;
                      showTreazureToast(context, '已退出当前账号');
                      // F13：退出后返回「我的」页，此时自动切换为未登录态，
                      // 避免停留在已失效的登录态设置页。
                      if (Navigator.of(context).canPop()) {
                        Navigator.of(context).pop();
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '退出后账本仍保留在本机，重新登录即可恢复同步。',
                    style: t.labelSm.copyWith(color: t.inkSoft),
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SettingsSquareIcon extends StatelessWidget {
  const _SettingsSquareIcon({required this.icon, required this.bg});

  final IconData icon;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    // F13：深色模式下 sink 底与半透明底上的深色墨色图标不可见，
    // 此时改用 t.ink 保证高对比度。
    final needsHighContrast = bg == t.surfaceSunken || bg.a < 1.0;
    final resolved = needsHighContrast && t.isDark ? t.ink : t.onAccentInk;
    return Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.ink, width: 1.8),
      ),
      child: Icon(icon, size: 19, color: resolved),
    );
  }
}

class _SettingsItemRow extends StatelessWidget {
  const _SettingsItemRow({
    super.key,
    this.icon,
    this.iconBg,
    this.customIcon,
    required this.title,
    required this.subtitle,
    this.trailingBadge,
    this.showChevron = true,
    this.onTap,
  });

  final IconData? icon;
  final Color? iconBg;
  final Widget? customIcon;
  final String title;
  final String subtitle;
  final Widget? trailingBadge;
  final bool showChevron;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            customIcon ??
                _SettingsSquareIcon(
                  icon: icon ?? Icons.circle_outlined,
                  bg: iconBg ?? t.surfaceSunken,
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
            if (trailingBadge != null) ...[
              const SizedBox(width: 8),
              trailingBadge!,
            ],
            if (showChevron && onTap != null) ...[
              const SizedBox(width: 6),
              Icon(Icons.chevron_right_rounded, size: 20, color: t.inkSoft),
            ],
          ],
        ),
      ),
    );
  }
}
