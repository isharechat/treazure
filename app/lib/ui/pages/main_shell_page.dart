/// 主导航外壳（悬浮胶囊底栏滑动指示器 + 懒加载保活 GPU 合成切换动效 + 居中罗小黑 FAB）。
///
/// 页面按需挂载；已打开页面保留滚动和筛选状态。
/// - 2 个一级页面按需懒加载 + `PageStorageKey` 保活 + 独立 `RepaintBoundary` 图层缓存；
/// - 离屏页签严格处于 `Offstage(offstage: true)` 且 `TickerMode(enabled: false)`，冻结不可见动画（如闪烁星星/呼吸脉冲）；
/// - 切换时直接更新当前页面和底栏指示器，保留两个页面独立的滚动位置；
/// - 插画首次显示时按需加载、缓存，不在打开明细时预加载所有页面。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../domain/ledger/shared_assets.dart';
import '../../domain/sync/app_terminology.dart';
import '../../domain/sync/pause_reason.dart';
import '../theme/treazure_theme.dart';
import '../widgets/luo_xiaohei_assets.dart';
import '../widgets/tactile_components.dart';
import '../widgets/treazure_plugins.dart';
import 'accounts_page.dart';
import 'auth_page.dart';
import 'books_management_page.dart';
import 'epoch_align_wizard_page.dart';
import 'ledger_home_page.dart';
import 'profile_mine_page.dart';
import 'snapshots_page.dart';
import 'stats_page.dart';
import 'sync_center_page.dart';
import 'transaction_editor_page.dart';

class MainShellPage extends StatefulWidget {
  const MainShellPage({
    super.key,
    required this.controller,
    this.sharedAssetsFeed = const SharedAssetsFeed.empty(),
  });

  final TreazureController controller;
  final SharedAssetsFeed sharedAssetsFeed;

  @override
  State<MainShellPage> createState() => _MainShellPageState();
}

class _MainShellPageState extends State<MainShellPage> {
  StatsViewMemory _statsMemory = StatsViewMemory();
  final List<Widget?> _cachedPages = List<Widget?>.filled(2, null);
  int _currentSlot = 0;

  @override
  void initState() {
    super.initState();
    _ensurePage(0);
  }

