/// 极速记一笔与账单详情编辑（v1-02）。
///
/// 硬规则：
/// - 全链路使用整数最小货币单位（禁用 `double`）与自定义数字键盘；
/// - 支持支出 / 收入 / 转账（含跨币种双金额 `amount` / `toAmount`）；
/// - 冲突冻结行（`syncStatus == 2`）与只读副本禁止直接编辑并给出引导；
/// - 删除他人账单前弹出强确认提示。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../data/local/app_database.dart';
import '../../domain/ledger/ledger_exceptions.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/money.dart';
import '../theme/treazure_theme.dart';
import '../widgets/money_widgets.dart';
import '../widgets/tactile_components.dart';

class TransactionEditorPage extends StatefulWidget {
  const TransactionEditorPage({
    super.key,
    required this.controller,
    this.existing,
    this.onOpenConflict,
  });

  final TreazureController controller;
  final LedgerTransaction? existing;
  final VoidCallback? onOpenConflict;

  @override
  State<TransactionEditorPage> createState() => _TransactionEditorPageState();
}

class _TransactionEditorPageState extends State<TransactionEditorPage> {
  late int _txType;
  String? _accountId;
  String? _toAccountId;
  String? _categoryId;
  late DateTime _occurredAt;
  late TextEditingController _noteCtrl;

  String _rawAmount = '';
  String _rawToAmount = '';
  bool _editingToAmount = false;
  String? _errorText;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    final activeAccs = widget.controller.activeAccounts;
    _txType = ex?.txType ?? TxType.expense;
    _accountId =
        ex?.accountId ?? (activeAccs.isNotEmpty ? activeAccs.first.id : null);
    _toAccountId = ex?.toAccountId ??
        (activeAccs.length > 1 ? activeAccs[1].id : null);
    _categoryId = ex?.categoryId;
    _occurredAt = ex != null
        ? DateTime.fromMillisecondsSinceEpoch(ex.occurredAtMs)
        : DateTime.now();
    _noteCtrl = TextEditingController(text: ex?.note ?? '');

    if (ex != null) {
      final acc = _findAccount(ex.accountId);
      final toAcc = ex.toAccountId == null ? null : _findAccount(ex.toAccountId!);
      _rawAmount = minorUnitsToEditableString(
        ex.amount,
        currency: acc?.currency ?? 'CNY',
      );
      if (ex.toAmount != null) {
        _rawToAmount = minorUnitsToEditableString(
          ex.toAmount!,
          currency: toAcc?.currency ?? (acc?.currency ?? 'CNY'),
        );
      }
    }
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Account? _findAccount(String? id) {
    if (id == null) return null;
    for (final a in widget.controller.accounts) {
      if (a.id == id) return a;
    }
    return null;
  }

  bool get _isCrossCurrencyTransfer {
    if (_txType != TxType.transfer) return false;
    final from = _findAccount(_accountId);
    final to = _findAccount(_toAccountId);
    return from != null && to != null && from.currency != to.currency;
  }

