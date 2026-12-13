/// 主导航外壳（明细 / 统计 / 记一笔 / 资产 / 同步）与全局/账本级异常状态横幅。
///
/// 覆盖：
/// - `v1-21`：登录过期（AUTH_REQUIRED）、低版本拦截（CLIENT_TOO_OLD）、存储空间不足（STORAGE_FULL）、
///   本地损坏自愈完成卡（SQLITE_CORRUPT）、403 被移出/停共享独立权限卡（绝不混入冲突 UI）
/// - `v1-18`：只读预览横幅
/// - `v1-17`：账本被恢复后三选一重连入口横幅
/// - `v1-15`：只读副本顶部常驻说明条（含离开时间、之后不再同步、不能修改 + 导出引导）
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../domain/sync/app_terminology.dart';
import '../../domain/sync/pause_reason.dart';
import '../theme/treazure_theme.dart';
import '../widgets/tactile_components.dart';
import '../widgets/yaya_illustrations.dart';
import 'accounts_page.dart';
import 'auth_page.dart';
import 'books_management_page.dart';
import 'epoch_align_wizard_page.dart';
import 'ledger_home_page.dart';
import 'snapshots_page.dart';
import 'stats_page.dart';
import 'sync_center_page.dart';
import 'transaction_editor_page.dart';

class MainShellPage extends StatefulWidget {
  const MainShellPage({super.key, required this.controller});

  final TreazureController controller;

  @override
  State<MainShellPage> createState() => _MainShellPageState();
}

class _MainShellPageState extends State<MainShellPage> {
  int _tabIndex = 0;