  @override
  void didUpdateWidget(covariant MainShellPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _statsMemory = StatsViewMemory();
      for (var i = 0; i < _cachedPages.length; i++) {
        _cachedPages[i] = null;
      }
      _ensurePage(_currentSlot);
    } else if (oldWidget.sharedAssetsFeed != widget.sharedAssetsFeed) {
      _cachedPages[1] = null;
      if (_currentSlot == 1) {
        _ensurePage(1);
      }
    }
  }

  Future<void> _openStats() => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) =>
          StatsPage(controller: widget.controller, memory: _statsMemory),
    ),
  );
  Future<void> _openProfile() => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => ProfileMinePage(controller: widget.controller),
    ),
  );

  Widget _ensurePage(int slot) {
    final existing = _cachedPages[slot];
    if (existing != null) return existing;

    final c = widget.controller;
    final created = switch (slot) {
      0 => LedgerHomePage(
        key: const PageStorageKey<String>('tab_page_ledger'),
        controller: c,
        onOpenSyncTab: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => SyncCenterPage(controller: c)),
        ),
        onOpenStatsTab: _openStats,
        onOpenProfileTab: _openProfile,
      ),
      _ => AccountsPage(
        key: const PageStorageKey<String>('tab_page_accounts'),
        controller: c,
        onOpenProfileTab: _openProfile,
        sharedAssetsFeed: widget.sharedAssetsFeed,
      ),
    };
    _cachedPages[slot] = created;
    return created;
  }

  void _selectTab(int nextSlot) {
    if (nextSlot == _currentSlot) return;

    _ensurePage(nextSlot);

    setState(() {
      _currentSlot = nextSlot;
    });
  }

  bool _openingRecord = false;

  Future<void> _openRecordTransaction() async {
    if (_openingRecord || ModalRoute.isCurrentOf(context) == false) return;
    _openingRecord = true;
    try {
      await _showRecord();
    } finally {
      _openingRecord = false;
    }
  }

  Future<void> _showRecord() async {
    final c = widget.controller;
    if (c.activeBookId == null) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => BooksManagementPage(controller: c)),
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
    await showTransactionEditorSheet(context, controller: c);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    if (!c.initialized) {
      return ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          if (!c.initialized) {
            return const Scaffold(
              body: TreazureLoadingView(message: '正在整理账本空间…'),
            );
          }
          return _buildShellScaffold(context, c);
        },
      );
    }
    return _buildShellScaffold(context, c);
  }

  Widget _buildShellScaffold(BuildContext context, TreazureController c) {
    final t = TreazureTheme.of(context);
    return Scaffold(
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                ListenableBuilder(
                  listenable: c,
                  builder: (context, _) => _buildGlobalBanners(context),
                ),
                Expanded(
                  child: Builder(
                    builder: (context) {
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          for (var slot = 0; slot < _cachedPages.length; slot++)
                            if (_cachedPages[slot] != null)
                              _buildTab(slot, _cachedPages[slot]!),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 0,
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 12),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 312),
                  child: Container(
                    key: const Key('primary_navigation'),
                    height: 60,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: t.surface,
                      borderRadius: BorderRadius.circular(
                        TreazureTheme.radiusPill,
                      ),
                      border: Border.all(
                        color: t.ink,
                        width: TreazureTheme.strokeRegular,
                      ),
                      boxShadow: t.hardMd,
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final slotW = constraints.maxWidth / 3;
                        return Stack(
                          alignment: Alignment.center,
                          children: [
                            Positioned(
                              left: _currentSlot == 0 ? 0 : slotW * 2,
                              top: 0,
                              bottom: 0,
                              width: slotW,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: t.mint,
                                  borderRadius: BorderRadius.circular(
                                    TreazureTheme.radiusPill,
                                  ),
                                  border: Border.all(
                                    color: t.ink,
                                    width: TreazureTheme.strokeHairline,
                                  ),
                                ),
                              ),
                            ),
                            Row(
                              children: [
                                Expanded(
                                  child: _NavTabButton(
                                    key: const Key('nav_tab_0'),
                                    label: '账单',
                                    icon: Icons.receipt_long_outlined,
                                    selected: _currentSlot == 0,
                                    onTap: () => _selectTab(0),
                                  ),
                                ),
                                SizedBox(
                                  width: slotW,
                                  child: ListenableBuilder(
                                    listenable: c,
                                    builder: (_, _) => _CenterCatFab(
                                      readOnly: c.isReadOnlyBook,
                                      onTap: _openRecordTransaction,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: _NavTabButton(
                                    key: const Key('nav_tab_3'),
                                    label: '资产',
                                    icon: Icons.account_balance_wallet_outlined,
                                    selected: _currentSlot == 1,
                                    onTap: () => _selectTab(1),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTab(int slot, Widget page) {
    final isCurrent = slot == _currentSlot;
    return Offstage(
      key: ValueKey<String>('shell_slot_$slot'),
      offstage: !isCurrent,
      child: TickerMode(
        key: ValueKey<String>('tab_ticker_$slot'),
        enabled: isCurrent,
        child: RepaintBoundary(child: page),
      ),
    );
  }

  Widget _buildGlobalBanners(BuildContext context) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;
    final syncState = c.currentSyncState;
    final pause = syncState?.pauseReason;
    final entry = c.activeBookEntry;
    final bookName = c.currentBook?.name ?? entry?.displayName ?? '这本账本';

    final banners = <Widget>[];

    // 1. 损坏自愈完成通知（`.corrupt` 改名救援 + 空库重建 Hard Reset）
    final notice = c.corruptRescueNotice;
    if (notice != null) {
      banners.add(
        StickyBanner(
          key: const Key('corrupt_rescue_banner'),
          title: '检测到本机数据损坏，已为你自动安全重建',
          subtitle: '已备份原文件至救援目录；若有未上传记录，请点击查看备份路径或导出同步日志。',
          accentColor: t.butter,
          icon: Icons.health_and_safety_outlined,
          actionLabel: '查看救援路径',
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

    // 5. 被移出 / 已退出 / 账本停共享（403 只读副本独立权限卡）
    if (c.isReadOnlyBook && pause != PauseReason.restorePreview) {
      final copy = readOnlyReasonCopy(
        bookName: bookName,
        pauseReason: pause,
        membershipStatus: syncState?.membershipStatus ?? 'ACTIVE',
        removedByName: entry?.removedByName,
        removedAtMs: entry?.removedAtMs,
      );
      banners.add(
        StickyBanner(
          key: const Key('readonly_permission_banner'),
          title: copy,
          subtitle: '仅保留「导出备份 / 删除副本」入口；如有本地未上传改动可在「待确认冲突与合并」或同步中心导出保存。',
          accentColor: t.readOnlySurface,
          leadingIllustration: const LuoIllustration(
            asset: LuoAsset.luoXiaoheiSit,
            width: 44,
            height: 44,
          ),
          actionLabel: '导出数据',
          onAction: () async {
            final csv = await c.exportBookCsv();
            if (context.mounted) {
              await showExportPreviewSheet(
                context,
                title: '导出「$bookName」只读副本',
                subtitle: '完整保留已同步账单与待合并对比记录',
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
          leadingIllustration: const LuoIllustration(
            asset: LuoAsset.syncShieldBadge,
            width: 48,
            height: 44,
          ),
          actionLabel: '取消还原',
          onAction: c.cancelRestorePreview,
          secondaryLabel: '查看预览详情',
          onSecondary: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => SnapshotsPage(controller: c)),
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
          leadingIllustration: const LuoIllustration(
            asset: LuoAsset.epochMismatchHero,
            width: 58,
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

class _NavTabButton extends StatefulWidget {
  const _NavTabButton({
    super.key,
    required this.selected,
    required this.label,
    required this.icon,
    required this.onTap,
  });
  final bool selected;
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  @override
  State<_NavTabButton> createState() => _NavTabButtonState();
}

class _NavTabButtonState extends State<_NavTabButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final color = widget.selected ? t.onAccentInk : t.ink;
    // Selection itself is the tap feedback. A Material splash would keep
    // repainting the bar after the destination is already visible.
    return FocusableActionDetector(
      onShowFocusHighlight: (value) => setState(() => _focused = value),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onTap();
            return null;
          },
        ),
      },
      child: Semantics(
        button: true,
        selected: widget.selected,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(TreazureTheme.radiusPill),
              border: _focused ? Border.all(color: t.ink, width: 2) : null,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(widget.icon, size: 18, color: color),
                  const SizedBox(height: 2),
                  Text(
                    widget.label,
                    style: t.labelSm.copyWith(
                      color: color,
                      fontSize: 12,
                      height: 16 / 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CenterCatFab extends StatefulWidget {
  const _CenterCatFab({required this.readOnly, required this.onTap});

  final bool readOnly;
  final VoidCallback onTap;

  @override
  State<_CenterCatFab> createState() => _CenterCatFabState();
}

class _CenterCatFabState extends State<_CenterCatFab> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '记一笔',
      button: true,
      child: GestureDetector(
        key: const Key('nav_record_button'),
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: SizedBox(
          width: double.infinity,
          height: 48,
          child: OverflowBox(
            minWidth: 0,
            maxWidth: 54,
            minHeight: 0,
            maxHeight: 54,
            child: Center(
              child: AnimatedContainer(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : TreazureMotion.pressDuration,
                curve: TreazureMotion.pressCurve,
                transform: Matrix4.translationValues(
                  _pressed ? 2.0 : 0.0,
                  _pressed ? 3.0 : 0.0,
                  0.0,
                ),
                child: Opacity(
                  opacity: widget.readOnly ? 0.55 : 1.0,
                  child: const LuoIllustration(
                    asset: LuoAsset.luoXiaoheiFab,
                    width: 50,
                    height: 50,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