  Future<void> _pickDateTime() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _occurredAt,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (pickedDate == null || !mounted) return;
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_occurredAt),
    );
    if (!mounted) return;
    setState(() {
      _occurredAt = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime?.hour ?? _occurredAt.hour,
        pickedTime?.minute ?? _occurredAt.minute,
      );
    });
  }

  Future<void> _save() async {
    final c = widget.controller;
    if (c.isReadOnlyBook) return;
    if (widget.existing?.syncStatus == SyncStatus.conflict) return;

    final fromAcc = _findAccount(_accountId);
    if (fromAcc == null) {
      setState(() => _errorText = '请先选择一个账户');
      return;
    }

    final amount = parseMinorUnitsInput(
      _rawAmount,
      currency: fromAcc.currency,
    );
    if (amount == null || amount <= 0) {
      setState(() => _errorText = '请输入大于 0 的金额');
      return;
    }
    if (amount > kMaxAmount) {
      setState(() => _errorText = '单笔金额不能超过上限，请核对位数');
      return;
    }

    int? toAmount;
    if (_txType == TxType.transfer) {
      if (_toAccountId == null) {
        setState(() => _errorText = '请选择转入账户');
        return;
      }
      if (_toAccountId == _accountId) {
        setState(() => _errorText = '转入账户不能与转出账户相同');
        return;
      }
      if (_isCrossCurrencyTransfer) {
        final toAcc = _findAccount(_toAccountId);
        toAmount = parseMinorUnitsInput(
          _rawToAmount,
          currency: toAcc?.currency ?? 'CNY',
        );
        if (toAmount == null || toAmount <= 0 || toAmount > kMaxAmount) {
          setState(() => _errorText = '跨币种转账请填写合法的转入金额');
          return;
        }
      }
    }

    final note = _noteCtrl.text.trim();
    if (codePointLength(note) > FieldLength.note) {
      setState(() => _errorText = '备注最多 ${FieldLength.note} 个字符');
      return;
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });

    try {
      final occurredMs = _occurredAt.toUtc().millisecondsSinceEpoch;
      final tzOffset = _occurredAt.timeZoneOffset.inMinutes;
      if (widget.existing == null) {
        await c.createTransaction(
          accountId: fromAcc.id,
          txType: _txType,
          amount: amount,
          occurredAtMs: occurredMs,
          toAccountId: _txType == TxType.transfer ? _toAccountId : null,
          categoryId: _txType == TxType.transfer ? null : _categoryId,
          toAmount: _txType == TxType.transfer ? toAmount : null,
          tzOffsetMin: tzOffset,
          note: note.isEmpty ? null : note,
        );
      } else {
        await c.updateTransaction(
          widget.existing!.id,
          accountId: fromAcc.id,
          txType: _txType,
          amount: amount,
          occurredAtMs: occurredMs,
          toAccountId: _txType == TxType.transfer ? _toAccountId : null,
          clearToAccount: _txType != TxType.transfer,
          categoryId: _txType == TxType.transfer ? null : _categoryId,
          clearCategory: _txType == TxType.transfer || _categoryId == null,
          toAmount: _txType == TxType.transfer ? toAmount : null,
          clearToAmount: _txType != TxType.transfer || toAmount == null,
          tzOffsetMin: tzOffset,
          note: note.isEmpty ? null : note,
          clearNote: note.isEmpty,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } on LedgerValidationException catch (e) {
      if (mounted) setState(() => _errorText = e.message);
    } on InsufficientRoleException {
      if (mounted) setState(() => _errorText = '当前状态不允许修改账单');
    } on ConflictRowFrozenException {
      if (mounted) setState(() => _errorText = '这笔账单正在等待冲突合并，请先完成合并');
    } on Object catch (e) {
      if (mounted) setState(() => _errorText = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final ex = widget.existing;
    if (ex == null) return;
    final c = widget.controller;
    final creator = ex.createdByName;
    final isOthers =
        ex.createdBy != null &&
        ex.createdBy != c.currentUserId &&
        creator != null;

    final confirmed = await showCriticalConfirmDialog(
      context,
      title: isOthers ? '确定删除 $creator 记下的这笔账单？' : '确认删除这笔账单？',
      confirmLabel: '删除这笔账单',
      body: Text(
        isOthers
            ? '这是由成员 $creator 记录的账单。删除后所有成员都将同步移除这笔流水，并影响账户余额。'
            : '删除后这笔账单将从流水与账户余额中移除。',
      ),
    );
    if (!confirmed) return;

    await c.softDeleteTransaction(ex.id);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;
    final ex = widget.existing;
    final readOnly = c.isReadOnlyBook;
    final isFrozen = ex?.syncStatus == SyncStatus.conflict;
    final editable = !readOnly && !isFrozen;

    final activeAccs = c.activeAccounts;
    final fromAcc = _findAccount(_accountId);
    final toAcc = _findAccount(_toAccountId);
    final fromCurrency =
        fromAcc?.currency ?? (c.currentBook?.currency ?? 'CNY');
    final toCurrency = toAcc?.currency ?? fromCurrency;

    final cats = c.activeCategories
        .where(
          (cat) =>
              (_txType == TxType.expense &&
                  cat.txType == CategoryTxType.expense) ||
              (_txType == TxType.income &&
                  cat.txType == CategoryTxType.income),
        )
        .toList();

    final parsedDisplayAmount =
        parseMinorUnitsInput(
          _rawAmount.isEmpty ? '0' : _rawAmount,
          currency: fromCurrency,
        ) ??
        0;
    final parsedDisplayToAmount =
        parseMinorUnitsInput(
          _rawToAmount.isEmpty ? '0' : _rawToAmount,
          currency: toCurrency,
        ) ??
        0;

    final isShared = (c.activeBookEntry?.memberCount ?? 1) > 1;

    return Scaffold(
      appBar: AppBar(
        title: Text(ex == null ? '记一笔' : '账单详情'),
        actions: [
          if (ex != null && editable)
            IconButton(
              key: const Key('tx_delete_button'),
              tooltip: '删除账单',
              onPressed: _delete,
              icon: Icon(Icons.delete_outline, color: t.coralInk),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(TreazureTheme.spaceMd),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                if (readOnly)
                  StickyBanner(
                    title: '只读副本不可新增或修改账单',
                    subtitle: '当前账本已停止同步，仅支持浏览与导出记录。',
                    accentColor: t.readOnlySurface,
                    icon: Icons.lock_outline,
                  ),
                if (isFrozen)
                  StickyBanner(
                    title: '这笔账单正在等待冲突合并',
                    subtitle: '你和另一位成员同时修改了这笔账单，请先处理冲突对比后再编辑。',
                    accentColor: t.butter,
                    icon: Icons.warning_amber_rounded,
                    actionLabel: '去合并冲突',
                    onAction: widget.onOpenConflict,
                  ),
                if (isShared && editable)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        StatusPill(
                          label: '多人共享账本 · 成员可见',
                          accentColor: t.lavenderSoft,
                          icon: Icons.people_outline,
                        ),
                        if (ex?.createdByName != null) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '记录人：${ex!.createdByName}',
                              style: t.bodySm,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                // 类型切换
                IgnorePointer(
                  ignoring: !editable,
                  child: SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: TxType.expense, label: Text('支出')),
                      ButtonSegment(value: TxType.income, label: Text('收入')),
                      ButtonSegment(value: TxType.transfer, label: Text('转账')),
                    ],
                    selected: {_txType},
                    onSelectionChanged: (s) {
                      setState(() {
                        _txType = s.first;
                        _categoryId = null;
                        _editingToAmount = false;
                      });
                    },
                  ),
                ),
                const SizedBox(height: TreazureTheme.spaceSm),

                // 金额展示卡
                TactileCard(
                  backgroundColor: _editingToAmount ? t.surface : t.butter,
                  onTap: editable
                      ? () => setState(() => _editingToAmount = false)
                      : null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            _txType == TxType.transfer
                                ? '转出金额（$fromCurrency）'
                                : '金额（$fromCurrency）',
                            style: t.labelMd.copyWith(color: t.onAccentInk),
                          ),
                          const Spacer(),
                          if (_rawAmount.isNotEmpty)
                            Text(
                              '输入：$_rawAmount',
                              style: t.bodySm.copyWith(color: t.inkSoft),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      MoneyText(
                        minorUnits: parsedDisplayAmount,
                        currency: fromCurrency,
                        size: MoneySize.xl,
                        color: t.onAccentInk,
                      ),
                    ],
                  ),
                ),

                if (_isCrossCurrencyTransfer) ...[
                  const SizedBox(height: 10),
                  TactileCard(
                    backgroundColor: _editingToAmount ? t.butter : t.surface,
                    onTap: editable
                        ? () => setState(() => _editingToAmount = true)
                        : null,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              '转入金额（$toCurrency，点此输入）',
                              style: t.labelMd,
                            ),
                            const Spacer(),
                            if (_rawToAmount.isNotEmpty)
                              Text('输入：$_rawToAmount', style: t.bodySm),
                          ],
                        ),
                        const SizedBox(height: 6),
                        MoneyText(
                          minorUnits: parsedDisplayToAmount,
                          currency: toCurrency,
                          size: MoneySize.lg,
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: TreazureTheme.spaceSm),

                // 账户选择
                TactileCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _txType == TxType.transfer ? '转出账户' : '账户',
                        style: t.labelMd,
                      ),
                      const SizedBox(height: 8),
                      if (activeAccs.isEmpty)
                        Text('当前账本暂无可用账户，请先去「资产」页创建', style: t.bodySm)
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final acc in activeAccs)
                              ChoiceChip(
                                label: Text('${acc.name} (${acc.currency})'),
                                selected: _accountId == acc.id,
                                onSelected: editable
                                    ? (_) =>
                                          setState(() => _accountId = acc.id)
                                    : null,
                              ),
                          ],
                        ),
                      if (_txType == TxType.transfer) ...[
                        const SizedBox(height: 12),
                        Text('转入账户', style: t.labelMd),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final acc in activeAccs)
                              if (acc.id != _accountId)
                                ChoiceChip(
                                  label: Text('${acc.name} (${acc.currency})'),
                                  selected: _toAccountId == acc.id,
                                  onSelected: editable
                                      ? (_) => setState(
                                          () => _toAccountId = acc.id,
                                        )
                                      : null,
                                ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

                // 分类选择（收/支）
                if (_txType != TxType.transfer) ...[
                  const SizedBox(height: TreazureTheme.spaceSm),
                  TactileCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('分类', style: t.labelMd),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final cat in cats)
                              ChoiceChip(
                                avatar: Icon(
                                  categoryIconData(cat.icon),
                                  size: 16,
                                ),
                                label: Text(
                                  cat.parentId == null
                                      ? cat.name
                                      : '· ${cat.name}',
                                ),
                                selected: _categoryId == cat.id,
                                onSelected: editable
                                    ? (sel) => setState(
                                        () => _categoryId = sel ? cat.id : null,
                                      )
                                    : null,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: TreazureTheme.spaceSm),

                // 时间与备注
                TactileCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      InkWell(
                        onTap: editable ? _pickDateTime : null,
                        child: Row(
                          children: [
                            const Icon(Icons.schedule_outlined, size: 18),
                            const SizedBox(width: 8),
                            Text(
                              formatDateTimeShort(
                                _occurredAt.toUtc().millisecondsSinceEpoch,
                              ),
                              style: t.bodyMd,
                            ),
                            const Spacer(),
                            if (editable)
                              Text('修改时间', style: t.labelMd),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        key: const Key('tx_note_field'),
                        controller: _noteCtrl,
                        enabled: editable,
                        decoration: const InputDecoration(
                          labelText: '备注（选填）',
                          hintText: '写点什么方便日后核对',
                        ),
                      ),
                    ],
                  ),
                ),

                if (_errorText != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: t.coralSoft,
                      borderRadius: BorderRadius.circular(TreazureTheme.radiusSm),
                      border: Border.all(
                        color: t.coralInk,
                        width: TreazureTheme.strokeHairline,
                      ),
                    ),
                    child: Text(
                      _errorText!,
                      style: t.bodySm.copyWith(color: t.coralInk),
                    ),
                  ),
                ],
                ],
              ),
            ),
          ),

          // 底部固定数字键盘（仅可编辑态展示）
          if (editable)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                child: AmountKeypad(
                  key: const Key('tx_amount_keypad'),
                  rawInput: _editingToAmount ? _rawToAmount : _rawAmount,
                  currency: _editingToAmount ? toCurrency : fromCurrency,
                  confirmLabel: _saving ? '保存中…' : '保存这笔账',
                  confirmEnabled: !_saving,
                  onChanged: (next) {
                    setState(() {
                      if (_editingToAmount) {
                        _rawToAmount = next;
                      } else {
                        _rawAmount = next;
                      }
                      _errorText = null;
                    });
                  },
                  onConfirm: _save,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
