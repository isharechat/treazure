/// 19 校准与重置页（对齐正式原型 390×869，v1-20）：双模式与强二次确认。
///
/// 硬规则：
/// - 零技术术语：绝不出现 `Soft/Hard Reset`、`Epoch`、`游标`、`熔断` 等词；
/// - 只作用当前账本、只读副本严格隐藏重置功能；
/// - 奶油黄异形头图（罗小黑+嘿咻，显示未上传改动与待确认冲突胶囊）+
///   浅绿推荐安全校准卡 + 备份与日志白卡（JSON / CSV / 近 7 天同步日志）+
///   淡红清空重拉危险卡（必须手动强二次确认，绝不默认执行）。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../domain/sync/app_terminology.dart';
import '../../domain/sync/sync_api.dart';
import '../theme/treazure_theme.dart';
import '../widgets/luo_xiaohei_assets.dart';
import '../widgets/tactile_components.dart';

class SyncResetPage extends StatefulWidget {
  const SyncResetPage({super.key, required this.controller});

  final TreazureController controller;

  @override
  State<SyncResetPage> createState() => _SyncResetPageState();
}

class _SyncResetPageState extends State<SyncResetPage> {
  LocalUnsyncedBreakdown? _breakdown;
  String? _error;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final bd = await widget.controller.inspectUnsyncedBreakdown();
    if (mounted) setState(() => _breakdown = bd);
  }

  Future<void> _runSafeCalibration() async {
    setState(() {
      _running = true;
      _error = null;
    });
    try {
      await widget.controller.softResetCurrentBook();
      await _load();
      if (mounted) Navigator.of(context).maybePop();
    } on SyncApiException catch (e) {
      if (mounted) {
        setState(() => _error = humanizeApiError(e.code, e.message));
      }
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  Future<void> _runClearAndResync() async {
    final bd = _breakdown ?? await widget.controller.inspectUnsyncedBreakdown();
    if (!mounted) return;
    final confirmed = await showCriticalConfirmDialog(
      context,
      title: '确认清空本机未上传修改？',
      confirmLabel: '确认清空并重拉',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '本机还有 ${bd.totalDirtyRows} 笔未上传账单 和 ${bd.openConflicts} 笔待确认的冲突。',
          ),
          const SizedBox(height: 8),
          const Text(
            '继续执行将永久清除本机未上传记录与本地待确认版本；云端已同步账单与冲突工单本身不受影响。',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              TactileButton(
                label: '先导出 JSON 备份',
                compact: true,
                variant: TactileButtonVariant.secondary,
                onPressed: () async {
                  final json = await widget.controller.exportRescueJson();
                  if (mounted) {
                    await showExportPreviewSheet(
                      context,
                      title: 'JSON 备份（含冲突两版）',
                      subtitle: '包含未上传账单与待确认冲突两版快照',
                      content: json,
                    );
                  }
                },
              ),
              TactileButton(
                label: '先导出 CSV 备份',
                compact: true,
                variant: TactileButtonVariant.secondary,
                onPressed: () async {
                  final csv = await widget.controller.exportBookCsv();
                  if (mounted) {
                    await showExportPreviewSheet(
                      context,
                      title: 'CSV 备份（含冲突两版）',
                      subtitle: '可用表格软件直接打开',
                      content: csv,
                    );
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
    if (!confirmed) return;

    setState(() {
      _running = true;
      _error = null;
    });
    try {
      await widget.controller.hardResetCurrentBook();
      await _load();
      if (mounted) Navigator.of(context).maybePop();
    } on SyncApiException catch (e) {
      if (mounted) {
        setState(() => _error = humanizeApiError(e.code, e.message));
      }
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;
    final heroButterBg = t.isDark ? t.surface : const Color(0xFFFBF0B2);
    final softMintBg = t.isDark ? t.surface : const Color(0xFFE3F4DF);

    if (c.isReadOnlyBook) {
      return Scaffold(
        backgroundColor: t.canvas,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(context, t),
                const Spacer(),
                TactileCard(
                  radius: TreazureTheme.radiusXl,
                  readOnly: true,
                  child: Text(
                    '只读副本已停止同步，不提供重置功能',
                    style: t.bodyMd.copyWith(color: t.readOnlyInk),
                    textAlign: TextAlign.center,
                  ),
                ),
                const Spacer(),
              ],
            ),
          ),
        ),
      );
    }

    final bookName = c.currentBook?.name ?? '当前账本';
    final bd = _breakdown;
    final dirtyCount = bd?.totalDirtyRows ?? 0;
    final conflictCount = bd?.openConflicts ?? c.openConflicts.length;

    return Scaffold(
      backgroundColor: t.canvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            _buildHeader(context, t),
            const SizedBox(height: 10),

            if (_error != null)
              StickyBanner(
                title: _error!,
                accentColor: t.coralSoft,
                icon: Icons.error_outline,
              ),

            // 奶油黄异形头图（罗小黑 + 嘿咻）
            NotchedMascotHeroCard(
              backgroundColor: heroButterBg,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 92),
                    child: Text(
                      '仅限本机的「$bookName」',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.headlineSm,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '其他账本和云端已同步记录不受影响。',
                    style: t.bodySm.copyWith(color: t.inkSoft),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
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
                          '$dirtyCount 笔未上传改动',
                          style: t.labelSm,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: t.coralSoft,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: t.coralInk,
                            width: TreazureTheme.strokeHairline,
                          ),
                        ),
                        child: Text(
                          '$conflictCount 笔待确认冲突',
                          style: t.labelSm.copyWith(color: t.coralInk),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 1. 浅绿安全校准卡（推荐）
            TactileCard(
              radius: TreazureTheme.radiusXl,
              backgroundColor: softMintBg,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        size: 20,
                        color: t.mintInk,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('校准本机同步进度', style: t.headlineSm),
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
                          style: t.labelSm.copyWith(color: t.onAccentInk),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '保留未上传账单和待确认冲突，先尝试上传，再从云端拉取最新数据。',
                    style: t.bodySm,
                  ),
                  const SizedBox(height: 14),
                  TactileButton(
                    key: const Key('reset_safe_calibration_button'),
                    label: _running ? '校准中…' : '开始安全校准',
                    icon: Icons.sync_rounded,
                    expanded: true,
                    onPressed: _running || c.isGuest
                        ? null
                        : _runSafeCalibration,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // 2. 备份与日志卡片
            Text('备份与日志', style: t.labelLg),
            const SizedBox(height: 8),
            TactileCard(
              radius: TreazureTheme.radiusXl,
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('备份含未上传账单和冲突双方的版本。', style: t.bodySm),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TactileButton(
                                key: const Key('reset_export_json_button'),
                                label: '导出 JSON',
                                icon: Icons.data_object_rounded,
                                compact: true,
                                variant: TactileButtonVariant.secondary,
                                expanded: true,
                                onPressed: () async {
                                  final json = await c.exportRescueJson();
                                  if (context.mounted) {
                                    await showExportPreviewSheet(
                                      context,
                                      title: '导出账本 JSON 备份',
                                      subtitle: '含本机未上传记录与待确认冲突两版',
                                      content: json,
                                    );
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TactileButton(
                                key: const Key('reset_export_csv_button'),
                                label: '导出 CSV',
                                icon: Icons.table_chart_outlined,
                                compact: true,
                                variant: TactileButtonVariant.secondary,
                                expanded: true,
                                onPressed: () async {
                                  final csv = await c.exportBookCsv();
                                  if (context.mounted) {
                                    await showExportPreviewSheet(
                                      context,
                                      title: '导出账本 CSV',
                                      subtitle: '包含正常流水与冲突双方版本',
                                      content: csv,
                                    );
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: t.divider),
                  InkWell(
                    key: const Key('reset_export_logs_button'),
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(TreazureTheme.radiusXl),
                    ),
                    onTap: () async {
                      final logs = await c.exportSyncLogs();
                      if (context.mounted) {
                        await showExportPreviewSheet(
                          context,
                          title: '近 7 天同步日志',
                          subtitle: '仅存本机，可用于问题定位',
                          content: logs,
                        );
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.description_outlined,
                            size: 19,
                            color: t.ink,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text('导出近 7 天同步日志', style: t.labelMd),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                            color: t.inkSoft,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 3. 淡红危险重置卡片（必须手动二次确认）
            TactileCard(
              radius: TreazureTheme.radiusXl,
              backgroundColor: t.coralSoft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 20,
                        color: t.coralInk,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '清空本机缓存并重新下载',
                          style: t.headlineSm.copyWith(color: t.coralInk),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '本机未上传的记录与待确认版本将永久清除。建议先导出备份，下一步需再次确认。',
                    style: t.bodySm,
                  ),
                  const SizedBox(height: 14),
                  TactileButton(
                    key: const Key('reset_hard_clear_button'),
                    label: '清空并重拉云端账本',
                    variant: TactileButtonVariant.secondary,
                    expanded: true,
                    onPressed: _running || c.isGuest
                        ? null
                        : _runClearAndResync,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, TreazureTheme t) {
    return Row(
      children: [
        Tooltip(
          message: 'Back',
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => Navigator.of(context).maybePop(),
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
              child: Icon(Icons.arrow_back_rounded, size: 20, color: t.ink),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text('校准与重置', style: t.headlineMd)),
      ],
    );
  }
}
