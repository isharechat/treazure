/// 重置本机同步页（v1-20）：双模式与强二次确认。
///
/// 硬规则：
/// - 零技术术语：绝不出现 `Soft/Hard Reset`、`Epoch`、`游标`、`熔断` 等词；
/// - 只作用当前账本、只读副本严格隐藏本页入口；
/// - 清空二次确认同时统计未上传账单数 + 待确认冲突数，并提供 JSON/CSV（含冲突两版）导出与近 7 天同步日志导出。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../domain/sync/app_terminology.dart';
import '../../domain/sync/sync_api.dart';
import '../theme/treazure_theme.dart';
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
      if (mounted) Navigator.of(context).pop();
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
      if (mounted) Navigator.of(context).pop();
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
    if (c.isReadOnlyBook) {
      return Scaffold(
        appBar: AppBar(title: const Text('校准与重置')),
        body: const Center(child: Text('只读副本已停止同步，不提供重置功能')),
      );
    }

    final bookName = c.currentBook?.name ?? '当前账本';
    final bd = _breakdown;

    return Scaffold(
      appBar: AppBar(title: Text('校准与重置 · $bookName')),
      body: ListView(
        padding: const EdgeInsets.all(TreazureTheme.spaceMd),
        children: [
          if (_error != null)
            StickyBanner(
              title: _error!,
              accentColor: t.coralSoft,
              icon: Icons.error_outline,
            ),
          StickyBanner(
            title: '仅作用于本机「$bookName」',
            subtitle: '不会影响你在其他账本中的数据，也不会改动云端已经同步的记录。',
            accentColor: t.surfaceSunken,
            icon: Icons.info_outline,
          ),
          if (bd != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                '当前本机统计：${bd.totalDirtyRows} 笔未上传改动 · ${bd.openConflicts} 笔待确认冲突',
                style: t.labelMd,
              ),
            ),

          // 模式 A：安全校准（不丢数据）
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
                      child: Text('校准本机同步进度（不丢未上传数据）', style: t.headlineSm),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '完整保留未上传账单和待确认冲突，先尝试上传再从云端拉取校准。适合长时间未同步或进度偶发对不上的情况。',
                  style: t.bodySm,
                ),
                const SizedBox(height: 12),
                TactileButton(
                  key: const Key('reset_safe_calibration_button'),
                  label: _running ? '校准中…' : '开始安全校准（不丢数据）',
                  expanded: true,
                  onPressed: _running ? null : _runSafeCalibration,
                ),
              ],
            ),
          ),
          const SizedBox(height: TreazureTheme.spaceSm),

          // 模式 B：清空本机缓存并完全重拉云端
          TactileCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('清空本机缓存并完全重拉云端', style: t.headlineSm),
                const SizedBox(height: 6),
                Text(
                  '把当前账本恢复为云端最新完整数据。执行前会统计本机未上传账单和待确认冲突，并可先导出备份。',
                  style: t.bodySm,
                ),
                const SizedBox(height: 12),
                TactileButton(
                  key: const Key('reset_hard_clear_button'),
                  label: '清空并完全重拉云端',
                  variant: TactileButtonVariant.danger,
                  expanded: true,
                  onPressed: _running ? null : _runClearAndResync,
                ),
              ],
            ),
          ),
          const SizedBox(height: TreazureTheme.spaceSm),

          // 备份与近 7 天同步诊断日志导出
          TactileCard(
            sunken: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('数据导出与近 7 天同步日志', style: t.headlineSm),
                const SizedBox(height: 6),
                Text(
                  '随时可导出本机未同步账单与冲突对比包，或导出近 7 天同步运行日志用于核查。',
                  style: t.bodySm,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    TactileButton(
                      label: '导出 JSON 备份',
                      compact: true,
                      variant: TactileButtonVariant.secondary,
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
                    TactileButton(
                      label: '导出 CSV 表格',
                      compact: true,
                      variant: TactileButtonVariant.secondary,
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
                    TactileButton(
                      key: const Key('reset_export_logs_button'),
                      label: '导出近 7 天同步日志',
                      compact: true,
                      variant: TactileButtonVariant.secondary,
                      onPressed: () async {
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
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
