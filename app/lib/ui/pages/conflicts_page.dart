/// 待处理冲突列表、并排 Diff 合并与 90 天合并历史（v1-11 / v1-12 / v1-13）。
///
/// 覆盖：
/// - 「我的版本 vs 对方版本（带成员昵称 + 修改时间）」并排对比与差异字段奶油黄高亮
/// - 三选一：「采用我的 / 采用云端 / 两个都保留（选前明确提示会变成两笔账单）」
/// - 覆盖他人修改二次确认；409 冲突集变化时刷新重确认（绝不自动重试）
/// - 删除 vs 修改（GONE）提供「换新记录重建 / 放弃」
/// - 已还原失效工单只读留底；账本骨架类冲突仅所有者可操作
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
import '../widgets/tactile_components.dart';
import '../widgets/yaya_illustrations.dart';

class ConflictsPage extends StatefulWidget {
  const ConflictsPage({super.key, required this.controller});

  final TreazureController controller;

  @override
  State<ConflictsPage> createState() => _ConflictsPageState();
}

class _ConflictsPageState extends State<ConflictsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  String? _bannerNotice;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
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
    }
  }

  Future<void> _handleRecreateGone(SyncConflict ticket) async {
    try {
      await widget.controller.recreateGoneTicket(ticket);
      if (mounted) setState(() => _bannerNotice = null);
    } on Object {
      if (mounted) {
        setState(() => _bannerNotice = '重建记录失败，请检查关联账户或分类后重试。');
      }
    }
  }

  Future<void> _handleDiscardGone(SyncConflict ticket) async {
    final ok = await showCriticalConfirmDialog(
      context,
      title: '放弃这条本机修改？',
      confirmLabel: '放弃并清理记录',
      body: const Text('云端已删除这条记录。放弃后将移除本机的对应修改，原对比记录仍保留 90 天可供核对。'),
    );
    if (!ok) return;
    try {
      await widget.controller.discardGoneTicket(ticket);
      if (mounted) setState(() => _bannerNotice = null);
    } on Object catch (e) {
      if (mounted) setState(() => _bannerNotice = e.toString());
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

        return Scaffold(
          appBar: AppBar(
            title: const Text('待处理冲突与合并'),
            bottom: TabBar(
              controller: _tabs,
              tabs: [
                Tab(text: '待确认 (${open.length})'),
                Tab(text: '合并记录 (${history.length})'),
              ],
            ),
          ),
          body: Column(
            children: [
              if (_bannerNotice != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: StickyBanner(
                    title: _bannerNotice!,
                    accentColor: t.butter,
                    icon: Icons.info_outline,
                    actionLabel: '知道了',
                    onAction: () => setState(() => _bannerNotice = null),
                  ),
                ),
              Expanded(
                child: TabBarView(
                  controller: _tabs,
                  children: [
                    _buildList(context, open, isHistory: false),
                    _buildList(context, history, isHistory: true),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildList(
    BuildContext context,
    List<SyncConflict> tickets, {
    required bool isHistory,
  }) {
    final t = TreazureTheme.of(context);
    if (tickets.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(TreazureTheme.spaceLg),
          child: TactileCard(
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
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(TreazureTheme.spaceMd),
      itemCount: tickets.length,
      itemBuilder: (context, index) =>
          _buildTicketCard(context, tickets[index], isHistory: isHistory),
    );
  }

  Widget _buildTicketCard(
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

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TactileCard(
        readOnly: isHistory || isInvalidated,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                StatusPill(
                  label: isGone
                      ? '云端已被删除'
                      : (isInvalidated
                            ? '账本已还原（只读留底）'
                            : (isHistory ? '已合并' : '两个版本需要确认')),
                  accentColor: isGone
                      ? t.coralSoft
                      : (isInvalidated || isHistory
                            ? t.readOnlySurface
                            : t.butter),
                  readOnly: isInvalidated || isHistory,
                ),
                const SizedBox(width: 8),
                if (isSkeleton)
                  StatusPill(
                    label: '账本设置/分类冲突',
                    accentColor: t.lavenderSoft,
                  ),
                const Spacer(),
                Text(
                  formatMonthDayTime(ticket.openedAtMs),
                  style: t.bodySm,
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (isInvalidated) ...[
              Text(
                '账本已还原，原有对比记录保留（不可再直接合并）',
                style: t.labelLg.copyWith(color: t.readOnlyInk),
              ),
              const SizedBox(height: 8),
            ] else if (isHistory) ...[
              Text(
                '已由 ${ticket.resolvedByName ?? c.currentDisplayName} 处理 · 合并记录 90 天内可查账',
                style: t.bodySm,
              ),
              const SizedBox(height: 8),
            ],

            // 并排对比卡（v1-11 / v1-12）
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _versionColumn(
                      context,
                      title: '我的版本（${c.currentDisplayName}）',
                      subtitle: '本机修改',
                      rowMap: localMap,
                      diffFields: diffFields,
                      accentColor: t.mint.withValues(alpha: 0.2),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: serverMap == null
                        ? Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: t.coralSoft,
                              borderRadius: BorderRadius.circular(
                                TreazureTheme.radiusMd,
                              ),
                              border: Border.all(
                                color: t.coralInk,
                                width: TreazureTheme.strokeHairline,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '对方版本（$remoteActor）',
                                  style: t.labelMd.copyWith(color: t.coralInk),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '云端已被删除，无法直接覆盖回原记录',
                                  style: t.bodySm.copyWith(color: t.coralInk),
                                ),
                              ],
                            ),
                          )
                        : _versionColumn(
                            context,
                            title: '对方版本（$remoteActor）',
                            subtitle: remoteTime,
                            rowMap: serverMap,
                            diffFields: diffFields,
                            accentColor: t.lavenderSoft.withValues(alpha: 0.35),
                          ),
                  ),
                ],
              ),
            ),

            if (!canAct && isSkeleton && !isHistory && !isInvalidated) ...[
              const SizedBox(height: 10),
              Text(
                '账本账户、分类等结构类修改只有账本所有者可以处理，你当前为只读查看。',
                style: t.bodySm.copyWith(color: t.readOnlyInk),
              ),
            ],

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
                        label: '保留修改并作为新账单重建',
                        compact: true,
                        onPressed: () => _handleRecreateGone(ticket),
                      ),
                    TactileButton(
                      key: Key('conflict_discard_${ticket.id}'),
                      label: '确认一并删除（放弃本地）',
                      compact: true,
                      variant: TactileButtonVariant.danger,
                      onPressed: () => _handleDiscardGone(ticket),
                    ),
                  ],
                ),
              ] else ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    TactileButton(
                      key: Key('conflict_keep_mine_${ticket.id}'),
                      label: '采用我的',
                      compact: true,
                      onPressed: () => _handleResolve(
                        ticket,
                        resolution: ConflictResolution.keepIncoming,
                        keepBoth: false,
                      ),
                    ),
                    TactileButton(
                      key: Key('conflict_keep_server_${ticket.id}'),
                      label: '采用云端',
                      compact: true,
                      variant: TactileButtonVariant.secondary,
                      onPressed: () => _handleResolve(
                        ticket,
                        resolution: ConflictResolution.keepServer,
                        keepBoth: false,
                      ),
                    ),
                    if (ticket.entity == 'transactions')
                      TactileButton(
                        key: Key('conflict_keep_both_${ticket.id}'),
                        label: '两个都保留（变两笔）',
                        compact: true,
                        variant: TactileButtonVariant.butter,
                        onPressed: () => _handleResolve(
                          ticket,
                          resolution: ConflictResolution.keepIncoming,
                          keepBoth: true,
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _versionColumn(
    BuildContext context, {
    required String title,
    required String subtitle,
    required Map<String, Object?> rowMap,
    required List<String> diffFields,
    required Color accentColor,
  }) {
    final t = TreazureTheme.of(context);
    final displayFields = [
      if (rowMap.containsKey('amount')) 'amount',
      if (rowMap.containsKey('to_amount') && rowMap['to_amount'] != null)
        'to_amount',
      if (rowMap.containsKey('note')) 'note',
      if (rowMap.containsKey('name')) 'name',
      if (rowMap.containsKey('is_deleted')) 'is_deleted',
    ];

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: accentColor,
        borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
        border: Border.all(
          color: t.ink,
          width: TreazureTheme.strokeHairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: t.labelMd),
          Text(subtitle, style: t.bodySm),
          const SizedBox(height: 8),
          for (final field in displayFields)
            _buildFieldRow(
              t,
              field: field,
              value: rowMap[field],
              highlighted: diffFields.contains(field),
            ),
        ],
      ),
    );
  }

  Widget _buildFieldRow(
    TreazureTheme t, {
    required String field,
    required Object? value,
    required bool highlighted,
  }) {
    final currency = widget.controller.currentBook?.currency ?? 'CNY';
    String display;
    if ((field == 'amount' || field == 'to_amount') && value is int) {
      display = formatMoney(value, currency: currency);
    } else if (field == 'is_deleted') {
      final del = value == true || value == 1;
      display = del ? '已删除' : '正常保留';
    } else {
      display = '${value ?? '（无）'}';
      if (display.isEmpty) display = '（空）';
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: highlighted ? t.butter : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            conflictFieldLabel(field),
            style: t.labelSm.copyWith(
              color: highlighted ? t.onAccentInk : t.inkSoft,
            ),
          ),
          Text(
            display,
            softWrap: true,
            style: t.labelMd.copyWith(
              color: highlighted ? t.onAccentInk : t.ink,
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
