/// P1-1 账本管理与空间切换页（v1-01 / v1-07 / v1-08 / v1-15）。
///
/// 硬规则：
/// - 个人账本、多人共享账本与只读副本严格分区不混排；
/// - 个人账本支持拖拽 `≡` 排序并持久化；
/// - 输入邀请码加入覆盖 v1-08 6 类明确结构化异常反馈卡片。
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

    final created = await showTreazureDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final t = TreazureTheme.of(ctx);
          return AlertDialog(
            backgroundColor: t.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(TreazureTheme.radiusXl),
              side: BorderSide(color: t.ink, width: TreazureTheme.strokeRegular),
            ),
            title: Text('新建账本', style: t.headlineMd),
            content: SingleChildScrollView(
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
                  TreazureDropdownField<String>(
                    label: '默认币种',
                    sheetTitle: '选择账本默认币种',
                    value: currency,
                    options: [
                      for (final c in kSupportedCurrencies.values)
                        TreazureDropdownOption(value: c.code, label: c.label),
                    ],
                    onChanged: (v) => setState(() => currency = v),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: accountCtrl,
                    decoration: const InputDecoration(
                      labelText: '首个默认账户',
                    ),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 8),
                    Text(error!, style: t.bodySm.copyWith(color: t.coralInk)),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('取消'),
              ),
              TactileButton(
                key: const Key('create_book_confirm_button'),
                label: '创建账本',
                compact: true,
                onPressed: () async {
                  final name = nameCtrl.text.trim();
                  if (name.isEmpty) {
                    setState(() => error = '请先输入账本名称');
                    return;
                  }
                  try {
                    await widget.controller.createBook(
                      name: name,
                      currency: currency,
                      defaultAccountName: accountCtrl.text.trim(),
                    );
                    if (ctx.mounted) Navigator.of(ctx).pop(true);
                  } on SyncApiException catch (e) {
                    setState(() => error = humanizeApiError(e.code, e.message));
                  } on Object catch (e) {
                    setState(() => error = e.toString());
                  }
                },
              ),
            ],
          );
        },
      ),
    );
    if (created == true && mounted) {
      Navigator.of(context).pop();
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
    final joined = await showTreazureDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final t = TreazureTheme.of(ctx);
          return AlertDialog(
            backgroundColor: t.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(TreazureTheme.radiusXl),
              side: BorderSide(color: t.ink, width: TreazureTheme.strokeRegular),
            ),
            title: Text('加入共享账本', style: t.headlineMd),
            content: SingleChildScrollView(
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
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  errorCard!.title,
                                  style: t.labelLg.copyWith(color: t.coralInk),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  errorCard!.advice,
                                  style: t.bodySm.copyWith(color: t.coralInk),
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
            actions: [
              TextButton(
                onPressed: joining ? null : () => Navigator.of(ctx).pop(false),
                child: const Text('先不加入'),
              ),
              TactileButton(
                key: const Key('join_invite_confirm_button'),
                label: joining ? '加入中…' : '加入这本账本',
                compact: true,
                onPressed: joining
                    ? null
                    : () async {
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
                          setState(() {
                            joining = false;
                            errorCard = _inviteErrorCard(e.code, e.message);
                          });
                        } on Object catch (e) {
                          setState(() {
                            joining = false;
                            errorCard = _inviteErrorCard('', e.toString());
                          });
                        }
                      },
              ),
            ],
          );
        },
      ),
    );

    if (joined == true && mounted) {
      Navigator.of(context).pop();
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

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final books = widget.controller.books;
        final activeId = widget.controller.activeBookId;

        final personal = books
            .where((b) => !b.readOnly && b.memberCount <= 1)
            .toList();
        final shared = books
            .where((b) => !b.readOnly && b.memberCount > 1)
            .toList();
        final readOnlyCopies = books.where((b) => b.readOnly).toList();

        return Scaffold(
          backgroundColor: t.canvas,
          appBar: AppBar(
            title: const Text('切换与管理账本'),
            actions: [
              if (!widget.controller.isGuest)
                IconButton(
                  tooltip: '刷新云端账本',
                  onPressed: widget.controller.refreshRemoteBooksAndSync,
                  icon: const Icon(Icons.refresh_rounded),
                ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(TreazureTheme.spaceMd),
            children: [
              // 罗小黑堆叠账本摘要卡（P1-1）
              TactileCard(
                backgroundColor: t.butter,
                child: Row(
                  children: [
                    const LuoIllustration(
                      asset: LuoAsset.ledgerStackLuoXiaohei,
                      width: 82,
                      height: 62,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '共 ${books.length} 本独立账本',
                            style: t.headlineSm.copyWith(
                              color: const Color(0xFF3A2416),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '个人 ${personal.length} · 共享 ${shared.length} · 只读 ${readOnlyCopies.length}\n每本账本单独存储，个人账本支持拖拽排序',
                            style: t.bodySm.copyWith(
                              color: const Color(0xFF3A2416),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: TreazureTheme.spaceMd),

              Row(
                children: [
                  Expanded(
                    child: TactileButton(
                      key: const Key('books_create_button'),
                      label: '新建账本',
                      icon: Icons.add_rounded,
                      expanded: true,
                      onPressed: _showCreateBookDialog,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TactileButton(
                      key: const Key('books_join_button'),
                      label: '输入邀请码加入',
                      icon: Icons.group_add_outlined,
                      variant: TactileButtonVariant.secondary,
                      expanded: true,
                      onPressed: _showJoinByCodeDialog,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: TreazureTheme.spaceLg),

              _buildSectionHeader(context, '个人账本', personal.length),
              if (personal.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: TreazureTheme.spaceMd),
                  child: Text('暂无个人账本', style: t.bodySm),
                )
              else
                ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  itemCount: personal.length,
                  onReorderItem: (o, n) => _reorderSection(personal, books, o, n),
                  itemBuilder: (ctx, idx) {
                    final b = personal[idx];
                    return _buildBookCard(
                      ctx,
                      b,
                      isActive: b.bookId == activeId,
                      reorderIndex: idx,
                    );
                  },
                ),

              const SizedBox(height: TreazureTheme.spaceMd),
              _buildSectionHeader(context, '多人共享账本', shared.length),
              if (shared.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: TreazureTheme.spaceMd),
                  child: Text(
                    '暂无多人共享账本，可在任意账本内邀请家人朋友共同记账',
                    style: t.bodySm,
                  ),
                )
              else
                for (final b in shared)
                  _buildBookCard(context, b, isActive: b.bookId == activeId),

              if (readOnlyCopies.isNotEmpty) ...[
                const SizedBox(height: TreazureTheme.spaceMd),
                _buildSectionHeader(
                  context,
                  '已退出 / 只读副本',
                  readOnlyCopies.length,
                ),
                for (final b in readOnlyCopies)
                  _buildBookCard(context, b, isActive: b.bookId == activeId),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title, int count) {
    final t = TreazureTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Text(title, style: t.headlineSm),
          const SizedBox(width: 8),
          StatusPill(label: '$count', accentColor: t.surfaceSunken),
        ],
      ),
    );
  }

  Widget _buildBookCard(
    BuildContext context,
    BookEntry b, {
    required bool isActive,
    int? reorderIndex,
  }) {
    final t = TreazureTheme.of(context);
    return Padding(
      key: ValueKey('book_card_${b.bookId}'),
      padding: const EdgeInsets.only(bottom: 12),
      child: RepaintBoundary(
        child: TactileCard(
        readOnly: b.readOnly,
        borderColor: isActive && !b.readOnly ? t.mintDeep : null,
        onTap: () async {
          await widget.controller.switchBook(b.bookId);
          if (context.mounted) Navigator.of(context).pop();
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (reorderIndex != null)
                  ReorderableDragStartListener(
                    index: reorderIndex,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Icon(
                        Icons.drag_handle_rounded,
                        color: t.inkSoft,
                      ),
                    ),
                  ),
                Expanded(
                  child: Text(
                    b.displayName,
                    style: t.headlineMd.copyWith(
                      color: b.readOnly ? t.readOnlyInk : t.ink,
                    ),
                  ),
                ),
                if (isActive)
                  StatusPill(
                    label: '当前账本',
                    accentColor: t.mint,
                    icon: Icons.check_circle_outline,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                StatusPill(
                  label: b.currency,
                  accentColor: t.surfaceSunken,
                  readOnly: b.readOnly,
                ),
                StatusPill(
                  label: roleLabel(b.role),
                  accentColor: b.role == BookRole.owner
                      ? t.butter
                      : t.lavenderSoft,
                  readOnly: b.readOnly,
                ),
                if (b.memberCount > 1)
                  StatusPill(
                    label: '共享 · ${b.memberCount} 人',
                    accentColor: t.lavenderSoft,
                    icon: Icons.people_outline,
                    readOnly: b.readOnly,
                  ),
                if (b.readOnly)
                  StatusPill(
                    label: '只读副本',
                    accentColor: t.readOnlySurface,
                    icon: Icons.lock_outline,
                    readOnly: true,
                  ),
                if (b.openConflictCount > 0)
                  StatusPill(
                    label: '有 ${b.openConflictCount} 笔待确认冲突',
                    accentColor: t.butter,
                    icon: Icons.warning_amber_rounded,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                if (!b.readOnly)
                  TextButton.icon(
                    onPressed: () async {
                      await widget.controller.switchBook(b.bookId);
                      if (context.mounted) {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => BookMembersPage(
                              controller: widget.controller,
                            ),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.group_outlined, size: 18),
                    label: const Text('成员与共享'),
                  ),
                if (b.readOnly) ...[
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
                    icon: const Icon(Icons.download_outlined, size: 18),
                    label: const Text('导出副本'),
                  ),
                  TextButton.icon(
                    onPressed: () => _confirmDeleteCopy(b),
                    icon: Icon(
                      Icons.delete_outline,
                      size: 18,
                      color: t.coralInk,
                    ),
                    label: Text(
                      '删除副本',
                      style: TextStyle(color: t.coralInk),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
      ),
    );
  }
}
