/// 同步状态与数据管理中心（v1-06 / v1-13 / v1-15 / v1-21）。
///
/// 硬规则：只读副本严格隐藏「校准与重置」及同步控制入口。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/money.dart';
import '../../domain/sync/pause_reason.dart';
import '../theme/treazure_theme.dart';
import '../widgets/tactile_components.dart';
import '../widgets/yaya_illustrations.dart';
import 'auth_page.dart';
import 'book_members_page.dart';
import 'books_management_page.dart';
import 'conflicts_page.dart';
import 'epoch_align_wizard_page.dart';
import 'rejected_rows_page.dart';
import 'snapshots_page.dart';
import 'sync_reset_page.dart';

class SyncCenterPage extends StatelessWidget {
  const SyncCenterPage({super.key, required this.controller});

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
        final bookName =
            c.currentBook?.name ?? c.activeBookEntry?.displayName ?? '未选账本';
        final pendingCount = c.transactions
            .where((tx) => tx.syncStatus == SyncStatus.pending)
            .length;
        final pause = syncState?.pauseReason;
        final isEpochPaused = pause == PauseReason.epochMismatch;
        final lastSyncText = syncState?.lastSyncAtMs == null
            ? '尚未同步'
            : formatDateTimeShort(syncState!.lastSyncAtMs!);

        return ListView(
          padding: const EdgeInsets.all(TreazureTheme.spaceMd),
          children: [
            // 同步结论深夜卡
            Container(
              padding: const EdgeInsets.all(TreazureTheme.spaceLg),
              decoration: BoxDecoration(
                color: readOnly ? t.readOnlySurface : t.heroNight,
                borderRadius: BorderRadius.circular(TreazureTheme.radiusXl),
                border: Border.all(
                  color: readOnly ? t.readOnlyInk : t.ink,
                  width: TreazureTheme.strokeRegular,
                ),
                boxShadow: readOnly ? const [] : t.hardLg,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SyncSettleSeal(
                        settled:
                            !readOnly && pendingCount == 0 && pause == null,
                        size: 28,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          readOnly
                              ? '只读副本 · 已停止同步'
                              : (c.isGuest
                                    ? '本机离线模式'
                                    : (isEpochPaused
                                          ? '账本已恢复，等待重新连接'
                                          : (pendingCount == 0
                                                ? '云端与本机已完全对齐'
                                                : '还有 $pendingCount 笔等待上传'))),
                          style: t.headlineMd.copyWith(
                            color: readOnly
                                ? t.readOnlyInk
                                : const Color(0xFFFAF9F3),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '当前账本：$bookName · 最近同步：$lastSyncText',
                    style: t.bodySm.copyWith(
                      color: readOnly
                          ? t.readOnlyInk
                          : const Color(0xFFC4B49F),
                    ),
                  ),
                  if (!readOnly && !c.isGuest) ...[
                    const SizedBox(height: 14),
                    TactileButton(
                      key: const Key('sync_center_sync_now_button'),
                      label: isEpochPaused ? '前往重新连接向导' : '立即同步这本账',
                      icon: Icons.sync_rounded,
                      expanded: true,
                      onPressed: () {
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
                  ],
                ],
              ),
            ),
            const SizedBox(height: TreazureTheme.spaceMd),

            // 待处理与异常处理入口
            TactileCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('待处理与恢复', style: t.headlineSm),
                  const SizedBox(height: 10),
                  ListTile(
                    key: const Key('sync_center_conflicts_tile'),
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.compare_arrows_rounded),
                    title: const Text('待确认冲突与合并记录'),
                    subtitle: Text(
                      c.openConflicts.isEmpty
                          ? '当前无待合并冲突'
                          : '${c.openConflicts.length} 笔待合并 · 记录保留 90 天',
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
                      c.totalRejectedCount == 0
                          ? '没有需要修正的记录'
                          : '${c.totalRejectedCount} 条记录等待定位修正',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => RejectedRowsPage(controller: c),
                      ),
                    ),
                  ),
                  if (!readOnly && !c.isGuest) ...[
                    const Divider(height: 1),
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
                ],
              ),
            ),
            const SizedBox(height: TreazureTheme.spaceSm),

            // 只读副本严格隐藏同步设置与重置入口；正常账本显示校准与重置入口
            if (!readOnly && !c.isGuest) ...[
              TactileCard(
                key: const Key('sync_center_reset_card'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ListTile(
                      key: const Key('sync_center_reset_tile'),
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.tune_rounded),
                      title: const Text('校准进度与重置本机同步'),
                      subtitle: const Text('提供安全校准与清空重拉，重拉前支持导出完整备份'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => SyncResetPage(controller: c),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: TreazureTheme.spaceSm),
            ],

            // 账本、成员与账号设置
            TactileCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('账本与账号', style: t.headlineSm),
                  const SizedBox(height: 8),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.menu_book_outlined),
                    title: const Text('切换 / 新建 / 加入账本'),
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
                    leading: const Icon(Icons.group_outlined),
                    title: const Text('成员与共享管理'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => BookMembersPage(controller: c),
                      ),
                    ),
                  ),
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
                      c.isGuest ? '登录或注册云端账号' : '当前账号：${c.currentDisplayName}',
                    ),
                    subtitle: Text(
                      c.isGuest ? '当前为本地游客，登录后可同步并共享账本' : '@${c.authSession!.username}',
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
                                body: const Text('退出后本地数据文件仍会保留在设备中，随时重新登录即可恢复同步。'),
                              );
                              if (ok) await c.logout();
                            },
                            child: const Text('退出登录'),
                          ),
                  ),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Row(
                      children: [
                        Text('外观主题', style: t.labelLg),
                        const Spacer(),
                        SegmentedButton<ThemeMode>(
                          segments: const [
                            ButtonSegment(
                              value: ThemeMode.system,
                              label: Text('跟随系统'),
                            ),
                            ButtonSegment(
                              value: ThemeMode.light,
                              label: Text('暖白'),
                            ),
                            ButtonSegment(
                              value: ThemeMode.dark,
                              label: Text('夜手账'),
                            ),
                          ],
                          selected: {c.themeMode},
                          onSelectionChanged: (s) => c.setThemeMode(s.first),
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
                    const YayaGuardIllustration(
                      scene: YayaScene.calmEmpty,
                      width: 66,
                      height: 50,
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
