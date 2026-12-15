/// 成员与共享管理页（v1-07 ~ v1-10）。
///
/// 覆盖：
/// - 成员列表（仅展示头像与昵称，已退出展示「已退出的成员」）
/// - 开启共享强确认 + 8 位一次性邀请码（复制 / 重新生成即作废 / 手动作废）
/// - 角色置灰：可编辑成员把 7 项所有者入口全部置灰并注明「只有账本所有者可以」
/// - 离开（转只读副本）、移除成员、所有权转让（发起 / 取消 / 接受或拒绝）、软删除账本
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../app/treazure_controller.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/money.dart';
import '../../domain/sync/app_terminology.dart';
import '../../domain/sync/auth_models.dart';
import '../../domain/sync/sync_api.dart';
import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';
import '../widgets/tactile_components.dart';

class BookMembersPage extends StatefulWidget {
  const BookMembersPage({super.key, required this.controller});

  final TreazureController controller;

  @override
  State<BookMembersPage> createState() => _BookMembersPageState();
}

class _BookMembersPageState extends State<BookMembersPage> {
  BookInviteInfo? _latestInvite;
  String? _error;

  Future<void> _generateInvite() async {
    final c = widget.controller;
    if (c.isGuest) {
      setState(() => _error = '请先登录账号，才能邀请其他成员共同记账');
      return;
    }

    final accCount = c.activeAccounts.length;
    final catCount = c.activeCategories.length;
    final txCount = c.activeTransactions.length;

    final confirmed = await showCriticalConfirmDialog(
      context,
      title: '确认生成共享邀请码？',
      dangerous: false,
      confirmLabel: '生成 8 位邀请码',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '加入的成员将看到当前账本的全部内容（$accCount 个账户、$catCount 个分类、$txCount 笔流水）。',
          ),
          const SizedBox(height: 8),
          const Text('• 可编辑成员可以新增、修改或删除账本里的任何一笔账单；'),
          const Text('• 只有账本所有者可以管理账户、分类、成员和云端备份还原；'),
          const Text('• 每次生成新邀请码，旧邀请码会立即作废。'),
        ],
      ),
    );
    if (!confirmed) return;

    try {
      final invite = await c.createInvite();
      if (mounted) {
        setState(() {
          _latestInvite = invite;
          _error = null;
        });
      }
    } on SyncApiException catch (e) {
      if (mounted) {
        setState(() => _error = humanizeApiError(e.code, e.message));
      }
    }
  }

  Future<void> _revokeInvite() async {
    final invite = _latestInvite;
    if (invite == null) return;
    try {
      await widget.controller.revokeInvite(invite.inviteId);
      if (mounted) setState(() => _latestInvite = null);
    } on SyncApiException catch (e) {
      if (mounted) {
        setState(() => _error = humanizeApiError(e.code, e.message));
      }
    }
  }

  Future<void> _removeMember(String targetUserId, String displayName) async {
    final confirmed = await showCriticalConfirmDialog(
      context,
      title: '移出「$displayName」？',
      confirmLabel: '确认移出成员',
      body: Text(
        '移出后，$displayName 将不能再同步或修改这本账本；他之前记下的账单会完整保留，他自己的设备上也会留下一份只读副本。',
      ),
    );
    if (!confirmed) return;
    try {
      await widget.controller.removeMember(targetUserId);
    } on SyncApiException catch (e) {
      if (mounted) {
        setState(() => _error = humanizeApiError(e.code, e.message));
      }
    }
  }

  Future<void> _leaveBook() async {
    final bookName = widget.controller.currentBook?.name ?? '当前账本';
    final confirmed = await showCriticalConfirmDialog(
      context,
      title: '确定退出「$bookName」？',
      confirmLabel: '退出并保留只读副本',
      body: const Text(
        '退出后你将不再收到成员的新记账，也无法继续上传修改；本机将为你保留一份只读副本（未上传的修改会收进「待处理」供导出）。',
      ),
    );
    if (!confirmed) return;
    try {
      await widget.controller.leaveCurrentBook();
      if (mounted) Navigator.of(context).pop();
    } on SyncApiException catch (e) {
      if (mounted) {
        setState(() => _error = humanizeApiError(e.code, e.message));
      }
    }
  }

  Future<void> _deleteBook() async {
    final bookName = widget.controller.currentBook?.name ?? '当前账本';
    final confirmed = await showCriticalConfirmDialog(
      context,
      title: '永久删除「$bookName」？',
      confirmLabel: '确认删除这本账本',
      body: const Text(
        '删除后全部成员将无法继续记账或同步，各成员设备上会保留已同步的只读副本。此操作不可恢复。',
      ),
    );
    if (!confirmed) return;
    try {
      await widget.controller.deleteCurrentBook();
      if (mounted) Navigator.of(context).pop();
    } on SyncApiException catch (e) {
      if (mounted) {
        setState(() => _error = humanizeApiError(e.code, e.message));
      }
    }
  }

  Future<void> _startTransfer(String toUserId, String displayName) async {
    final confirmed = await showCriticalConfirmDialog(
      context,
      title: '把账本所有权转让给 $displayName？',
      confirmLabel: '发起转让邀请',
      dangerous: false,
      body: Text(
        '需等待 $displayName 接受后才会生效；对方接受后，你将降为「可编辑成员」，届时可以自由退出账本。对方接受前你可以随时取消。',
      ),
    );
    if (!confirmed) return;
    try {
      await widget.controller.initiateOwnershipTransfer(
        toUserId: toUserId,
        toDisplayName: displayName,
      );
    } on SyncApiException catch (e) {
      if (mounted) {
        setState(() => _error = humanizeApiError(e.code, e.message));
      }
    }
  }

  Future<void> _respondTransferDialog() async {
    final reqCtrl = TextEditingController();
    final action = await showTreazureDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('处理所有权转让请求'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('输入所有者发来的转让编号，选择接受成为新的账本所有者，或婉拒本次转让。'),
            const SizedBox(height: 12),
            TextField(
              controller: reqCtrl,
              decoration: const InputDecoration(labelText: '转让请求编号'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('关闭'),
          ),
          TactileButton(
            label: '拒绝',
            compact: true,
            variant: TactileButtonVariant.danger,
            onPressed: () => Navigator.of(ctx).pop('decline'),
          ),
          TactileButton(
            label: '接受成为所有者',
            compact: true,
            onPressed: () => Navigator.of(ctx).pop('accept'),
          ),
        ],
      ),
    );
    final reqId = reqCtrl.text.trim();
    if (action == null || reqId.isEmpty) return;
    try {
      if (action == 'accept') {
        await widget.controller.acceptOwnershipTransfer(reqId);
      } else {
        await widget.controller.declineOwnershipTransfer(reqId);
      }
    } on SyncApiException catch (e) {
      if (mounted) {
        setState(() => _error = humanizeApiError(e.code, e.message));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        final bookId = c.activeBookId;
        final bookName = c.currentBook?.name ?? '当前账本';
        final isOwner = c.isOwner;
        final readOnly = c.isReadOnlyBook;
        final members = bookId == null ? const [] : c.membersOf(bookId);
        final pendingTransfer = bookId == null
            ? null
            : c.pendingTransferFor(bookId);

        return Scaffold(
          appBar: AppBar(title: Text('成员与共享 · $bookName')),
          body: ListView(
            padding: const EdgeInsets.all(TreazureTheme.spaceMd),
            children: [
              if (_error != null)
                StickyBanner(
                  title: _error!,
                  accentColor: t.coralSoft,
                  icon: Icons.error_outline,
                  actionLabel: '知道了',
                  onAction: () => setState(() => _error = null),
                ),
              if (readOnly)
                StickyBanner(
                  title: '当前是只读副本',
                  subtitle: '已脱离共享同步，仅可导出或删除副本。',
                  accentColor: t.readOnlySurface,
                  icon: Icons.lock_outline,
                ),
              // 1. 成员列表
              TactileCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('账本成员', style: t.headlineSm),
                        const SizedBox(width: 8),
                        StatusPill(
                          label: '${members.isEmpty ? 1 : members.length} / 10',
                          accentColor: t.lavenderSoft,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (members.isEmpty)
                      MemberBadge(
                        displayName: c.currentDisplayName,
                        isOwner: isOwner,
                      )
                    else
                      for (final m in members) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Expanded(
                                child: MemberBadge(
                                  displayName:
                                      m.status == MembershipStatus.active ||
                                          m.status == MembershipStatus.invited
                                      ? m.displayName
                                      : '已退出的成员',
                                  isOwner: m.role == BookRole.owner,
                                  isRemoved:
                                      m.status != MembershipStatus.active &&
                                      m.status != MembershipStatus.invited,
                                ),
                              ),
                              StatusPill(
                                label: roleLabel(m.role),
                                accentColor: m.role == BookRole.owner
                                    ? t.butter
                                    : t.lavenderSoft,
                              ),
                              if (isOwner &&
                                  !readOnly &&
                                  m.userId != c.currentUserId &&
                                  m.status == MembershipStatus.active) ...[
                                const SizedBox(width: 6),
                                IconButton(
                                  tooltip: '转让所有权给 TA',
                                  onPressed: () =>
                                      _startTransfer(m.userId, m.displayName),
                                  icon: const Icon(
                                    Icons.swap_horiz_rounded,
                                    size: 20,
                                  ),
                                ),
                                IconButton(
                                  tooltip: '移出成员',
                                  onPressed: () =>
                                      _removeMember(m.userId, m.displayName),
                                  icon: Icon(
                                    Icons.person_remove_outlined,
                                    size: 20,
                                    color: t.coralInk,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                  ],
                ),
              ),
              const SizedBox(height: TreazureTheme.spaceSm),

              // 2. 邀请码区块（所有者可用；可编辑成员置灰 + 明确说明）
              TactileCard(
                readOnly: !isOwner || readOnly,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('邀请成员加入', style: t.headlineSm),
                    const SizedBox(height: 4),
                    Text(
                      '8 位一次性邀请码，7 天有效，同账本同时仅保留最新一张。',
                      style: t.bodySm,
                    ),
                    const SizedBox(height: 12),
                    if (_latestInvite != null) ...[
                      TactileCard(
                        sunken: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('当前有效邀请码', style: t.labelMd),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: SelectableText(
                                    _latestInvite!.code,
                                    style: t.headlineLg.copyWith(
                                      letterSpacing: 3,
                                    ),
                                  ),
                                ),
                                TactileButton(
                                  label: '复制',
                                  compact: true,
                                  icon: Icons.copy_rounded,
                                  onPressed: () => Clipboard.setData(
                                    ClipboardData(text: _latestInvite!.code),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '有效期至 ${formatDateTimeShort(_latestInvite!.expiresAtMs)}',
                              style: t.bodySm,
                            ),
                            const SizedBox(height: 8),
                            TactileButton(
                              label: '作废邀请码',
                              compact: true,
                              variant: TactileButtonVariant.danger,
                              onPressed: _revokeInvite,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    OwnerOnlyGate(
                      isOwner: isOwner && !readOnly,
                      reason: readOnly ? '只读副本无法邀请成员' : kOwnerOnlyReasonText,
                      child: TactileButton(
                        key: const Key('members_generate_invite_button'),
                        label: _latestInvite == null
                            ? '开启共享 · 生成邀请码'
                            : '重新生成邀请码（旧码立即作废）',
                        icon: Icons.qr_code_2_rounded,
                        expanded: true,
                        onPressed: (isOwner && !readOnly)
                            ? _generateInvite
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: TreazureTheme.spaceSm),

              // 3. 转让与离开/删除控制
              if (pendingTransfer != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: TreazureTheme.spaceSm),
                  child: StickyBanner(
                    title:
                        '等待 ${pendingTransfer.toDisplayName ?? '成员'} 接受所有权转让',
                    subtitle: '对方接受后你将变为可编辑成员。转让编号：${pendingTransfer.id}',
                    accentColor: t.butter,
                    actionLabel: '复制转让编号',
                    onAction: () => Clipboard.setData(
                      ClipboardData(text: pendingTransfer.id),
                    ),
                    secondaryLabel: '取消转让',
                    onSecondary: () =>
                        c.cancelOwnershipTransfer(pendingTransfer.id),
                  ),
                ),

              TactileCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('权限与离开账本', style: t.headlineSm),
                    const SizedBox(height: 12),
                    if (!isOwner && !readOnly) ...[
                      TactileButton(
                        label: '处理收到的所有权转让',
                        icon: Icons.verified_user_outlined,
                        variant: TactileButtonVariant.secondary,
                        expanded: true,
                        onPressed: _respondTransferDialog,
                      ),
                      const SizedBox(height: 10),
                      TactileButton(
                        key: const Key('members_leave_book_button'),
                        label: '退出这本共享账本（保留只读副本）',
                        icon: Icons.exit_to_app_rounded,
                        variant: TactileButtonVariant.danger,
                        expanded: true,
                        onPressed: _leaveBook,
                      ),
                      const SizedBox(height: 12),
                    ],
                    // 为可编辑成员明确置灰展示 7 项所有者专属能力，不隐藏入口
                    if (!isOwner) ...[
                      _greyOwnerTile(t, '修改账本名称与默认币种'),
                      _greyOwnerTile(t, '新增 / 编辑 / 删除账户与校准期初余额'),
                      _greyOwnerTile(t, '新增 / 编辑 / 删除一级与二级分类'),
                      _greyOwnerTile(t, '生成或作废成员邀请码'),
                      _greyOwnerTile(t, '移出账本成员'),
                      _greyOwnerTile(t, '手动备份或从云端备份还原账本'),
                      _greyOwnerTile(t, '永久删除整本账本'),
                    ],
                    if (isOwner && !readOnly)
                      TactileButton(
                        key: const Key('members_delete_book_button'),
                        label: '删除账本（成员端保留只读副本）',
                        icon: Icons.delete_forever_outlined,
                        variant: TactileButtonVariant.danger,
                        expanded: true,
                        onPressed: _deleteBook,
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _greyOwnerTile(TreazureTheme t, String title) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: t.readOnlySurface,
        borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
        border: Border.all(
          color: t.readOnlyInk,
          width: TreazureTheme.strokeHairline,
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.lock_outline, size: 16, color: t.readOnlyInk),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: t.labelMd.copyWith(color: t.readOnlyInk),
                ),
                Text(
                  '只有账本所有者可以',
                  style: t.bodySm.copyWith(color: t.readOnlyInk),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
