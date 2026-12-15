/// 极速记一笔与账单详情编辑（核心-2 / P0-2 / v1-02）。
///
/// 硬规则：
/// - 全链路使用整数最小货币单位（禁用 `double`）与自定义贴纸数字键盘；
/// - 顶部三段切换带移动的罗小黑猫耳，支持支出 / 收入 / 转账（含跨币种双金额）；
/// - 4 列糖果色一级分类 + 横向二级子分类胶囊 + 小票/AI标签/定位写入 `metadataJson`；
/// - 冲突冻结行（`syncStatus == 2`）与只读副本禁止直接编辑并给出引导；
/// - 删除他人账单前弹出强确认提示。
library;

import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../data/local/app_database.dart';
import '../../domain/ledger/ledger_exceptions.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/money.dart';
import '../../domain/sync/app_terminology.dart';
import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';
import '../widgets/luo_xiaohei_assets.dart';
import '../widgets/money_widgets.dart';
import '../widgets/tactile_components.dart';
import '../widgets/treazure_plugins.dart';
import 'categories_page.dart';

class TransactionEditorPage extends StatefulWidget {
  const TransactionEditorPage({
    super.key,
    required this.controller,
    this.existing,
    this.duplicateFrom,
    this.initialTxType,
    this.onOpenConflict,
  });

  final TreazureController controller;
  final LedgerTransaction? existing;
  final LedgerTransaction? duplicateFrom;
  final int? initialTxType;
  final VoidCallback? onOpenConflict;

  @override
  State<TransactionEditorPage> createState() => _TransactionEditorPageState();
}

class _TransactionEditorPageState extends State<TransactionEditorPage> {
  late int _txType;
  String? _accountId;
  String? _toAccountId;
  String? _categoryId;
  String? _selectedParentId;
  bool _showAllCategories = false;
  late DateTime _occurredAt;
  late TextEditingController _noteCtrl;

  final ValueNotifier<String> _rawAmountNotifier = ValueNotifier<String>('');
  final ValueNotifier<String> _rawToAmountNotifier = ValueNotifier<String>('');
  final ValueNotifier<bool> _editingToAmountNotifier = ValueNotifier<bool>(
    false,
  );
  final ValueNotifier<String?> _errorNotifier = ValueNotifier<String?>(null);
  int _modeDirection = 1;
  String? _receipt;
  List<String> _tags = [];
  String? _location;
  bool _saving = false;

  String get _rawAmount => _rawAmountNotifier.value;
  set _rawAmount(String v) => _rawAmountNotifier.value = v;
  String get _rawToAmount => _rawToAmountNotifier.value;
  set _rawToAmount(String v) => _rawToAmountNotifier.value = v;
  bool get _editingToAmount => _editingToAmountNotifier.value;
  set _editingToAmount(bool v) => _editingToAmountNotifier.value = v;
  set _errorText(String? v) => _errorNotifier.value = v;

  @override
  void initState() {
    super.initState();
    final src = widget.existing ?? widget.duplicateFrom;
    final activeAccs = widget.controller.activeAccounts;
    _txType = src?.txType ?? widget.initialTxType ?? TxType.expense;
    _accountId =
        src?.accountId ?? (activeAccs.isNotEmpty ? activeAccs.first.id : null);
    _toAccountId =
        src?.toAccountId ?? (activeAccs.length > 1 ? activeAccs[1].id : null);
    _categoryId = src?.categoryId;
    _occurredAt = widget.existing != null
        ? DateTime.fromMillisecondsSinceEpoch(widget.existing!.occurredAtMs)
        : DateTime.now();
    _noteCtrl = TextEditingController(text: src?.note ?? '');

    if (src != null) {
      final acc = _findAccount(src.accountId);
      final toAcc = src.toAccountId == null
          ? null
          : _findAccount(src.toAccountId!);
      _rawAmount = minorUnitsToEditableString(
        src.amount,
        currency: acc?.currency ?? 'CNY',
      );
      if (src.toAmount != null) {
        _rawToAmount = minorUnitsToEditableString(
          src.toAmount!,
          currency: toAcc?.currency ?? (acc?.currency ?? 'CNY'),
        );
      }
      _loadMetadata(src.metadataJson);
    }
    _syncCategorySelection();
  }

