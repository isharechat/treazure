/// 11 成员与共享管理页（对齐正式原型 390×869）：
/// 顶栏返回方钮 + 账本名胶囊 + 成员列表卡（头像/角色胶囊/操作菜单）+
/// 奶油黄一次性邀请码卡（右上探头嘿咻 + 格式化 8 位码 + 复制/作废/重新生成）+
/// 成员权限说明卡 + 转让所有权 / 离开或删除账本强确认。
///
/// 硬规则：
/// - 成员列表仅展示昵称与角色，绝不展示邮箱或手机号；
/// - 严格区分所有者与可编辑成员及只读副本权限，不做默认放行；
/// - 非所有者明确展示 7 项所有者专属限制，并保留处理所有权转让与退出功能。
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/money.dart';
import '../../domain/sync/app_terminology.dart';
import '../../domain/sync/auth_models.dart';
import '../../domain/sync/sync_api.dart';
import '../../domain/sync/sync_models.dart';
import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';
import '../widgets/luo_xiaohei_assets.dart';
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

  String _formatInviteCode(String raw) {
    final cleaned = raw.replaceAll(' ', '');
    if (cleaned.length == 8) {
      return '${cleaned.substring(0, 4)} ${cleaned.substring(4)}';
    }
    return raw;
  }

  Future<void> _generateInvite() async {
    final c = widget.controller;
    if (c.isGuest) {
      setState(() => _error = '请先登录账号，才能邀请其他成员共同记账');
      return;
    }
    if (!c.isOwner || c.isReadOnlyBook) return;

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
    if (invite == null || !widget.controller.isOwner || widget.controller.isReadOnlyBook) {
      return;
    }
    final confirmed = await showCriticalConfirmDialog(
      context,
      title: '作废当前邀请码？',
      confirmLabel: '确认作废',
      body: const Text(
        '作废后，这张 8 位邀请码将立即失效，尚未加入的成员无法再用它进入账本；已加入的成员不受影响。',
      ),
    );
    if (!confirmed) return;
    try {
      await widget.controller.revokeInvite(invite.inviteId);
      if (mounted) {
        setState(() => _latestInvite = null);
        showTreazureToast(context, '已作废当前邀请码');
      }
    } on SyncApiException catch (e) {
      if (mounted) {
        setState(() => _error = humanizeApiError(e.code, e.message));
      }
    } on Object {
      if (mounted) {
        setState(() => _error = '作废失败，请稍后重试');
      }
    }
  }

  /// F10：取消所有权转让前强二次确认，并捕获异常反馈。
  Future<void> _cancelTransfer(String transferId) async {
    final confirmed = await showCriticalConfirmDialog(
      context,
      title: '取消这次所有权转让？',
      confirmLabel: '确认取消转让',
      body: const Text(
        '取消后转让邀请立即作废，你仍是账本所有者；如需再次转让可随时重新发起。',
      ),
    );
    if (!confirmed) return;
    try {
      await widget.controller.cancelOwnershipTransfer(transferId);
    } on SyncApiException catch (e) {
      if (mounted) {
        setState(() => _error = humanizeApiError(e.code, e.message));
      }
    } on Object {
      if (mounted) {
        setState(() => _error = '取消转让失败，请稍后重试');
      }
    }
  }

  Future<void> _removeMember(String targetUserId, String displayName) async {
    if (!widget.controller.isOwner || widget.controller.isReadOnlyBook) return;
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
    if (!widget.controller.isOwner || widget.controller.isReadOnlyBook) return;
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
    if (!widget.controller.isOwner || widget.controller.isReadOnlyBook) return;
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

  Future<void> _openTransferMemberPicker(List<RemoteMember> candidates) async {
    if (candidates.isEmpty) {
      showTreazureToast(context, '当前暂无其他在册成员可接收所有权');
      return;
    }
    final chosen = await showTreazureModalSheet<RemoteMember>(
      context: context,
      builder: (ctx) {
        final t = TreazureTheme.of(ctx);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: TactileCard(
              radius: TreazureTheme.radiusXl,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('选择新账本所有者', style: t.headlineMd),
                  const SizedBox(height: 6),
                  Text('对方接受后，你将自动转为可编辑成员。', style: t.bodySm),
                  const SizedBox(height: 12),
                  for (final m in candidates)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(m.displayName, style: t.labelLg),
                      subtitle: Text(roleLabel(m.role), style: t.bodySm),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.of(ctx).pop(m),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (chosen != null && mounted) {
      await _startTransfer(chosen.userId, chosen.displayName);
    }
  }

  Future<void> _respondTransferDialog() async {
    final reqCtrl = TextEditingController();
    String? inputError;
    final action = await showTreazureDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final t = TreazureTheme.of(ctx);
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(TreazureTheme.spaceMd),
              child: Material(
                color: Colors.transparent,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: TactileCard(
                    radius: TreazureTheme.radiusXl,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('处理所有权转让请求', style: t.headlineMd),
                        const SizedBox(height: 8),
                        Text(
                          '输入所有者发来的转让编号，选择接受成为新的账本所有者，或婉拒本次转让。',
                          style: t.bodySm,
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          key: const Key('members_transfer_code_field'),
                          controller: reqCtrl,
                          decoration: InputDecoration(
                            labelText: '转让请求编号',
                            errorText: inputError,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: TactileButton(
                                label: '拒绝',
                                variant: TactileButtonVariant.danger,
                                expanded: true,
                                onPressed: () {
                                  if (reqCtrl.text.trim().isEmpty) {
                                    setState(
                                      () => inputError = '请先输入转让请求编号',
                                    );
                                    return;
                                  }
                                  Navigator.of(ctx).pop('decline');
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TactileButton(
                                key: const Key('members_transfer_accept_button'),
                                label: '接受成为所有者',
                                expanded: true,
                                onPressed: () {
                                  if (reqCtrl.text.trim().isEmpty) {
                                    setState(
                                      () => inputError = '请先输入转让请求编号',
                                    );
                                    return;
                                  }
                                  Navigator.of(ctx).pop('accept');
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TactileButton(
                          label: '关闭',
                          variant: TactileButtonVariant.secondary,
                          expanded: true,
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    final reqId = reqCtrl.text.trim();
    reqCtrl.dispose();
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
    } on Object {
      if (mounted) {
        setState(() => _error = '处理转让请求失败，请稍后重试');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;
    final editorPillBg = t.isDark ? t.surfaceSunken : const Color(0xFFE3F4DF);

    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final bookId = c.activeBookId;
        final bookName =
            c.currentBook?.name ?? c.activeBookEntry?.displayName ?? '当前账本';
        final hasRole =
            (c.currentSyncState?.role ?? c.activeBookEntry?.role) != null;
        final isOwner = !c.isGuest && hasRole && c.isOwner;
        final readOnly = c.isReadOnlyBook;
        final members = bookId == null
            ? const <RemoteMember>[]
            : c.membersOf(bookId);
        final pendingTransfer = bookId == null
            ? null
            : c.pendingTransferFor(bookId);
        final transferCandidates = [
          for (final m in members)
            if (m.userId != c.currentUserId &&
                m.status == MembershipStatus.active)
              m,
        ];

        return Scaffold(
          backgroundColor: t.canvas,
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                // 顶栏：返回方钮 + 成员与共享 + 奶油黄当前账本名胶囊
                Row(
                  children: [
                    const TreazureBackButton(),
                    const SizedBox(width: 12),
                    Expanded(child: Text('成员与共享', style: t.headlineMd)),
                    Container(
                      constraints: const BoxConstraints(maxWidth: 130),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: t.butter,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: t.ink,
                          width: TreazureTheme.strokeHairline,
                        ),
                      ),
                      child: Text(
                        bookName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.labelMd.copyWith(color: t.onAccentInk),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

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

                // 1. 账本成员区块
                Row(
                  children: [
                    Text(
                      '账本成员  ·  ${members.isEmpty ? 1 : members.length} / 10',
                      style: t.labelLg,
                    ),
                    const Spacer(),
                    Text(
                      '当前账本',
                      style: t.labelSm.copyWith(color: t.inkSoft),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TactileCard(
                  radius: TreazureTheme.radiusXl,
                  padding: EdgeInsets.zero,
                  child: members.isEmpty
                      ? _buildMemberRow(
                          t,
                          displayName: c.isGuest
                              ? c.currentDisplayName
                              : '${c.currentDisplayName}（我）',
                          subtitle: c.authSession?.username != null
                              ? '@${c.authSession!.username}'
                              : '本机游客',
                          isOwnerRole: isOwner,
                          isRemoved: false,
                          editorPillBg: editorPillBg,
                        )
                      : Column(
                          children: [
                            for (var i = 0; i < members.length; i++) ...[
                              if (i > 0)
                                Divider(
                                  height: 1,
                                  thickness: 1.2,
                                  color: t.divider,
                                ),
                              _buildRemoteMemberRow(
                                t,
                                c,
                                members[i],
                                isCurrentUserOwner: isOwner,
                                readOnly: readOnly,
                                editorPillBg: editorPillBg,
                              ),
                            ],
                          ],
                        ),
                ),
                const SizedBox(height: 20),

                // 2. 一次性邀请码奶油黄卡（右上角探头嘿咻）
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    TactileCard(
                      radius: TreazureTheme.radiusXl,
                      backgroundColor:
                          (!isOwner || readOnly) ? t.readOnlySurface : t.butter,
                      readOnly: !isOwner || readOnly,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.confirmation_number_outlined,
                                size: 20,
                                color: (!isOwner || readOnly)
                                    ? t.readOnlyInk
                                    : t.onAccentInk,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '一次性邀请码',
                                style: t.headlineSm.copyWith(
                                  color: (!isOwner || readOnly)
                                      ? t.readOnlyInk
                                      : t.onAccentInk,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _latestInvite != null
                                ? '有效期至 ${formatDateTimeShort(_latestInvite!.expiresAtMs)}'
                                : '8 位一次性邀请码，7 天有效，同账本同时仅保留最新一张。',
                            style: t.bodySm.copyWith(
                              color: (!isOwner || readOnly)
                                  ? t.readOnlyInk
                                  : t.onAccentInk.withValues(alpha: 0.78),
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (_latestInvite != null) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: t.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: t.ink,
                                  width: TreazureTheme.strokeRegular,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: SelectableText(
                                      _formatInviteCode(_latestInvite!.code),
                                      style: t.headlineMd.copyWith(
                                        letterSpacing: 1.5,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                  TactileButton(
                                    label: '复制',
                                    icon: Icons.copy_rounded,
                                    compact: true,
                                    onPressed: () {
                                      Clipboard.setData(
                                        ClipboardData(
                                          text: _latestInvite!.code,
                                        ),
                                      );
                                      showTreazureToast(context, '已复制邀请码');
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '重新生成后，旧邀请码会立即失效。',
                              style: t.bodySm.copyWith(
                                color: t.onAccentInk.withValues(alpha: 0.78),
                              ),
                            ),
                            const SizedBox(height: 10),
                            if (isOwner && !readOnly)
                              Row(
                                children: [
                                  Expanded(
                                    child: TactileButton(
                                      label: '作废邀请码',
                                      variant: TactileButtonVariant.secondary,
                                      compact: true,
                                      expanded: true,
                                      onPressed: _revokeInvite,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: TactileButton(
                                      key: const Key(
                                        'members_generate_invite_button',
                                      ),
                                      label: '重新生成',
                                      icon: Icons.refresh_rounded,
                                      variant: TactileButtonVariant.secondary,
                                      compact: true,
                                      expanded: true,
                                      onPressed: _generateInvite,
                                    ),
                                  ),
                                ],
                              ),
                          ] else
                            OwnerOnlyGate(
                              isOwner: isOwner && !readOnly,
                              reason: readOnly
                                  ? '只读副本无法邀请成员'
                                  : (c.isGuest
                                        ? '登录后即可生成共享邀请码'
                                        : kOwnerOnlyReasonText),
                              child: TactileButton(
                                key: const Key(
                                  'members_generate_invite_button',
                                ),
                                label: '开启共享 · 生成邀请码',
                                icon: Icons.qr_code_2_rounded,
                                variant: TactileButtonVariant.secondary,
                                expanded: true,
                                onPressed: (isOwner && !readOnly)
                                    ? _generateInvite
                                    : null,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const Positioned(
                      top: -16,
                      right: 18,
                      child: IgnorePointer(
                        child: LuoIllustration(
                          asset: LuoAsset.heixiuFront,
                          width: 38,
                          height: 30,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                if (pendingTransfer != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: StickyBanner(
                      title:
                          '等待 ${pendingTransfer.toDisplayName ?? '成员'} 接受所有权转让',
                      subtitle:
                          '对方接受后你将变为可编辑成员。转让编号：${pendingTransfer.id}',
                      accentColor: t.butter,
                      actionLabel: '复制转让编号',
                      onAction: () => Clipboard.setData(
                        ClipboardData(text: pendingTransfer.id),
                      ),
                      secondaryLabel: '取消转让',
                      onSecondary: () => _cancelTransfer(pendingTransfer.id),
                    ),
                  ),

                // 3. 成员权限说明卡
                Text('成员权限', style: t.labelLg),
                const SizedBox(height: 8),
                TactileCard(
                  radius: TreazureTheme.radiusXl,
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            StatusPill(
                              label: '所有者',
                              accentColor: t.butter,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                '管理账户、分类和成员，可备份与还原账本。',
                                style: t.bodySm.copyWith(color: t.ink),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Divider(height: 1, thickness: 1.2, color: t.divider),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            StatusPill(
                              label: '可编辑',
                              accentColor: editorPillBg,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                '可查看全部账单，也可新增、修改和删除。',
                                style: t.bodySm.copyWith(color: t.ink),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 4. 底部所有权转让 / 离开或删除操作
                if (isOwner && !readOnly) ...[
                  TactileCard(
                    radius: TreazureTheme.radiusXl,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    onTap: () => _openTransferMemberPicker(transferCandidates),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: t.surfaceSunken,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: t.ink, width: 1.8),
                          ),
                          child: Icon(
                            Icons.swap_horiz_rounded,
                            size: 20,
                            color: t.ink,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('转让账本所有权', style: t.labelLg),
                              const SizedBox(height: 2),
                              Text(
                                '对方接受后，你将成为可编辑成员',
                                style: t.bodySm,
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: t.inkSoft,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  TactileButton(
                    key: const Key('members_delete_book_button'),
                    label: '删除账本（成员端保留只读副本）',
                    icon: Icons.delete_forever_outlined,
                    variant: TactileButtonVariant.danger,
                    expanded: true,
                    onPressed: _deleteBook,
                  ),
                ] else if (!isOwner) ...[
                  if (!readOnly && !c.isGuest) ...[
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
                    const SizedBox(height: 14),
                  ],
                  // 明确置灰展示 7 项所有者专属限制
                  _greyOwnerTile(t, '修改账本名称与默认币种'),
                  _greyOwnerTile(t, '新增 / 编辑 / 删除账户与校准期初余额'),
                  _greyOwnerTile(t, '新增 / 编辑 / 删除一级与二级分类'),
                  _greyOwnerTile(t, '生成或作废成员邀请码'),
                  _greyOwnerTile(t, '移出账本成员'),
                  _greyOwnerTile(t, '手动备份或从云端备份还原账本'),
                  _greyOwnerTile(t, '永久删除整本账本'),
                ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildRemoteMemberRow(
    TreazureTheme t,
    TreazureController c,
    RemoteMember m, {
    required bool isCurrentUserOwner,
    required bool readOnly,
    required Color editorPillBg,
  }) {
    final isActive =
        m.status == MembershipStatus.active ||
        m.status == MembershipStatus.invited;
    final isMe = m.userId == c.currentUserId;
    final name = isActive
        ? (isMe ? '${m.displayName}（我）' : m.displayName)
        : '已退出的成员';
    final subtitle = isMe && c.authSession?.username != null
        ? '@${c.authSession!.username}'
        : (isActive
              ? (m.role == BookRole.owner ? '账本所有者' : '共享成员')
              : '已退出共享');
    final canManageMember =
        isCurrentUserOwner && !readOnly && !isMe && m.status == MembershipStatus.active;

    return _buildMemberRow(
      t,
      displayName: name,
      subtitle: subtitle,
      isOwnerRole: m.role == BookRole.owner,
      isRemoved: !isActive,
      editorPillBg: editorPillBg,
      trailingMenu: canManageMember
          ? PopupMenuButton<String>(
              tooltip: '成员操作',
              icon: Icon(Icons.more_horiz_rounded, color: t.ink),
              onSelected: (value) {
                if (value == 'transfer') {
                  _startTransfer(m.userId, m.displayName);
                } else if (value == 'remove') {
                  _removeMember(m.userId, m.displayName);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'transfer',
                  child: Text('转让所有权给 TA'),
                ),
                PopupMenuItem(
                  value: 'remove',
                  child: Text('移出成员'),
                ),
              ],
            )
          : null,
    );
  }

  Widget _buildMemberRow(
    TreazureTheme t, {
    required String displayName,
    required String subtitle,
    required bool isOwnerRole,
    required bool isRemoved,
    required Color editorPillBg,
    Widget? trailingMenu,
  }) {
    final avatarBg = isRemoved
        ? t.readOnlySurface
        : (isOwnerRole
              ? (t.isDark ? t.surfaceSunken : const Color(0xFFE3F4DF))
              : t.lavenderSoft);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: avatarBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isRemoved ? t.readOnlyInk : t.ink,
                width: 1.8,
              ),
            ),
            child: isRemoved
                ? Icon(
                    Icons.person_off_outlined,
                    size: 20,
                    color: t.readOnlyInk,
                  )
                : LuoIllustration(
                    asset: isOwnerRole
                        ? LuoAsset.luoXiaoheiSit
                        : LuoAsset.heixiuFront,
                    width: 26,
                    height: 26,
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.labelLg.copyWith(
                    color: isRemoved ? t.readOnlyInk : t.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodySm.copyWith(
                    color: isRemoved ? t.readOnlyInk : t.inkSoft,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusPill(
            label: isRemoved ? '已退出' : (isOwnerRole ? '所有者' : '可编辑'),
            accentColor: isRemoved
                ? t.readOnlySurface
                : (isOwnerRole ? t.butter : editorPillBg),
            readOnly: isRemoved,
          ),
          ?trailingMenu,
        ],
      ),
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
