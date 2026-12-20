/// 16 冲突与合并页（对齐正式原型 390×869，v1-11 / v1-12 / v1-13）。
///
/// 覆盖：
/// - 顶栏返回方钮 + 冲突与合并 + 当前账本胶囊 + 薄荷绿滑动分段「待确认 (N) / 合并记录 (M)」
/// - 奶油黄冲突摘要卡（右上角嘿咻探头）+ 统一双列对比白卡（我的版本 vs 云端版本）
/// - 三选一：「采用我的 / 采用云端 / 两个都保留（选前明确提示会变成两笔账单并显示合计）」
/// - 覆盖他人修改二次确认；409 冲突集变化时刷新重确认（绝不自动重试）
/// - 删除 vs 修改（GONE）提供「保留修改并作为新账单重建 / 放弃」；骨架冲突仅所有者可操作
library;

import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../data/local/app_database.dart';
import '../../domain/ledger/money.dart';
import '../../domain/sync/app_terminology.dart';
import '../../domain/sync/sync_api.dart';
import '../../domain/sync/sync_models.dart';
import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';
import '../widgets/luo_xiaohei_assets.dart';
import '../widgets/tactile_components.dart';
import '../widgets/yaya_illustrations.dart';

class ConflictsPage extends StatefulWidget {
  const ConflictsPage({super.key, required this.controller});

  final TreazureController controller;

  @override
  State<ConflictsPage> createState() => _ConflictsPageState();
}

class _ConflictsPageState extends State<ConflictsPage> {
  int _tabIndex = 0;
  String? _bannerNotice;

  /// 正在处理的工单 ID（防连点锁）；非空期间禁用全部合并操作按钮。
  String? _resolvingTicketId;

  /// 按冲突行携带的 `account_id` 查账户币种，查不到回退当前账本币种。
  String _currencyForAccount(Object? accountId) {
    final acc = widget.controller.accountById(
      accountId is String ? accountId : null,
    );
    return acc?.currency ?? widget.controller.currentBook?.currency ?? 'CNY';
  }

  Future<void> _handleResolve(
    SyncConflict ticket, {
    required String resolution,
    required bool keepBoth,
  }) async {
    final actor = ticket.remoteActorName ?? '其他成员';
    if (keepBoth) {
      final ok = await showCriticalConfirmDialog(
        context,
        title: '两个都保留？',
        dangerous: false,
        confirmLabel: '确认保留两笔账单',
        body: const Text(
          '选择「两个都保留」后，会保留你的这一笔，同时把对方的版本新建成另一笔独立账单，账本里会变成两笔账单（会一并计入账户余额）。',
        ),
      );
      if (!ok) return;
    } else if (resolution == ConflictResolution.keepIncoming) {
      final ok = await showCriticalConfirmDialog(
        context,
        title: '确认用我的版本覆盖云端？',
        confirmLabel: '确认覆盖',
        body: Text(
          '这将把云端 $actor 修改的内容替换为你本机的版本；替换后本次对比会保存在「合并记录」中，90 天内可以查看。',
        ),
      );
      if (!ok) return;
    } else if (resolution == ConflictResolution.keepServer) {
      final ok = await showCriticalConfirmDialog(
        context,
        title: '确认采用云端（$actor）的版本？',
        confirmLabel: '采用云端版本',
        body: Text(
          '你本机的修改将被替换为 $actor 的版本；原对比记录会保留在「合并记录」中 90 天。',
        ),
      );
      if (!ok) return;
    }

    try {
      setState(() => _resolvingTicketId = ticket.id);
      final outcome = await widget.controller.resolveConflict(
        localTicketId: ticket.id,
        resolution: resolution,
        keepBoth: keepBoth,
      );
      if (!mounted) return;
      if (outcome.requiresReconfirmation) {
        setState(() {
          _bannerNotice = '这笔账单刚刚又被其他成员修改了，已为你刷新最新内容，请核对后再选一次。';
        });
      } else if (!outcome.resolved && outcome.detail != null) {
        final detail = outcome.detail!;
        setState(() {
          _bannerNotice = containsForbiddenTechnicalTerm(detail)
              ? '这条记录在云端已不存在，请选择换新记录重建或放弃。'
              : detail;
        });
      } else {
        setState(() => _bannerNotice = null);
      }
    } on SyncApiException catch (e) {
      if (mounted) {
        setState(() => _bannerNotice = humanizeApiError(e.code, e.message));
      }
    } finally {
      if (mounted) setState(() => _resolvingTicketId = null);
    }
  }

