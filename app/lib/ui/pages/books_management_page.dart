/// 10 多账本管理页（对齐正式原型 390×869）：
/// 顶栏返回/刷新方钮 + 异形浅绿当前账本 Hero（罗小黑+嘿咻）+ 个人账本（长按拖拽排序）+
/// 多人共享账本（含管理成员与邀请码入口）+ 只读副本分区 + 底部新建/邀请码加入。
///
/// 硬规则：
/// - 个人账本、多人共享账本与只读副本严格分区不混排；
/// - 个人账本支持拖拽排序并持久化；
/// - 输入邀请码加入覆盖 v1-08 6 类结构化异常反馈卡片；
/// - 严格遵守角色与只读权限，不做默认放行。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../data/local/registry_database.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/money.dart';
import '../../domain/sync/app_terminology.dart';
import '../../domain/sync/sync_api.dart';
import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';
import '../widgets/luo_xiaohei_assets.dart';
import '../widgets/tactile_components.dart';
import '../widgets/treazure_plugins.dart';
import 'auth_page.dart';
import 'book_members_page.dart';

class BooksManagementPage extends StatefulWidget {
  const BooksManagementPage({super.key, required this.controller});

  final TreazureController controller;

  @override
  State<BooksManagementPage> createState() => _BooksManagementPageState();
}

class _BooksManagementPageState extends State<BooksManagementPage> {
  ({String title, String advice, IconData icon}) _inviteErrorCard(
    String code,
    String message,
  ) {
    switch (code) {
      case 'INVITE_EXPIRED':
        return (
          title: '邀请码已过期',
          advice: '每位所有者生成的邀请码有效期有限，请让对方在「成员管理」重新生成新的 8 位邀请码。',
          icon: Icons.schedule_rounded,
        );
      case 'INVITE_REVOKED':
      case 'INVITE_NOT_FOUND':
        return (
          title: '邀请码已失效或不存在',
          advice: '请检查 8 位大小写字母/数字是否输入有误，或联系账本所有者重新发送。',
          icon: Icons.link_off_rounded,
        );
      case 'INVITE_EXHAUSTED':
      case 'SELF_INVITE':
        return (
          title: '该邀请码不可重复或由自己使用',
          advice: '此邀请码已被其他设备激活或属于当前登录账号。如需邀请其他成员，请生成新码。',
          icon: Icons.person_off_outlined,
        );
      case 'ALREADY_MEMBER':
        return (
          title: '你已经是这本账本的成员',
          advice: '无需重复加入，直接点击顶部同步刷新即可在列表里看到这本账本。',
          icon: Icons.how_to_reg_rounded,
        );
      case 'BOOK_NOT_FOUND':
        return (
          title: '目标账本已不存在',
          advice: '该账本可能已被所有者停止共享或删除，无法再加入。',
          icon: Icons.folder_off_outlined,
        );
      case 'QUOTA_EXCEEDED':
        return (
          title: '共享账本人数已满（10 / 10）',
          advice: '每本共享账本最多支持 10 位成员，或你的云端账本数量已达 50 本上限。',
          icon: Icons.group_off_outlined,
        );
      default:
        return (
          title: '暂时无法加入该账本',
          advice: humanizeApiError(code, message),
          icon: Icons.error_outline_rounded,
        );
    }
  }