  Future<void> _openRecordTransaction() async {
    final c = widget.controller;
    if (c.activeBookId == null) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => BooksManagementPage(controller: c),
        ),
      );
      return;
    }
    if (c.isReadOnlyBook) {
      await showCriticalConfirmDialog(
        context,
        title: '只读副本不能记账',
        dangerous: false,
        confirmLabel: '切换或新建账本',
        cancelLabel: '知道了',
        body: const Text('你已不在该共享账本中，当前本机副本仅作只读保留。可以切换到其他账本或新建一本继续记账。'),
      ).then((switchBook) {
        if (switchBook && mounted) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => BooksManagementPage(controller: c),
            ),
          );
        }
      });
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TransactionEditorPage(controller: c),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;

    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        if (!c.initialized) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final pages = [
          LedgerHomePage(
            controller: c,
            onOpenSyncTab: () => setState(() => _tabIndex = 4),
          ),
          StatsPage(controller: c),
          AccountsPage(controller: c),
          SyncCenterPage(controller: c),
        ];
        final bodyIndex = switch (_tabIndex) {
          0 => 0,
          1 => 1,
          3 => 2,
          4 => 3,
          _ => 0,
        };

        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                _buildGlobalBanners(context),
                Expanded(child: pages[bodyIndex]),
              ],
            ),
          ),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color: t.surface,
              border: Border(
                top: BorderSide(
                  color: t.ink,
                  width: TreazureTheme.strokeRegular,
                ),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _navItem(
                      context,
                      index: 0,
                      icon: Icons.receipt_long_outlined,
                      label: '明细',
                    ),
                    _navItem(
                      context,
                      index: 1,
                      icon: Icons.pie_chart_outline_rounded,
                      label: '统计',
                    ),
                    // 居中凸起「记一笔」按钮
                    GestureDetector(
                      key: const Key('nav_record_button'),
                      onTap: _openRecordTransaction,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: c.isReadOnlyBook ? t.readOnlySurface : t.mint,
                          borderRadius: BorderRadius.circular(
                            TreazureTheme.radiusPill,
                          ),
                          border: Border.all(
                            color: c.isReadOnlyBook ? t.readOnlyInk : t.ink,
                            width: TreazureTheme.strokeRegular,
                          ),
                          boxShadow: c.isReadOnlyBook ? const [] : t.hardMd,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.add_rounded,
                              size: 20,
                              color: c.isReadOnlyBook
                                  ? t.readOnlyInk
                                  : t.onAccentInk,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '记一笔',
                              style: t.labelLg.copyWith(
                                color: c.isReadOnlyBook
                                    ? t.readOnlyInk
                                    : t.onAccentInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _navItem(
                      context,
                      index: 3,
                      icon: Icons.account_balance_wallet_outlined,
                      label: '资产',
                    ),
                    _navItem(
                      context,
                      index: 4,
                      icon: Icons.sync_rounded,
                      label: '同步',
                      badgeCount: c.openConflicts.length + c.totalRejectedCount,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _navItem(
    BuildContext context, {
    required int index,
    required IconData icon,
    required String label,
    int badgeCount = 0,
  }) {
    final t = TreazureTheme.of(context);
    final selected = _tabIndex == index;
    return InkWell(
      key: Key('nav_tab_$index'),
      borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
      onTap: () => setState(() => _tabIndex = index),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Badge(
              isLabelVisible: badgeCount > 0,
              label: Text('$badgeCount'),
              child: Icon(
                icon,
                color: selected ? t.ink : t.inkFaint,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: t.labelSm.copyWith(
                color: selected ? t.ink : t.inkFaint,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGlobalBanners(BuildContext context) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;
    final syncState = c.currentSyncState;
    final pause = syncState?.pauseReason;
    final entry = c.activeBookEntry;
    final bookName = c.currentBook?.name ?? entry?.displayName ?? '当前账本';

    final banners = <Widget>[];

    if (c.statusMessage != null) {
      banners.add(
        StickyBanner(
          title: c.statusMessage!,
          accentColor: t.butter,
          icon: Icons.info_outline,
          actionLabel: '知道了',
          onAction: c.dismissStatusMessage,
        ),
      );
    }

    // 1. 损坏自愈完成提醒（v1-21）
    if (c.corruptRescueNotice != null) {
      final notice = c.corruptRescueNotice!;
      banners.add(
        StickyBanner(
          key: const Key('corrupt_rescue_banner'),
          title: '本地数据库已损坏，已从云端恢复',
          subtitle: notice.recoveredFromCloud
              ? '系统已新建本地账本并拉齐云端数据；损坏前文件已备份到救援位置'
              : '系统已隔离损坏文件并新建本地账本，联网后将自动拉齐云端数据',
          accentColor: t.butter,
          leadingIllustration: const YayaGuardIllustration(
            scene: YayaScene.rescueHeal,
            width: 68,
            height: 52,
          ),
          actionLabel: '查看救援文件',
          onAction: () => showExportPreviewSheet(
            context,
            title: '本地损坏救援路径',
            subtitle: '原数据库文件已完整重命名保存，不会覆盖删除',
            content: notice.rescueFilePath,
          ),
          secondaryLabel: '导出同步日志',
          onSecondary: () async {
            final logs = await c.exportSyncLogs();
            if (context.mounted) {
              await showExportPreviewSheet(
                context,
                title: '近 7 天同步日志',
                subtitle: '包含本次自愈记录',
                content: logs,
              );
            }
          },
        ),
      );
    }

    // 2. 登录过期（AUTH_REQUIRED）
    if (c.authRequired) {
      banners.add(
        StickyBanner(
          key: const Key('auth_required_banner'),
          title: '登录已过期，请重新登录',
          subtitle: '全部账本已暂停自动同步，本地未同步账单已安全保留。重新登录后会自动继续上传。',
          accentColor: t.butter,
          icon: Icons.lock_clock_outlined,
          actionLabel: '重新登录',
          onAction: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => AuthPage(controller: c, isReauth: true),
            ),
          ),
        ),
      );
    }

    // 3. 客户端过旧（CLIENT_TOO_OLD）
    if (pause == PauseReason.clientTooOld) {
      banners.add(
        StickyBanner(
          title: '请升级 App 以继续同步',
          subtitle: '当前版本较旧，已暂停云端同步以防格式不兼容；本机记账仍可正常使用。',
          accentColor: t.butter,
          icon: Icons.system_update_outlined,
        ),
      );
    }

    // 4. 存储空间不足（STORAGE_FULL）
    if (pause == PauseReason.storageFull) {
      banners.add(
        StickyBanner(
          title: '设备存储空间不足，暂无法保存同步数据',
          subtitle: '为防止数据写入一半损坏，已中止本次拉取。清理空间后点重试即可。',
          accentColor: t.coralSoft,
          icon: Icons.sd_storage_outlined,
          actionLabel: '清理后重试',
          onAction: c.syncNow,
        ),
      );
    }

    // 5. 403 被移出 / 停共享 / 未接受邀请独立权限结果卡（绝不混入冲突 UI）
    if (c.isReadOnlyBook) {
      banners.add(
        StickyBanner(
          key: const Key('readonly_permission_banner'),
          title: readOnlyReasonCopy(
            bookName: bookName,
            pauseReason: pause,
            membershipStatus:
                entry?.membershipStatus ??
                syncState?.membershipStatus ??
                'REMOVED',
            removedByName: entry?.removedByName,
            removedAtMs: entry?.removedAtMs,
          ),
          accentColor: t.readOnlySurface,
          icon: Icons.lock_outline,
          actionLabel: '导出未上传记录',
          onAction: () async {
            final csv = await c.exportBookCsv();
            if (context.mounted) {
              await showExportPreviewSheet(
                context,
                title: '导出「$bookName」记录',
                subtitle: '含未上传修改与待确认记录',
                content: csv,
              );
            }
          },
          secondaryLabel: '切换账本',
          onSecondary: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => BooksManagementPage(controller: c),
            ),
          ),
        ),
      );
    } else if (pause == PauseReason.restorePreview) {
      // 6. 快照只读预览常驻奶油黄横幅（v1-18）
      banners.add(
        StickyBanner(
          key: const Key('global_restore_preview_banner'),
          title: '正在只读预览历史备份 · 不改动本机账本',
          subtitle: '预览期间本机未上传账单完好保留，取消即无损恢复。',
          accentColor: t.butter,
          leadingIllustration: const YayaGuardIllustration(
            scene: YayaScene.restoreBanner,
            width: 58,
            height: 44,
          ),
          actionLabel: '取消还原',
          onAction: c.cancelRestorePreview,
          secondaryLabel: '查看预览详情',
          onSecondary: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => SnapshotsPage(controller: c),
            ),
          ),
        ),
      );
    } else if (pause == PauseReason.epochMismatch) {
      // 7. 账本被恢复后的重连对齐向导横幅（v1-17）
      banners.add(
        StickyBanner(
          key: const Key('global_epoch_align_banner'),
          title: epochMismatchHeadline(c.lastEpochChange, bookName),
          subtitle: '为防止本机旧记录覆盖刚恢复好的账本，这本账已暂停自动同步；其余账本不受影响。',
          accentColor: t.butter,
          leadingIllustration: const YayaGuardIllustration(
            scene: YayaScene.epochAlign,
            width: 64,
            height: 44,
          ),
          actionLabel: '前往重新连接',
          onAction: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => EpochAlignWizardPage(controller: c),
            ),
          ),
        ),
      );
    }

    if (banners.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(children: banners),
    );
  }
}