  void _loadMetadata(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final r = decoded['receipt'];
        if (r is String && r.trim().isNotEmpty) _receipt = r.trim();
        final t = decoded['tags'];
        if (t is List) {
          _tags = t.map((e) => '$e').where((e) => e.trim().isNotEmpty).toList();
        }
        final loc = decoded['location'];
        if (loc is String && loc.trim().isNotEmpty) _location = loc.trim();
      }
    } on Object {
      // ignore invalid json
    }
  }

  void _syncCategorySelection() {
    if (_txType == TxType.transfer) return;
    final c = widget.controller;
    final catTxType = _txType == TxType.income
        ? CategoryTxType.income
        : CategoryTxType.expense;
    final top = c.topCategoriesForTxType(catTxType);
    if (_categoryId != null) {
      final match = c.categoryById(_categoryId);
      if (match != null && !match.isDeleted && match.txType == catTxType) {
        _selectedParentId = match.parentId ?? match.id;
        return;
      }
    }
    if (top.isNotEmpty) {
      _selectedParentId = top.first.id;
      final children = c.subCategoriesOf(top.first.id);
      _categoryId = children.isNotEmpty ? children.first.id : top.first.id;
    } else {
      final fallback = c.activeCategories
          .where((cat) => cat.txType == catTxType)
          .firstOrNull;
      _selectedParentId = fallback?.id;
      _categoryId = fallback?.id;
    }
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    _rawAmountNotifier.dispose();
    _rawToAmountNotifier.dispose();
    _editingToAmountNotifier.dispose();
    _errorNotifier.dispose();
    super.dispose();
  }

  Account? _findAccount(String? id) => widget.controller.accountById(id);

  bool get _isCrossCurrencyTransfer {
    if (_txType != TxType.transfer) return false;
    final from = _findAccount(_accountId);
    final to = _findAccount(_toAccountId);
    return from != null && to != null && from.currency != to.currency;
  }

  Future<void> _pickDateTime() async {
    final picked = await showTreazureDateTimePicker(
      context,
      initialDateTime: _occurredAt,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _occurredAt = picked;
    });
  }

  Future<void> _pickAccount({required bool isTarget}) async {
    final activeAccs = widget.controller.activeAccounts;
    final current = isTarget ? _toAccountId : _accountId;
    final selected = await showTreazureModalSheet<String>(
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
                  Text(isTarget ? '选择转入账户' : '选择账户', style: t.headlineMd),
                  const SizedBox(height: 8),
                  for (final acc in activeAccs)
                    ListTile(
                      leading: Icon(
                        Icons.account_balance_wallet_outlined,
                        color: t.ink,
                      ),
                      title: Text('${acc.name} (${acc.currency})'),
                      trailing: acc.id == current
                          ? Icon(Icons.check_circle_rounded, color: t.mintInk)
                          : null,
                      onTap: () => Navigator.of(ctx).pop(acc.id),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (selected == null || !mounted) return;
    setState(() {
      if (isTarget) {
        _toAccountId = selected;
      } else {
        _accountId = selected;
      }
      _errorText = null;
    });
  }

  Future<void> _editReceipt() async {
    final ctrl = TextEditingController(text: _receipt ?? '');
    final res = await showTreazureDialog<String?>(
      context: context,
      builder: (ctx) {
        final t = TreazureTheme.of(ctx);
        return AlertDialog(
          backgroundColor: t.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TreazureTheme.radiusXl),
            side: BorderSide(color: t.ink, width: TreazureTheme.strokeRegular),
          ),
          title: Text('小票编号或凭证说明', style: t.headlineMd),
          content: TextField(
            controller: ctrl,
            decoration: const InputDecoration(
              labelText: '小票信息（留空清除）',
              hintText: '例如：1张小票 · 发票号 #8821',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(null),
              child: const Text('取消'),
            ),
            TactileButton(
              label: '保存小票',
              compact: true,
              onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            ),
          ],
        );
      },
    );
    if (res == null || !mounted) return;
    setState(() => _receipt = res.isEmpty ? null : res);
  }

  Future<void> _editTags() async {
    const presetTags = ['工作日常', '报销', '请客', '必备囤货', '固定支出', '旅行'];
    final temp = Set<String>.from(_tags);
    final customCtrl = TextEditingController();
    final saved = await showTreazureModalSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final t = TreazureTheme.of(ctx);
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
              ),
              child: TactileCard(
                radius: TreazureTheme.radiusXl,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('AI 智能标签', style: t.headlineMd),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final tag in {...presetTags, ...temp})
                          FilterChip(
                            label: Text('#$tag'),
                            selected: temp.contains(tag),
                            onSelected: (v) => setSheetState(() {
                              if (v) {
                                temp.add(tag);
                              } else {
                                temp.remove(tag);
                              }
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: customCtrl,
                            decoration: const InputDecoration(
                              labelText: '添加自定义标签',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TactileButton(
                          label: '加入',
                          compact: true,
                          variant: TactileButtonVariant.butter,
                          onPressed: () {
                            final v = customCtrl.text.trim();
                            if (v.isNotEmpty) {
                              setSheetState(() {
                                temp.add(v);
                                customCtrl.clear();
                              });
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TactileButton(
                      label: '完成标签选择',
                      expanded: true,
                      onPressed: () => Navigator.of(ctx).pop(temp.toList()),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    if (saved == null || !mounted) return;
    setState(() => _tags = saved);
  }

  Future<void> _editLocation() async {
    final ctrl = TextEditingController(text: _location ?? '');
    final res = await showTreazureDialog<String?>(
      context: context,
      builder: (ctx) {
        final t = TreazureTheme.of(ctx);
        return AlertDialog(
          backgroundColor: t.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TreazureTheme.radiusXl),
            side: BorderSide(color: t.ink, width: TreazureTheme.strokeRegular),
          ),
          title: Text('消费地点标注', style: t.headlineMd),
          content: TextField(
            controller: ctrl,
            decoration: const InputDecoration(
              labelText: '地点名称（留空清除）',
              hintText: '例如：静安嘉里中心 / 公司食堂',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(null),
              child: const Text('取消'),
            ),
            TactileButton(
              label: '保存定位',
              compact: true,
              onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            ),
          ],
        );
      },
    );
    if (res == null || !mounted) return;
    setState(() => _location = res.isEmpty ? null : res);
  }

  Future<void> _save() async {
    final c = widget.controller;
    if (c.isReadOnlyBook) return;
    if (widget.existing?.syncStatus == SyncStatus.conflict) return;

    final fromAcc = _findAccount(_accountId);
    if (fromAcc == null) {
      _errorText = '请先选择一个账户';
      return;
    }

    final amount = evaluateAmountExpression(
      _rawAmount,
      currency: fromAcc.currency,
    );
    if (amount == null || amount <= 0) {
      _errorText = '请输入大于 0 的金额';
      return;
    }
    if (amount > kMaxAmount) {
      _errorText = '单笔金额不能超过上限，请核对位数';
      return;
    }

    int? toAmount;
    if (_txType == TxType.transfer) {
      if (_toAccountId == null) {
        _errorText = '请选择转入账户';
        return;
      }
      if (_toAccountId == _accountId) {
        _errorText = '转入账户不能与转出账户相同';
        return;
      }
      if (_isCrossCurrencyTransfer) {
        final toAcc = _findAccount(_toAccountId);
        toAmount = evaluateAmountExpression(
          _rawToAmount,
          currency: toAcc?.currency ?? 'CNY',
        );
        if (toAmount == null || toAmount <= 0) {
          _errorText = '跨币种转账请同时输入转入账户实收金额';
          return;
        }
        if (toAmount > kMaxAmount) {
          _errorText = '转入金额超过上限';
          return;
        }
      }
    }

    final metaPatch = <String, Object?>{
      'receipt': _receipt,
      'tags': _tags.isEmpty ? null : _tags,
      'location': _location,
    };

    setState(() {
      _saving = true;
      _errorText = null;
    });

    try {
      final noteText = _noteCtrl.text.trim();
      final ex = widget.existing;
      if (ex == null) {
        await c.createTransaction(
          accountId: _accountId!,
          txType: _txType,
          amount: amount,
          occurredAtMs: _occurredAt.toUtc().millisecondsSinceEpoch,
          toAccountId: _txType == TxType.transfer ? _toAccountId : null,
          categoryId: _txType == TxType.transfer ? null : _categoryId,
          toAmount: toAmount,
          note: noteText.isEmpty ? null : noteText,
          metadataPatch: metaPatch,
        );
      } else {
        await c.updateTransaction(
          ex.id,
          accountId: _accountId,
          txType: _txType,
          amount: amount,
          occurredAtMs: _occurredAt.toUtc().millisecondsSinceEpoch,
          toAccountId: _txType == TxType.transfer ? _toAccountId : null,
          clearToAccount: _txType != TxType.transfer,
          categoryId: _txType == TxType.transfer ? null : _categoryId,
          clearCategory: _txType == TxType.transfer || _categoryId == null,
          toAmount: toAmount,
          clearToAmount: !_isCrossCurrencyTransfer,
          note: noteText.isEmpty ? null : noteText,
          clearNote: noteText.isEmpty,
          metadataPatch: metaPatch,
        );
      }
      if (mounted) {
        showTreazureToast(context, ex == null ? '已保存这笔账' : '已更新这笔账');
        Navigator.of(context).pop(true);
      }
    } on LedgerValidationException catch (e) {
      if (mounted) _errorText = e.message;
    } on InsufficientRoleException {
      if (mounted) _errorText = kOwnerOnlyReasonText;
    } on Object catch (e) {
      if (mounted) _errorText = e.toString();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  static int _typeOrder(int txType) => switch (txType) {
    TxType.expense => 0,
    TxType.income => 1,
    _ => 2,
  };

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;
    final ex = widget.existing;
    final isConflictFrozen = ex?.syncStatus == SyncStatus.conflict;
    final readOnly = c.isReadOnlyBook || isConflictFrozen;

    final fromAcc = _findAccount(_accountId);
    final toAcc = _findAccount(_toAccountId);

    final catTxType = _txType == TxType.income
        ? CategoryTxType.income
        : CategoryTxType.expense;
    final topCats = c.topCategoriesForTxType(catTxType);
    final subCats = c.subCategoriesOf(_selectedParentId);
    final activeParent = _selectedParentId == null
        ? null
        : c.categoryById(_selectedParentId);
    final activeLeaf = _categoryId == null ? null : c.categoryById(_categoryId);
    final categoryLabel = activeParent == null
        ? '未选择分类'
        : (activeLeaf != null && activeLeaf.id != activeParent.id
              ? '${activeParent.name} · ${activeLeaf.name}'
              : activeParent.name);

    final dateText =
        '${_occurredAt.month}月${_occurredAt.day}日 ${_occurredAt.hour.toString().padLeft(2, '0')}:${_occurredAt.minute.toString().padLeft(2, '0')}';

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // 1. 顶部栏：✕ 方钮 + 带平滑滑行罗小黑猫耳三段切换 + 账本胶囊
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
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
                      child: Icon(Icons.close_rounded, color: t.ink, size: 20),
                    ),
                  ),
                  const Spacer(),
                  _CatEarTypeToggle(
                    selectedType: _txType,
                    enabled: !readOnly,
                    onChanged: (nextType) {
                      if (nextType == _txType) return;
                      _editingToAmount = false;
                      _errorText = null;
                      setState(() {
                        _modeDirection =
                            _typeOrder(nextType) >= _typeOrder(_txType)
                            ? 1
                            : -1;
                        _txType = nextType;
                        _syncCategorySelection();
                      });
                    },
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: t.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: t.ink,
                        width: TreazureTheme.strokeRegular,
                      ),
                      boxShadow: t.hardSm,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 92),
                      child: Text(
                        c.currentBook?.name ?? '账本',
                        style: t.labelMd,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 2. 中部滚动区（支出 / 收入 / 转账之间连贯方向性切换；输入数字零分类网格重绘）
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (isConflictFrozen)
                      StickyBanner(
                        title: '这笔账单有两个版本待确认，暂时不能直接修改',
                        subtitle: '请先去并排对比页面选定保留版本，避免把别人的修改覆盖掉。',
                        accentColor: t.butter,
                        icon: Icons.compare_arrows_rounded,
                        actionLabel: '前往查看冲突',
                        onAction: () {
                          Navigator.of(context).pop();
                          widget.onOpenConflict?.call();
                        },
                      ),
                    if (c.isReadOnlyBook)
                      StickyBanner(
                        title: '只读副本不能编辑或删除账单',
                        accentColor: t.readOnlySurface,
                        icon: Icons.lock_outline,
                      ),

                    TreazureDirectionalSwitcher(
                      direction: _modeDirection,
                      duration: const Duration(milliseconds: 170),
                      alignment: Alignment.topCenter,
                      child: _txType == TxType.transfer
                          ? KeyedSubtree(
                              key: const ValueKey('editor_body_transfer'),
                              child: _buildTransferCard(
                                context,
                                fromAcc: fromAcc,
                                toAcc: toAcc,
                                dateText: dateText,
                                readOnly: readOnly,
                              ),
                            )
                          : Column(
                              key: ValueKey('editor_body_$_txType'),
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // 支出 / 收入金额卡（局部监听金额变化，零重建分类格子）
                                TactileCard(
                                  radius: TreazureTheme.radiusXl,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 46,
                                        height: 46,
                                        decoration: BoxDecoration(
                                          color: t.butterLight,
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          border: Border.all(
                                            color: t.ink,
                                            width: TreazureTheme.strokeRegular,
                                          ),
                                        ),
                                        child: const LuoIllustration(
                                          asset: LuoAsset.luoXiaoheiCoffee,
                                          width: 44,
                                          height: 44,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text('当前分类', style: t.labelSm),
                                            AnimatedSwitcher(
                                              duration: const Duration(
                                                milliseconds: 140,
                                              ),
                                              layoutBuilder: (cur, prev) => Stack(
                                                alignment: Alignment.centerLeft,
                                                children: [
                                                  ...prev,
                                                  ?cur,
                                                ],
                                              ),
                                              child: Text(
                                                categoryLabel,
                                                key: ValueKey(categoryLabel),
                                                style: t.labelLg,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: ValueListenableBuilder<String>(
                                          valueListenable: _rawAmountNotifier,
                                          builder: (context, rawAmt, _) {
                                            final fromCur =
                                                fromAcc?.currency ?? 'CNY';
                                            final fromMinor =
                                                evaluateAmountExpression(
                                                  rawAmt,
                                                  currency: fromCur,
                                                );
                                            return Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.end,
                                              children: [
                                                Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Text(
                                                      currencySpecOf(
                                                        fromCur,
                                                      ).symbol,
                                                      style: t.headlineMd,
                                                    ),
                                                    const SizedBox(width: 2),
                                                    Flexible(
                                                      child: Text(
                                                        rawAmt.isEmpty
                                                            ? '0'
                                                            : rawAmt,
                                                        style: t.displayLg
                                                            .copyWith(
                                                              fontFeatures: const [
                                                                FontFeature.tabularFigures(),
                                                              ],
                                                            ),
                                                        softWrap: true,
                                                      ),
                                                    ),
                                                    if (!readOnly) ...[
                                                      const SizedBox(width: 4),
                                                      const _BlinkingMintCursor(),
                                                    ],
                                                  ],
                                                ),
                                                if ((rawAmt.contains('+') ||
                                                        rawAmt.contains('-')) &&
                                                    fromMinor != null)
                                                  Text(
                                                    '= ${formatMoney(fromMinor, currency: fromCur)}',
                                                    style: t.labelSm.copyWith(
                                                      color: t.mintInk,
                                                    ),
                                                  ),
                                              ],
                                            );
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),

                                // 4 列糖果色一级分类网格（独立动画尺寸 + 图层隔离）
                                AnimatedSize(
                                  duration: const Duration(milliseconds: 180),
                                  curve: Curves.easeOutCubic,
                                  alignment: Alignment.topCenter,
                                  child: RepaintBoundary(
                                    child: _buildCategoryGrid(
                                      context,
                                      topCats,
                                      readOnly,
                                    ),
                                  ),
                                ),
                                AnimatedSize(
                                  duration: const Duration(milliseconds: 180),
                                  curve: Curves.easeOutCubic,
                                  alignment: Alignment.topCenter,
                                  child: subCats.isEmpty
                                      ? const SizedBox.shrink()
                                      : Padding(
                                          padding: const EdgeInsets.only(
                                            top: 10,
                                          ),
                                          child: SingleChildScrollView(
                                            scrollDirection: Axis.horizontal,
                                            child: Row(
                                              children: [
                                                for (final sub in subCats) ...[
                                                  GestureDetector(
                                                    onTap: readOnly
                                                        ? null
                                                        : () => setState(
                                                            () =>
                                                                _categoryId =
                                                                    sub.id,
                                                          ),
                                                    child: AnimatedContainer(
                                                      duration: const Duration(
                                                        milliseconds: 150,
                                                      ),
                                                      curve:
                                                          Curves.easeOutCubic,
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 14,
                                                            vertical: 6,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color:
                                                            _categoryId ==
                                                                sub.id
                                                            ? t.butterLight
                                                            : t.surface,
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              999,
                                                            ),
                                                        border: Border.all(
                                                          color: t.ink,
                                                          width: TreazureTheme
                                                              .strokeRegular,
                                                        ),
                                                        boxShadow:
                                                            _categoryId ==
                                                                sub.id
                                                            ? t.hardSm
                                                            : const [],
                                                      ),
                                                      child: Text(
                                                        sub.name,
                                                        style: t.labelMd
                                                            .copyWith(
                                                              color:
                                                                  _categoryId ==
                                                                      sub.id
                                                                  ? t
                                                                        .onAccentInk
                                                                  : t.ink,
                                                            ),
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ),
                                ),
                                const SizedBox(height: 12),

                                // 快捷元数据胶囊条
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: [
                                      _MetaChip(
                                        icon: Icons
                                            .account_balance_wallet_outlined,
                                        label: '${fromAcc?.name ?? '选择账户'} ▾',
                                        bg: t.surface,
                                        onTap: readOnly
                                            ? null
                                            : () =>
                                                  _pickAccount(isTarget: false),
                                      ),
                                      const SizedBox(width: 6),
                                      _MetaChip(
                                        icon: Icons.schedule_rounded,
                                        label: dateText,
                                        bg: t.surface,
                                        onTap: readOnly ? null : _pickDateTime,
                                      ),
                                      const SizedBox(width: 6),
                                      _MetaChip(
                                        icon: Icons.receipt_long_outlined,
                                        label: _receipt == null ? '小票' : '小票 ✓',
                                        bg: t.coral,
                                        fg: t.onAccentInk,
                                        onTap: readOnly ? null : _editReceipt,
                                      ),
                                      const SizedBox(width: 6),
                                      _MetaChip(
                                        icon: Icons.auto_awesome_outlined,
                                        label: _tags.isEmpty
                                            ? 'AI标签'
                                            : '标签(${_tags.length})',
                                        bg: t.lavender,
                                        fg: t.onAccentInk,
                                        onTap: readOnly ? null : _editTags,
                                      ),
                                      const SizedBox(width: 6),
                                      _MetaChip(
                                        icon: Icons.location_on_outlined,
                                        label: _location == null
                                            ? '定位'
                                            : _location!,
                                        bg: t.teal,
                                        fg: Colors.white,
                                        onTap: readOnly ? null : _editLocation,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),

                                // 紧凑备注输入框由下方统一承载，切换收支/转账时焦点与内容连续保留。
                              ],
                            ),
                    ),

                    const SizedBox(height: 10),
                    // 统一备注输入框（切换 支出 / 收入 / 转账 时保持焦点与唯一 Key）
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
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
                          Icon(
                            Icons.edit_note_rounded,
                            size: 20,
                            color: t.inkSoft,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              key: const Key('tx_note_field'),
                              controller: _noteCtrl,
                              enabled: !readOnly,
                              decoration: InputDecoration(
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                filled: false,
                                hintText: _txType == TxType.transfer
                                    ? '备注（转账不含分类）'
                                    : '添加备注…',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    ValueListenableBuilder<String?>(
                      valueListenable: _errorNotifier,
                      builder: (context, errorText, _) {
                        return TreazureAnimatedCollapse(
                          expanded: errorText != null,
                          child: errorText == null
                              ? const SizedBox.shrink()
                              : Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: t.coralSoft,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: t.coralInk),
                                    ),
                                    child: Text(
                                      errorText,
                                      style: t.labelMd.copyWith(
                                        color: t.coralInk,
                                      ),
                                    ),
                                  ),
                                ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),

            // 3. 底部固定单手贴纸数字键盘（局部监听金额输入，零触发上方分类重排）
            if (!readOnly)
              AnimatedBuilder(
                animation: Listenable.merge([
                  _rawAmountNotifier,
                  _rawToAmountNotifier,
                  _editingToAmountNotifier,
                ]),
                builder: (context, _) {
                  final editingTarget =
                      _editingToAmount && _isCrossCurrencyTransfer;
                  final activeCurrency = editingTarget
                      ? (toAcc?.currency ?? 'CNY')
                      : (fromAcc?.currency ?? c.currentBook?.currency ?? 'CNY');
                  return AmountKeypad(
                    key: const Key('tx_amount_keypad'),
                    rawInput: editingTarget ? _rawToAmount : _rawAmount,
                    currency: activeCurrency,
                    confirmLabel: _saving
                        ? '保存中…'
                        : (_txType == TxType.transfer ? '保存转账' : '保存'),
                    confirmEnabled: !_saving,
                    onChanged: (next) {
                      if (editingTarget) {
                        _rawToAmount = next;
                      } else {
                        _rawAmount = next;
                      }
                      _errorText = null;
                    },
                    onConfirm: _save,
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryGrid(
    BuildContext context,
    List<Category> topCats,
    bool readOnly,
  ) {
    final t = TreazureTheme.of(context);
    final visible = (!_showAllCategories && topCats.length > 7)
        ? topCats.take(7).toList()
        : topCats;
    final hasMoreButton = topCats.length > 7 || cHasManageEntry;

    final tiles = <Widget>[
      for (final cat in visible)
        _CategoryGridItem(
          label: cat.name,
          icon: categoryIconData(cat.icon),
          candyColor: categoryCandyColor(cat.colorHex, cat.icon),
          selected: _selectedParentId == cat.id,
          onTap: readOnly
              ? null
              : () {
                  setState(() {
                    _selectedParentId = cat.id;
                    final subs = widget.controller.subCategoriesOf(cat.id);
                    _categoryId = subs.isNotEmpty ? subs.first.id : cat.id;
                  });
                },
        ),
      if (hasMoreButton)
        _CategoryGridItem(
          label: _showAllCategories ? '收起' : '更多',
          icon: _showAllCategories
              ? Icons.expand_less_rounded
              : Icons.more_horiz_rounded,
          candyColor: t.surfaceSunken,
          selected: false,
          onTap: readOnly
              ? null
              : () {
                  if (topCats.length > 7) {
                    setState(() => _showAllCategories = !_showAllCategories);
                  } else {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            CategoriesPage(controller: widget.controller),
                      ),
                    );
                  }
                },
        ),
    ];

    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 0.96,
      children: tiles,
    );
  }

  bool get cHasManageEntry => true;

  Widget _buildTransferCard(
    BuildContext context, {
    required Account? fromAcc,
    required Account? toAcc,
    required String dateText,
    required bool readOnly,
  }) {
    final t = TreazureTheme.of(context);
    final fromCur = fromAcc?.currency ?? 'CNY';
    final toCur = toAcc?.currency ?? 'CNY';

    return AnimatedBuilder(
      animation: Listenable.merge([
        _rawAmountNotifier,
        _rawToAmountNotifier,
        _editingToAmountNotifier,
      ]),
      builder: (context, _) {
        final rawAmount = _rawAmount;
        final rawToAmount = _rawToAmount;
        final editingToAmount = _editingToAmount;
        final fromMinor = evaluateAmountExpression(rawAmount, currency: fromCur);
        final toMinor = _isCrossCurrencyTransfer
            ? evaluateAmountExpression(rawToAmount, currency: toCur)
            : null;

        return TactileCard(
          radius: TreazureTheme.radiusXl,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 转出账户卡片
              GestureDetector(
                onTap: readOnly ? null : () => _editingToAmount = false,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: t.canvas,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: !editingToAmount ? t.ink : t.divider,
                      width: TreazureTheme.strokeRegular,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('转出账户 ($fromCur)', style: t.labelMd),
                          const Spacer(),
                          GestureDetector(
                            onTap: readOnly
                                ? null
                                : () => _pickAccount(isTarget: false),
                            child: Text(
                              '${fromAcc?.name ?? '选择账户'} ▾',
                              style: t.labelMd,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text(
                            currencySpecOf(fromCur).symbol,
                            style: t.headlineMd,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              rawAmount.isEmpty ? '0' : rawAmount,
                              style: t.displayLg.copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          if (!readOnly && !editingToAmount) ...[
                            const SizedBox(width: 4),
                            const _BlinkingMintCursor(),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // 中央汇率参考胶囊
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: t.butter,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: t.ink,
                        width: TreazureTheme.strokeRegular,
                      ),
                    ),
                    child: Text(
                      _isCrossCurrencyTransfer
                          ? formatExchangeRatio(
                              fromMinor ?? 0,
                              fromCur,
                              toMinor ?? 0,
                              toCur,
                            )
                          : '⇄ 同币种互转 · 等额入账',
                      style: t.labelMd.copyWith(
                        color: t.onAccentInk,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ),

              // 转入账户卡片
              GestureDetector(
                onTap: readOnly || !_isCrossCurrencyTransfer
                    ? null
                    : () => _editingToAmount = true,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: t.mint.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: editingToAmount
                          ? t.ink
                          : t.ink.withValues(alpha: 0.6),
                      width: TreazureTheme.strokeRegular,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('转入账户 ($toCur)', style: t.labelMd),
                          const Spacer(),
                          GestureDetector(
                            onTap: readOnly
                                ? null
                                : () => _pickAccount(isTarget: true),
                            child: Text(
                              '${toAcc?.name ?? '选择账户'} ▾',
                              style: t.labelMd,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text(
                            currencySpecOf(toCur).symbol,
                            style: t.headlineMd.copyWith(color: t.mintInk),
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              _isCrossCurrencyTransfer
                                  ? (rawToAmount.isEmpty ? '0' : rawToAmount)
                                  : (rawAmount.isEmpty ? '0' : rawAmount),
                              style: t.displayLg.copyWith(
                                color: t.mintInk,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          if (!readOnly &&
                              _isCrossCurrencyTransfer &&
                              editingToAmount) ...[
                            const SizedBox(width: 4),
                            const _BlinkingMintCursor(),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // 日期选择胶囊（备注输入框在外部统一承载）
              Align(
                alignment: Alignment.centerLeft,
                child: _MetaChip(
                  icon: Icons.calendar_today_outlined,
                  label: dateText,
                  bg: t.surface,
                  onTap: readOnly ? null : _pickDateTime,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CatEarTypeToggle extends StatelessWidget {
  const _CatEarTypeToggle({
    required this.selectedType,
    required this.enabled,
    required this.onChanged,
  });

  final int selectedType;
  final bool enabled;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SizedBox(
        width: 176,
        child: TreazureSlidingSegment<int>(
          value: selectedType,
          enabled: enabled,
          onChanged: onChanged,
          backgroundColor: t.surface,
          borderColor: t.ink,
          shadows: t.hardSm,
          textStyle: t.labelMd,
          itemPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          topFloatingBadge: const MiniCatEars(),
          topBadgeOffset: -12,
          options: [
            TreazureSlidingSegmentOption<int>(
              value: TxType.expense,
              label: '支出',
              activeColor: t.heroBlack,
              activeTextColor: t.butterLight,
              inactiveTextColor: t.ink,
            ),
            TreazureSlidingSegmentOption<int>(
              value: TxType.income,
              label: '收入',
              activeColor: t.heroBlack,
              activeTextColor: t.butterLight,
              inactiveTextColor: t.ink,
            ),
            TreazureSlidingSegmentOption<int>(
              value: TxType.transfer,
              label: '转账',
              activeColor: t.heroBlack,
              activeTextColor: t.butterLight,
              inactiveTextColor: t.ink,
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryGridItem extends StatelessWidget {
  const _CategoryGridItem({
    required this.label,
    required this.icon,
    required this.candyColor,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color candyColor;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedScale(
        scale: selected ? 1.03 : 1.0,
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          decoration: BoxDecoration(
            color: selected ? t.mint : t.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: t.ink,
              width: TreazureTheme.strokeRegular,
            ),
            boxShadow: selected ? t.hardMd : const [],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: candyColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: t.ink,
                    width: TreazureTheme.strokeHairline,
                  ),
                ),
                child: Icon(icon, size: 18, color: t.onAccentInk),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: t.labelSm.copyWith(
                  color: selected ? t.onAccentInk : t.ink,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({
    required this.icon,
    required this.label,
    required this.bg,
    this.fg,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color bg;
  final Color? fg;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final textColor = fg ?? t.ink;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: t.ink, width: TreazureTheme.strokeRegular),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: textColor),
            const SizedBox(width: 4),
            Text(label, style: t.labelSm.copyWith(color: textColor)),
          ],
        ),
      ),
    );
  }
}

class _BlinkingMintCursor extends StatefulWidget {
  const _BlinkingMintCursor();

  @override
  State<_BlinkingMintCursor> createState() => _BlinkingMintCursorState();
}

class _BlinkingMintCursorState extends State<_BlinkingMintCursor>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return RepaintBoundary(
      child: FadeTransition(
        opacity: _ctrl,
        child: Container(
          width: 4,
          height: 26,
          decoration: BoxDecoration(
            color: t.mint,
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ),
    );
  }
}