  Future<void> _showCreateBookDialog() async {
    final nameCtrl = TextEditingController();
    final accountCtrl = TextEditingController(text: '日常储蓄卡');
    var currency = 'CNY';
    String? error;
    // F14：防重入锁，避免连点「创建并切换」重复建本。
    var creating = false;

    final created = await showTreazureModalSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final t = TreazureTheme.of(ctx);
          final mq = MediaQuery.of(ctx);
          return TreazureBottomSheetShell(
            maxHeight: mq.size.height * 0.9,
            padding: EdgeInsets.fromLTRB(
              16,
              10,
              16,
              14 + mq.viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('新建账本', style: t.headlineMd),
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          key: const Key('create_book_name_field'),
                          controller: nameCtrl,
                          decoration: const InputDecoration(
                            labelText: '账本名称',
                            hintText: '例如 家庭日常 / 旅行账本',
                          ),
                        ),
                        const SizedBox(height: 12),
                        // F14：移除与「首个默认账户」自相矛盾的「个人账户不随账本共享」静态文案。
                        Text('账本范围 · 仅自己', style: t.labelMd),
                        const SizedBox(height: 12),
                        TreazureDropdownField<String>(
                          label: '默认币种',
                          sheetTitle: '选择账本默认币种',
                          value: currency,
                          options: [
                            for (final c in kSupportedCurrencies.values)
                              TreazureDropdownOption(
                                value: c.code,
                                label: c.label,
                              ),
                          ],
                          onChanged: (v) => setState(() => currency = v),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          key: const Key('create_book_account_field'),
                          controller: accountCtrl,
                          decoration: const InputDecoration(
                            labelText: '首个默认账户',
                          ),
                        ),
                        if (error != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            error!,
                            style: t.bodySm.copyWith(color: t.coralInk),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TactileButton(
                  key: const Key('create_book_confirm_button'),
                  label: creating ? '创建中…' : '创建并切换',
                  expanded: true,
                  onPressed: creating
                      ? null
                      : () async {
                          if (creating) return;
                          final name = nameCtrl.text.trim();
                          if (name.isEmpty) {
                            setState(() => error = '请先输入账本名称');
                            return;
                          }
                          setState(() {
                            creating = true;
                            error = null;
                          });
                          try {
                            await widget.controller.createBook(
                              name: name,
                              currency: currency,
                              defaultAccountName: accountCtrl.text.trim(),
                            );
                            if (ctx.mounted) Navigator.of(ctx).pop(true);
                          } on SyncApiException catch (e) {
                            if (ctx.mounted) {
                              setState(() {
                                creating = false;
                                error = humanizeApiError(e.code, e.message);
                              });
                            }
                          } on Object {
                            if (ctx.mounted) {
                              setState(() {
                                creating = false;
                                error = '创建账本失败，请稍后重试';
                              });
                            }
                          }
                        },
                ),
                const SizedBox(height: 8),
                TactileButton(
                  label: '取消',
                  variant: TactileButtonVariant.secondary,
                  expanded: true,
                  onPressed: creating
                      ? null
                      : () => Navigator.of(ctx).pop(false),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (created == true && mounted) {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _showJoinByCodeDialog() async {
    if (widget.controller.isGuest) {
      final loggedIn = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => AuthPage(controller: widget.controller),
        ),
      );
      if (loggedIn != true || !mounted) return;
    }

    final codeCtrl = TextEditingController();
    ({String title, String advice, IconData icon})? errorCard;
    var joining = false;

    if (!mounted) return;
    final joined = await showTreazureModalSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final t = TreazureTheme.of(ctx);
          final mq = MediaQuery.of(ctx);
          return TreazureBottomSheetShell(
            maxHeight: mq.size.height * 0.9,
            padding: EdgeInsets.fromLTRB(
              16,
              10,
              16,
              14 + mq.viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('加入共享账本', style: t.headlineMd),
                const SizedBox(height: 8),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '输入账本所有者发给你的 8 位邀请码。加入后你将看到该账本内的全部账户、分类和历史流水，并可与成员一起记账。',
                          style: t.bodySm,
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          key: const Key('join_invite_code_field'),
                          controller: codeCtrl,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(
                            labelText: '8 位邀请码',
                            hintText: '例如 A7K9P2M4',
                          ),
                        ),
                        if (errorCard != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: t.coralSoft,
                              borderRadius: BorderRadius.circular(
                                TreazureTheme.radiusMd,
                              ),
                              border: Border.all(
                                color: t.coralInk,
                                width: TreazureTheme.strokeRegular,
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  errorCard!.icon,
                                  size: 20,
                                  color: t.coralInk,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        errorCard!.title,
                                        style: t.labelLg.copyWith(
                                          color: t.coralInk,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        errorCard!.advice,
                                        style: t.bodySm.copyWith(
                                          color: t.coralInk,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TactileButton(
                  key: const Key('join_invite_confirm_button'),
                  label: joining ? '加入中…' : '加入这本账本',
                  expanded: true,
                  onPressed: joining
                      ? null
                      : () async {
                          if (joining) return;
                          final code = codeCtrl.text.trim().toUpperCase();
                          if (code.length < 6) {
                            setState(
                              () => errorCard = (
                                title: '邀请码长度不足',
                                advice: '请完整输入 8 位共享邀请码后重试。',
                                icon: Icons.short_text_rounded,
                              ),
                            );
                            return;
                          }
                          setState(() {
                            joining = true;
                            errorCard = null;
                          });
                          try {
                            await widget.controller.joinBookByCode(code);
                            if (ctx.mounted) Navigator.of(ctx).pop(true);
                          } on SyncApiException catch (e) {
                            if (ctx.mounted) {
                              setState(() {
                                joining = false;
                                errorCard = _inviteErrorCard(
                                  e.code,
                                  e.message,
                                );
                              });
                            }
                          } on Object {
                            if (ctx.mounted) {
                              setState(() {
                                joining = false;
                                errorCard = _inviteErrorCard(
                                  '',
                                  '加入失败，请稍后重试',
                                );
                              });
                            }
                          }
                        },
                ),
                const SizedBox(height: 8),
                TactileButton(
                  label: '先不加入',
                  variant: TactileButtonVariant.secondary,
                  expanded: true,
                  onPressed: joining
                      ? null
                      : () => Navigator.of(ctx).pop(false),
                ),
              ],
            ),
          );
        },
      ),
    );

    if (joined == true && mounted) {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _confirmDeleteCopy(BookEntry entry) async {
    final confirmed = await showCriticalConfirmDialog(
      context,
      title: '删除本机只读副本？',
      body: Text(
        '将从本机永久移除「${entry.displayName}」的离线只读副本文件。删除前建议先导出备份，此操作不可撤销。',
      ),
      confirmLabel: '删除只读副本',
    );
    if (!confirmed) return;
    await widget.controller.deleteReadOnlyLocalCopy(entry.bookId);
  }

  Future<void> _reorderSection(
    List<BookEntry> sectionBooks,
    List<BookEntry> allBooks,
    int oldIndex,
    int newIndex,
  ) async {
    final mutable = List<BookEntry>.from(sectionBooks);
    final moved = mutable.removeAt(oldIndex);
    mutable.insert(newIndex, moved);

    final reorderedSet = mutable.map((b) => b.bookId).toList();
    final remainingIds = allBooks
        .where((b) => !reorderedSet.contains(b.bookId))
        .map((b) => b.bookId);
    await widget.controller.reorderBooks([...reorderedSet, ...remainingIds]);
    if (mounted) showTreazureToast(context, '已保存账本排序');
  }

  String _activeRoleSummary(TreazureController c, BookEntry? activeEntry) {
    if (c.isGuest) return '本地游客';
    if (c.isReadOnlyBook) return '只读副本';
    final role = c.currentSyncState?.role ?? activeEntry?.role;
    if (role == BookRole.owner && c.isOwner) return '我是所有者';
    if (role == BookRole.editor) return '可编辑成员';
    return '成员';
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;
    final heroMintBg = t.isDark ? t.surface : const Color(0xFFE3F4DF);

    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final books = c.books;
        final activeId = c.activeBookId;
        final activeEntry = c.activeBookEntry;
        final activeName =
            c.currentBook?.name ?? activeEntry?.displayName ?? '未选账本';
        final activeCurrency =
            c.currentBook?.currency ?? activeEntry?.currency ?? 'CNY';
        final activeCurrencyLabel = currencySpecOf(activeCurrency).label;
        final activeMemberCount = activeEntry?.memberCount ?? 1;
        final activeReadOnly = c.isReadOnlyBook;

        final personal = books
            .where((b) => !b.readOnly && b.memberCount <= 1)
            .toList();
        final shared = books
            .where((b) => !b.readOnly && b.memberCount > 1)
            .toList();
        final readOnlyCopies = books.where((b) => b.readOnly).toList();

        return Scaffold(
          backgroundColor: t.canvas,
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                // 顶栏：返回方钮 + 多账本管理 + 刷新方钮
                Row(
                  children: [
                    const TreazureBackButton(),
                    const SizedBox(width: 12),
                    Expanded(child: Text('多账本管理', style: t.headlineMd)),
                    _TopSquareButton(
                      icon: Icons.refresh_rounded,
                      tooltip: c.isGuest ? '刷新本机账本' : '刷新云端账本',
                      onTap: c.isGuest
                          ? c.refreshLocalBooks
                          : c.refreshRemoteBooksAndSync,
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // 异形浅绿当前账本 Hero 卡（罗小黑 + 嘿咻）
                NotchedMascotHeroCard(
                  backgroundColor: heroMintBg,
                  mascot: OfficialHeroMascot.books,
                  readOnly: activeReadOnly,
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: t.surface,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: activeReadOnly ? t.readOnlyInk : t.ink,
                            width: TreazureTheme.strokeHairline,
                          ),
                        ),
                        child: Text(
                          activeReadOnly ? '只读副本' : '当前账本',
                          style: t.labelSm.copyWith(
                            color: activeReadOnly ? t.readOnlyInk : t.ink,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.only(right: 92),
                        child: Text(
                          activeName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.headlineLg,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$activeCurrencyLabel  ·  $activeMemberCount 位成员  ·  ${_activeRoleSummary(c, activeEntry)}',
                        style: t.bodySm.copyWith(color: t.inkSoft),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: TactileButton(
                              label: '成员与共享',
                              icon: Icons.group_outlined,
                              variant: TactileButtonVariant.secondary,
                              compact: true,
                              expanded: true,
                              onPressed: activeId == null || activeReadOnly
                                  ? null
                                  : () => Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            BookMembersPage(controller: c),
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TactileButton(
                              label: '返回明细',
                              icon: Icons.menu_book_outlined,
                              variant: TactileButtonVariant.primary,
                              compact: true,
                              expanded: true,
                              onPressed: () => Navigator.of(context).maybePop(),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // 个人账本分区
                Row(
                  children: [
                    Text('个人账本  ·  ${personal.length}', style: t.labelLg),
                    const Spacer(),
                    if (personal.isNotEmpty)
                      Text(
                        '长按拖动排序',
                        style: t.labelSm.copyWith(color: t.inkSoft),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (personal.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text('暂无个人账本', style: t.bodySm),
                  )
                else
                  ReorderableListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    buildDefaultDragHandles: false,
                    itemCount: personal.length,
                    onReorderItem: (o, n) =>
                        _reorderSection(personal, books, o, n),
                    itemBuilder: (ctx, idx) {
                      final b = personal[idx];
                      return _buildPersonalBookCard(
                        ctx,
                        b,
                        isActive: b.bookId == activeId,
                        reorderIndex: idx,
                      );
                    },
                  ),

                const SizedBox(height: 10),

                // 多人共享账本分区
                Text('多人共享账本  ·  ${shared.length}', style: t.labelLg),
                const SizedBox(height: 10),
                if (shared.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      '暂无多人共享账本，可在任意账本内邀请家人朋友共同记账',
                      style: t.bodySm,
                    ),
                  )
                else
                  for (final b in shared)
                    _buildSharedBookCard(
                      context,
                      b,
                      isActive: b.bookId == activeId,
                    ),

                if (readOnlyCopies.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    '已退出 / 只读副本  ·  ${readOnlyCopies.length}',
                    style: t.labelLg,
                  ),
                  const SizedBox(height: 10),
                  for (final b in readOnlyCopies)
                    _buildReadOnlyBookCard(
                      context,
                      b,
                      isActive: b.bookId == activeId,
                    ),
                ],

                const SizedBox(height: 6),

                // 账本独立存储提示条
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: t.surfaceSunken,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: t.divider),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.layers_outlined, size: 17, color: t.inkSoft),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '每本账本单独存储，切换后只显示该账本的明细。',
                          style: t.labelSm.copyWith(color: t.inkSoft),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 底部全宽操作按钮：新建账本 + 输入邀请码加入
                TactileButton(
                  key: const Key('books_create_button'),
                  label: '新建账本',
                  icon: Icons.add_rounded,
                  expanded: true,
                  onPressed: _showCreateBookDialog,
                ),
                const SizedBox(height: 10),
                TactileButton(
                  key: const Key('books_join_button'),
                  label: '输入邀请码加入',
                  icon: Icons.confirmation_number_outlined,
                  variant: TactileButtonVariant.secondary,
                  expanded: true,
                  onPressed: _showJoinByCodeDialog,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPersonalBookCard(
    BuildContext context,
    BookEntry b, {
    required bool isActive,
    required int reorderIndex,
  }) {
    final t = TreazureTheme.of(context);
    final currencyLabel = currencySpecOf(b.currency).label;
    return Padding(
      key: ValueKey('book_card_${b.bookId}'),
      padding: const EdgeInsets.only(bottom: 10),
      child: RepaintBoundary(
        child: TactileCard(
          radius: TreazureTheme.radiusXl,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          onTap: () async {
            await widget.controller.switchBook(b.bookId);
            if (context.mounted) Navigator.of(context).pop();
          },
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: t.sky.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: t.ink, width: 1.8),
                ),
                child: Icon(
                  Icons.menu_book_outlined,
                  size: 20,
                  color: t.onAccentInk,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      b.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.labelLg,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$currencyLabel  ·  仅自己可见',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodySm,
                    ),
                  ],
                ),
              ),
              ReorderableDragStartListener(
                index: reorderIndex,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(
                    Icons.drag_indicator_rounded,
                    size: 18,
                    color: t.inkSoft,
                  ),
                ),
              ),
              _BookStateChip(isActive: isActive),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSharedBookCard(
    BuildContext context,
    BookEntry b, {
    required bool isActive,
  }) {
    final t = TreazureTheme.of(context);
    final members = widget.controller.membersOf(b.bookId);
    final activeNames = [
      for (final m in members)
        if (m.status == MembershipStatus.active ||
            m.status == MembershipStatus.invited)
          m.displayName,
    ];
    final memberSummary = activeNames.isNotEmpty
        ? '${activeNames.take(3).join('、')}  ·  ${b.memberCount} 人'
        : '${currencySpecOf(b.currency).label}  ·  ${b.memberCount} 人';

    return Padding(
      key: ValueKey('book_card_${b.bookId}'),
      padding: const EdgeInsets.only(bottom: 10),
      child: RepaintBoundary(
        child: TactileCard(
          radius: TreazureTheme.radiusXl,
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              InkWell(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(TreazureTheme.radiusXl),
                ),
                onTap: () async {
                  await widget.controller.switchBook(b.bookId);
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: t.butter,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: t.ink, width: 1.8),
                        ),
                        child: Icon(
                          Icons.book_outlined,
                          size: 20,
                          color: t.onAccentInk,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              b.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.labelLg,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              memberSummary,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.bodySm,
                            ),
                            if (b.openConflictCount > 0) ...[
                              const SizedBox(height: 4),
                              StatusPill(
                                label: '有 ${b.openConflictCount} 笔待确认冲突',
                                accentColor: t.butter,
                                icon: Icons.warning_amber_rounded,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _BookStateChip(isActive: isActive),
                    ],
                  ),
                ),
              ),
              Divider(height: 1, thickness: 1.2, color: t.divider),
              InkWell(
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(TreazureTheme.radiusXl),
                ),
                onTap: () async {
                  await widget.controller.switchBook(b.bookId);
                  if (context.mounted) {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            BookMembersPage(controller: widget.controller),
                      ),
                    );
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.group_outlined, size: 18, color: t.ink),
                      const SizedBox(width: 8),
                      Expanded(child: Text('管理成员与邀请码', style: t.labelMd)),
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
      ),
    );
  }

  Widget _buildReadOnlyBookCard(
    BuildContext context,
    BookEntry b, {
    required bool isActive,
  }) {
    final t = TreazureTheme.of(context);
    return Padding(
      key: ValueKey('book_card_${b.bookId}'),
      padding: const EdgeInsets.only(bottom: 10),
      child: TactileCard(
        radius: TreazureTheme.radiusXl,
        readOnly: true,
        onTap: () async {
          await widget.controller.switchBook(b.bookId);
          if (context.mounted) Navigator.of(context).pop();
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    b.displayName,
                    style: t.labelLg.copyWith(color: t.readOnlyInk),
                  ),
                ),
                StatusPill(
                  label: isActive ? '使用中 · 只读' : '只读副本',
                  accentColor: t.readOnlySurface,
                  icon: Icons.lock_outline,
                  readOnly: true,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton.icon(
                  onPressed: () async {
                    await widget.controller.switchBook(b.bookId);
                    final csv = await widget.controller.exportBookCsv();
                    if (context.mounted) {
                      await showExportPreviewSheet(
                        context,
                        title: '导出「${b.displayName}」副本数据',
                        subtitle: '含本机已保留的全部流水与冲突对比记录',
                        content: csv,
                      );
                    }
                  },
                  icon: const Icon(Icons.download_outlined, size: 17),
                  label: const Text('导出副本'),
                ),
                TextButton.icon(
                  onPressed: () => _confirmDeleteCopy(b),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 17,
                    color: t.coralInk,
                  ),
                  label: Text('删除副本', style: TextStyle(color: t.coralInk)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TopSquareButton extends StatelessWidget {
  const _TopSquareButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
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
          child: Icon(icon, size: 22, color: t.ink),
        ),
      ),
    );
  }
}

class _BookStateChip extends StatelessWidget {
  const _BookStateChip({required this.isActive});

  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: isActive ? t.mint : t.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: t.ink,
          width: TreazureTheme.strokeHairline,
        ),
      ),
      child: Text(
        isActive ? '使用中' : '切换',
        style: t.labelMd.copyWith(color: isActive ? t.onAccentInk : t.ink),
      ),
    );
  }
}