  Future<void> _handleRecreateGone(SyncConflict ticket) async {
    if (_resolvingTicketId != null) return;
    final ok = await showCriticalConfirmDialog(
      context,
      title: '将这条修改重建为新账单？',
      confirmLabel: '确认重建为新账单',
      body: const Text(
        '云端已删除这条记录。重建后会按一笔新账单重新创建并计入账户余额，原对比记录仍保留 90 天可供核对。',
      ),
    );
    if (!ok) return;
    setState(() => _resolvingTicketId = ticket.id);
    try {
      await widget.controller.recreateGoneTicket(ticket);
      if (mounted) setState(() => _bannerNotice = null);
    } on SyncApiException catch (e) {
      if (mounted) {
        setState(() => _bannerNotice = humanizeApiError(e.code, e.message));
      }
    } on Object {
      if (mounted) {
        setState(() => _bannerNotice = '重建记录失败，请检查关联账户或分类后重试。');
      }
    } finally {
      if (mounted) setState(() => _resolvingTicketId = null);
    }
  }

  Future<void> _handleDiscardGone(SyncConflict ticket) async {
    if (_resolvingTicketId != null) return;
    final ok = await showCriticalConfirmDialog(
      context,
      title: '放弃这条本机修改？',
      confirmLabel: '放弃并清理记录',
      body: const Text('云端已删除这条记录。放弃后将移除本机的对应修改，原对比记录仍保留 90 天可供核对。'),
    );
    if (!ok) return;
    setState(() => _resolvingTicketId = ticket.id);
    try {
      await widget.controller.discardGoneTicket(ticket);
      if (mounted) setState(() => _bannerNotice = null);
    } on SyncApiException catch (e) {
      if (mounted) {
        setState(() => _bannerNotice = humanizeApiError(e.code, e.message));
      }
    } on Object {
      if (mounted) {
        setState(() => _bannerNotice = '清理失败，请稍后重试');
      }
    } finally {
      if (mounted) setState(() => _resolvingTicketId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        final open = c.openConflicts;
        final history = c.historyConflicts;
        final bookName = c.currentBook?.name ?? '当前账本';
        final tickets = _tabIndex == 0 ? open : history;
        final isHistory = _tabIndex == 1;

        return Scaffold(
          backgroundColor: t.canvas,
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                // 顶栏：返回方钮 + 冲突与合并 + 当前账本胶囊
                Row(
                  children: [
                    Tooltip(
                      message: '返回',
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
                          child: Icon(
                            Icons.arrow_back_rounded,
                            size: 20,
                            color: t.ink,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text('冲突与合并', style: t.headlineMd)),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: t.surface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: t.ink,
                          width: TreazureTheme.strokeHairline,
                        ),
                      ),
                      child: Text(bookName, style: t.labelSm),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // 分段胶囊：待确认 (N) / 合并记录 (M)
                TreazureSlidingSegment<int>(
                  value: _tabIndex,
                  onChanged: (next) => setState(() => _tabIndex = next),
                  backgroundColor: t.surfaceSunken,
                  borderColor: t.ink,
                  itemPadding: const EdgeInsets.symmetric(vertical: 9),
                  textStyle: t.labelMd,
                  options: [
                    TreazureSlidingSegmentOption<int>(
                      value: 0,
                      label: '待确认 (${open.length})',
                      activeColor: t.mint,
                      activeTextColor: t.onAccentInk,
                      inactiveTextColor: t.inkSoft,
                    ),
                    TreazureSlidingSegmentOption<int>(
                      value: 1,
                      label: '合并记录 (${history.length})',
                      activeColor: t.mint,
                      activeTextColor: t.onAccentInk,
                      inactiveTextColor: t.inkSoft,
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                if (_bannerNotice != null)
                  StickyBanner(
                    title: _bannerNotice!,
                    accentColor: t.butter,
                    icon: Icons.info_outline,
                    actionLabel: '知道了',
                    onAction: () => setState(() => _bannerNotice = null),
                  ),

                if (tickets.isEmpty)
                  TactileCard(
                    radius: TreazureTheme.radiusXl,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const YayaGuardIllustration(
                          scene: YayaScene.calmEmpty,
                          width: 96,
                          height: 72,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          isHistory ? '近 90 天暂无历史合并记录' : '太棒了，所有账单都已对齐',
                          style: t.headlineSm,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isHistory
                              ? '已合并或因账本还原失效的对比记录会保留 90 天方便查账'
                              : '没有需要你二选一确认的冲突账单',
                          style: t.bodySm,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                else
                  for (final ticket in tickets)
                    _buildTicketSection(context, ticket, isHistory: isHistory),

                // 底部 90 天留底说明卡
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: t.surfaceSunken,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: t.divider),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.history_rounded, size: 19, color: t.inkSoft),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('合并后仍可核对', style: t.labelMd),
                            const SizedBox(height: 2),
                            Text(
                              '双方版本会在「合并记录」中保留 90 天。',
                              style: t.bodySm,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTicketSection(
    BuildContext context,
    SyncConflict ticket, {
    required bool isHistory,
  }) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;

    final localMap = _decodeMap(ticket.localRowJson);
    final serverMap = ticket.serverRowJson == null
        ? null
        : _decodeMap(ticket.serverRowJson!);
    final diffFields = _decodeStringList(ticket.diffFieldsJson);

    final isSkeleton =
        ticket.entity == 'books' ||
        ticket.entity == 'accounts' ||
        ticket.entity == 'categories';
    final isGone =
        ticket.kind == ConflictKind.gone || ticket.serverConflictId == null;
    final isInvalidated = ticket.state == ConflictState.invalidated;
    final canAct =
        !isHistory &&
        !isInvalidated &&
        !c.isReadOnlyBook &&
        (!isSkeleton || c.isOwner);

    final remoteActor = ticket.remoteActorName ?? '其他成员';
    final remoteTime = ticket.remoteUpdatedAtMs == null
        ? '云端最新版本'
        : formatMonthDayTime(ticket.remoteUpdatedAtMs!);

    final noteTitle =
        (localMap['note'] as String?)?.trim().isNotEmpty == true
        ? '${localMap['note']}'
        : ((serverMap?['note'] as String?)?.trim().isNotEmpty == true
              ? '${serverMap!['note']}'
              : ((localMap['name'] as String?) ?? '账单冲突'));

    final currency = _currencyForAccount(localMap['account_id']);
    final localAmt = localMap['amount'];
    final serverAmt = serverMap?['amount'];
    final combinedTotal = (localAmt is int && serverAmt is int)
        ? formatMoney(localAmt + serverAmt, currency: currency)
        : null;
    final resolving = _resolvingTicketId == ticket.id;

    final summaryBg = isHistory || isInvalidated
        ? t.readOnlySurface
        : (t.isDark ? t.surface : const Color(0xFFFBF0B2));

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. 奶油黄冲突摘要头卡（带右上角嘿咻探头）
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                TactileCard(
                  radius: TreazureTheme.radiusXl,
                  backgroundColor: summaryBg,
                  readOnly: isHistory || isInvalidated,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: t.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: t.ink,
                                width: TreazureTheme.strokeHairline,
                              ),
                            ),
                            child: Icon(
                              isSkeleton
                                  ? Icons.tune_rounded
                                  : Icons.receipt_long_outlined,
                              size: 20,
                              color: t.ink,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  noteTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.headlineSm,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${formatMonthDayTime(ticket.openedAtMs)}  ·  ${isSkeleton ? '账本设置/分类冲突' : '两个版本需要确认'}',
                                  style: t.bodySm,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        isInvalidated
                            ? '账本已还原，原有对比记录保留（不可再直接合并）。'
                            : (isHistory
                                  ? '已由 ${ticket.resolvedByName ?? c.currentDisplayName} 处理 · 合并记录 90 天内可查账。'
                                  : (isGone
                                        ? '这条记录在云端已被删除，请选择重建或放弃本机修改。'
                                        : '两人同时修改了部分内容，请核对后再合并。')),
                        style: t.bodySm.copyWith(color: t.inkSoft),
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
                      width: 36,
                      height: 30,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 2. 统一双列并排对比白卡
          TactileCard(
            radius: TreazureTheme.radiusXl,
            readOnly: isHistory || isInvalidated,
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: _versionColumn(
                        context,
                        pillLabel: '我的版本',
                        pillColor: t.mint,
                        meta: '${c.currentDisplayName} · 本机修改',
                        rowMap: localMap,
                        diffFields: diffFields,
                        actionButton: canAct && !isGone
                            ? TactileButton(
                                key: Key('conflict_keep_mine_${ticket.id}'),
                                label: '采用我的',
                                compact: true,
                                expanded: true,
                                onPressed: resolving
                                    ? null
                                    : () => _handleResolve(
                                        ticket,
                                        resolution: ConflictResolution
                                            .keepIncoming,
                                        keepBoth: false,
                                      ),
                              )
                            : null,
                      ),
                    ),
                  ),
                  VerticalDivider(width: 1, thickness: 1, color: t.divider),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: serverMap == null
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                StatusPill(
                                  label: '云端版本',
                                  accentColor: t.coralSoft,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '对方版本（$remoteActor）',
                                  textAlign: TextAlign.center,
                                  style: t.bodySm.copyWith(color: t.coralInk),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  '云端已被删除，无法直接覆盖回原记录',
                                  textAlign: TextAlign.center,
                                  style: t.bodySm.copyWith(color: t.coralInk),
                                ),
                              ],
                            )
                          : _versionColumn(
                              context,
                              pillLabel: '云端版本',
                              pillColor: t.lavenderSoft,
                              meta: '对方版本（$remoteActor） · $remoteTime',
                              rowMap: serverMap,
                              diffFields: diffFields,
                              actionButton: canAct && !isGone
                                  ? TactileButton(
                                      key: Key(
                                        'conflict_keep_server_${ticket.id}',
                                      ),
                                      label: '采用云端',
                                      compact: true,
                                      expanded: true,
                                      variant: TactileButtonVariant.secondary,
                                      onPressed: resolving
                                          ? null
                                          : () => _handleResolve(
                                              ticket,
                                              resolution:
                                                  ConflictResolution
                                                  .keepServer,
                                              keepBoth: false,
                                            ),
                                    )
                                  : null,
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (!canAct && isSkeleton && !isHistory && !isInvalidated) ...[
            const SizedBox(height: 8),
            Text(
              '账本账户、分类等结构类修改只有账本所有者可以处理，你当前为只读查看。',
              style: t.bodySm.copyWith(color: t.readOnlyInk),
            ),
          ],

          // 3. 底部操作按钮：两个都保留 / GONE 重建与放弃
          if (canAct) ...[
            const SizedBox(height: 12),
            if (isGone) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (ticket.entity == 'transactions')
                    TactileButton(
                      key: Key('conflict_recreate_${ticket.id}'),
                      label: resolving ? '处理中…' : '保留修改并作为新账单重建',
                      compact: true,
                      onPressed: resolving
                          ? null
                          : () => _handleRecreateGone(ticket),
                    ),
                  TactileButton(
                    key: Key('conflict_discard_${ticket.id}'),
                    label: '确认一并删除（放弃本地）',
                    compact: true,
                    variant: TactileButtonVariant.danger,
                    onPressed: resolving
                        ? null
                        : () => _handleDiscardGone(ticket),
                  ),
                ],
              ),
            ] else if (ticket.entity == 'transactions') ...[
              TactileButton(
                key: Key('conflict_keep_both_${ticket.id}'),
                label: '两个都保留',
                icon: Icons.library_add_outlined,
                variant: TactileButtonVariant.secondary,
                expanded: true,
                onPressed: resolving
                    ? null
                    : () => _handleResolve(
                        ticket,
                        resolution: ConflictResolution.keepIncoming,
                        keepBoth: true,
                      ),
              ),
              if (combinedTotal != null) ...[
                const SizedBox(height: 6),
                Text(
                  '将记为两笔账单，合计 $combinedTotal。',
                  style: t.labelSm.copyWith(color: t.inkSoft),
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ],
        ],
      ),
    );
  }

  Widget _versionColumn(
    BuildContext context, {
    required String pillLabel,
    required Color pillColor,
    required String meta,
    required Map<String, Object?> rowMap,
    required List<String> diffFields,
    Widget? actionButton,
  }) {
    final t = TreazureTheme.of(context);
    final rowCurrency = _currencyForAccount(rowMap['account_id']);
    final displayFields = [
      if (rowMap.containsKey('amount')) 'amount',
      if (rowMap.containsKey('to_amount') && rowMap['to_amount'] != null)
        'to_amount',
      if (rowMap.containsKey('note')) 'note',
      if (rowMap.containsKey('name')) 'name',
      if (rowMap.containsKey('is_deleted')) 'is_deleted',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: BoxDecoration(
              color: pillColor,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: t.ink,
                width: TreazureTheme.strokeHairline,
              ),
            ),
            child: Text(
              pillLabel,
              style: t.labelSm.copyWith(color: t.onAccentInk),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          meta,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: t.bodySm,
        ),
        const SizedBox(height: 10),
        Divider(height: 1, color: t.divider),
        const SizedBox(height: 10),
        for (final field in displayFields)
          _buildFieldBlock(
            t,
            field: field,
            value: rowMap[field],
            highlighted: diffFields.contains(field),
            currency: rowCurrency,
          ),
        if (actionButton != null) ...[
          const Spacer(),
          const SizedBox(height: 10),
          actionButton,
        ],
      ],
    );
  }

  Widget _buildFieldBlock(
    TreazureTheme t, {
    required String field,
    required Object? value,
    required bool highlighted,
    String? currency,
  }) {
    final resolvedCurrency = currency ?? 'CNY';
    final isAmount = field == 'amount' || field == 'to_amount';
    String display;
    if (isAmount && value is int) {
      display = formatMoney(value, currency: resolvedCurrency);
    } else if (field == 'is_deleted') {
      final del = value == true || value == 1;
      display = del ? '已删除' : '正常保留';
    } else {
      display = '${value ?? '（无）'}';
      if (display.isEmpty) display = '（空）';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: highlighted ? t.butter.withValues(alpha: 0.45) : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Text(
            conflictFieldLabel(field),
            textAlign: TextAlign.center,
            style: t.labelSm.copyWith(color: t.inkSoft),
          ),
          const SizedBox(height: 3),
          Text(
            display,
            textAlign: TextAlign.center,
            softWrap: true,
            style: (isAmount ? t.headlineMd : t.labelLg).copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Map<String, Object?> _decodeMap(String raw) {
    try {
      final d = jsonDecode(raw);
      if (d is Map) return d.map((k, v) => MapEntry('$k', v));
    } on Object {
      // ignore
    }
    return const {};
  }

  List<String> _decodeStringList(String raw) {
    try {
      final d = jsonDecode(raw);
      if (d is List) return [for (final i in d) '$i'];
    } on Object {
      // ignore
    }
    return const [];
  }
}
