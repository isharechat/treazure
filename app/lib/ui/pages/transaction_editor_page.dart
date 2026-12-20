/// 极速记一笔与账单详情编辑（核心-2 / P0-2 / v1-02，底部抽屉复用同一表单）。
///
/// 硬规则：
/// - 全链路使用整数最小货币单位（禁用 `double`）与自定义贴纸数字键盘；
/// - 支出 / 收入 / 转账共用同一底部抽屉与数字键盘，保留底层明细背景；
/// - 支出/收入分类为等宽 5 列、纵向可滚动（无更多/收起），一级与二级同尺寸逐列对齐，
///   点击一级仅在对应行下方展开带指向尖角的二级气泡，切换一级立即更新子项与指向；
/// - 转账（对照正式稿 `node 38:5675`）：上转出、下转入两条胶囊账户卡（无框外标题），
///   初次未选仅居中显示「转出账户 / 转入账户」，选中后左图标+名称、右余额；
///   中间等长上下半箭头黄色交换键仅双方已选可用；保留已存转账编辑预填与跨币种能力；
/// - 底部三模式统一约 108×36、13px 间距、14px 居中文字无箭头胶囊（极窄屏按可用宽缩放防溢出）：
///   支出/收入为账户/账本/时间三颗，转账仅账本/时间两颗按同尺寸左排；
///   下方均为备注（含小票添加入口）+ 金额同行，再接共享数字键盘；
/// - 冲突冻结行（`syncStatus == 2`）与只读副本禁止直接编辑并给出引导。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../core/local_note_images.dart';
import '../../domain/seed/seed_ids.dart';
import '../widgets/note_image_sheet.dart';

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../data/local/app_database.dart';
import '../../domain/ledger/ledger_exceptions.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/category_appearance.dart';
import '../../domain/ledger/money.dart';
import '../../domain/sync/app_terminology.dart';
import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';
import '../widgets/book_input_selector_bar.dart';
import '../widgets/money_widgets.dart';
import '../widgets/tactile_components.dart';
import '../widgets/treazure_plugins.dart';

/// 记一笔底栏时间胶囊短格式：今天 `HH:mm`、同年非今天 `M/D HH:mm`、跨年 `YYYY/M/D HH:mm`。
String formatEditorShortDateTime(DateTime dt, {DateTime? now}) {
  final ref = now ?? DateTime.now();
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');
  if (dt.year == ref.year && dt.month == ref.month && dt.day == ref.day) {
    return '今天 $hh:$mm';
  }
  if (dt.year == ref.year) {
    return '${dt.month}/${dt.day} $hh:$mm';
  }
  return '${dt.year}/${dt.month}/${dt.day} $hh:$mm';
}

/// 以底部抽屉形式打开「记一笔 / 账单编辑」，保留底层背景并复用 `TransactionEditorPage` 唯一表单。
Future<bool?> showTransactionEditorSheet(
  BuildContext context, {
  required TreazureController controller,
  LedgerTransaction? existing,
  LedgerTransaction? duplicateFrom,
  int? initialTxType,
  VoidCallback? onOpenConflict,
}) {
  return showTreazureModalSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    builder: (_) => TransactionEditorPage(
      controller: controller,
      existing: existing,
      duplicateFrom: duplicateFrom,
      initialTxType: initialTxType,
      onOpenConflict: onOpenConflict,
      asBottomSheet: true,
    ),
  );
}

class TransactionEditorPage extends StatefulWidget {
  const TransactionEditorPage({
    super.key,
    required this.controller,
    this.existing,
    this.duplicateFrom,
    this.initialTxType,
    this.onOpenConflict,
    this.asBottomSheet = false,
  });

  final TreazureController controller;
  final LedgerTransaction? existing;
  final LedgerTransaction? duplicateFrom;
  final int? initialTxType;
  final VoidCallback? onOpenConflict;
  final bool asBottomSheet;

  @override
  State<TransactionEditorPage> createState() => _TransactionEditorPageState();
}

class _TransactionEditorPageState extends State<TransactionEditorPage> {
  static const int _categoryColumns = 5;

  late int _txType;

  /// 支出 / 收入模式下的账户 ID（新建时沿用默认首个活跃账户）。
  String? _accountId;

  /// 转账模式下的转出 / 转入账户 ID：
  /// - 新建转账初次明确处于未选态（null），避免隐式预选；
  /// - 编辑/复制已存转账时完整预填原有转出与转入账户。
  String? _transferFromAccountId;
  String? _transferToAccountId;

  String? _categoryId;
  String? _selectedParentId;
  bool _subCategoriesExpanded = true;
  late DateTime _occurredAt;
  late TextEditingController _noteCtrl;

  final ValueNotifier<String> _rawAmountNotifier = ValueNotifier<String>('');
  final ValueNotifier<String> _rawToAmountNotifier = ValueNotifier<String>('');
  final ValueNotifier<bool> _editingToAmountNotifier = ValueNotifier<bool>(
    false,
  );
  final ValueNotifier<String?> _errorNotifier = ValueNotifier<String?>(null);
  String? _editingBookId;
  String? _initialBookId;
  bool _savedSuccessfully = false;
  bool _restoringInitialBook = false;
  late final String _imageUser;
  final _pendingPicks = <String, File>{};
  late final int _imageSession;
  final String _newRowId = newUuidV7();
  List<File> _noteImages = [];
  bool _imagesLoaded = false, _imagesChanged = false;
  Future<void> _loadImages() async {
    if (_imagesLoaded) return;
    final source = widget.existing ?? widget.duplicateFrom;
    if (source != null && source.bookId == widget.controller.activeBookId) {
      _noteImages = await LocalNoteImages.instance.list(
        _imageUser,
        source.bookId,
        source.id,
      );
    }
    _imagesLoaded = true;
  }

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
    _initialBookId = widget.controller.activeBookId;
    _editingBookId = widget.existing?.bookId ?? widget.controller.activeBookId;
    _imageUser = widget.controller.currentUserId;
    _imageSession = widget.controller.workspaceSessionId;
    final src = widget.existing ?? widget.duplicateFrom;
    final activeAccs = widget.controller.activeAccounts;
    _txType = src?.txType ?? widget.initialTxType ?? TxType.expense;
    _accountId =
        src?.accountId ?? (activeAccs.isNotEmpty ? activeAccs.first.id : null);
    if (src != null && src.txType == TxType.transfer) {
      _transferFromAccountId = src.accountId;
      _transferToAccountId = src.toAccountId;
    } else {
      _transferFromAccountId = null;
      _transferToAccountId = null;
    }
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
        _subCategoriesExpanded = c
            .subCategoriesOf(_selectedParentId)
            .isNotEmpty;
        return;
      }
    }
    if (top.isNotEmpty) {
      _selectedParentId = top.first.id;
      final children = c.subCategoriesOf(top.first.id);
      _categoryId = children.isNotEmpty ? children.first.id : top.first.id;
      _subCategoriesExpanded = children.isNotEmpty;
    } else {
      final fallback = c.activeCategories
          .where((cat) => cat.txType == catTxType)
          .firstOrNull;
      _selectedParentId = fallback?.id;
      _categoryId = fallback?.id;
      _subCategoriesExpanded = false;
    }
  }

  Future<void> _restoreInitialBookIfNeeded() async {
    if (_savedSuccessfully ||
        _restoringInitialBook ||
        widget.existing != null) {
      return;
    }
    final initial = _initialBookId;
    final c = widget.controller;
    if (initial == null ||
        c.activeBookId == initial ||
        c.workspaceSessionId != _imageSession ||
        !c.books.any((b) => b.bookId == initial)) {
      return;
    }
    _restoringInitialBook = true;
    try {
      await c.switchBook(initial);
    } finally {
      _restoringInitialBook = false;
    }
  }

  Future<void> _closeWithoutSaving() async {
    if (_saving) return;
    await _restoreInitialBookIfNeeded();
    if (mounted) {
      Navigator.of(context).pop(false);
    }
  }

  @override
  void dispose() {
    if (!_savedSuccessfully) {
      unawaited(_restoreInitialBookIfNeeded());
    }
    unawaited(LocalNoteImages.discardPickerCopies(_pendingPicks.values));
    _noteCtrl.dispose();
    _rawAmountNotifier.dispose();
    _rawToAmountNotifier.dispose();
    _editingToAmountNotifier.dispose();
    _errorNotifier.dispose();
    super.dispose();
  }

  Account? _findAccount(String? id) => widget.controller.accountById(id);

  String? get _activeFromAccountId =>
      _txType == TxType.transfer ? _transferFromAccountId : _accountId;

  bool get _isCrossCurrencyTransfer {
    if (_txType != TxType.transfer) return false;
    final from = _findAccount(_transferFromAccountId);
    final to = _findAccount(_transferToAccountId);
    return from != null && to != null && from.currency != to.currency;
  }

  bool get _canSwapTransferAccounts =>
      _transferFromAccountId != null && _transferToAccountId != null;

  static IconData _accountIconForType(String accountType) =>
      switch (accountType) {
        'EWALLET' => Icons.account_balance_wallet_rounded,
        'DEBIT' => Icons.savings_rounded,
        'CREDIT' => Icons.credit_card_rounded,
        'CASH' => Icons.payments_rounded,
        'INVEST' => Icons.trending_up_rounded,
        _ => Icons.wallet_rounded,
      };

  static Color _accountBadgeBgForType(TreazureTheme t, String accountType) =>
      switch (accountType) {
        'EWALLET' => t.mint,
        'DEBIT' => t.butter,
        'CREDIT' => t.coralSoft,
        'CASH' => t.butterLight,
        'INVEST' => t.lavenderSoft,
        _ => t.surfaceSunken,
      };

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

  Future<void> _pickAccount({
    required bool isTarget,
    bool forTransfer = false,
  }) async {
    final c = widget.controller;
    final activeAccs = c.activeAccounts;
    final balances = c.accountBalances;
    final masked = c.privacyMasked;
    final current = forTransfer
        ? (isTarget ? _transferToAccountId : _transferFromAccountId)
        : _accountId;
    final oppositeId = forTransfer
        ? (isTarget ? _transferFromAccountId : _transferToAccountId)
        : null;
    final title = forTransfer
        ? (isTarget ? '选择转入账户' : '选择转出账户')
        : (_txType == TxType.income ? '收款账户' : '扣款账户');
    final selected = await showTreazureModalSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      builder: (ctx) {
        final t = TreazureTheme.of(ctx);
        final maxHeight = MediaQuery.sizeOf(ctx).height * 0.72;
        return TreazureBottomSheetShell(
          containerKey: const Key('tx_account_picker_sheet'),
          maxHeight: maxHeight,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text(title, style: t.headlineMd)),
                  if (!forTransfer && current != null)
                    Container(
                      key: const Key('tx_account_picker_selected_pill'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: t.isDark
                            ? t.pillBackground(t.mint)
                            : t.mint.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(
                          TreazureTheme.radiusPill,
                        ),
                        border: Border.all(
                          color: t.mintInk.withValues(alpha: 0.45),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        '已选',
                        style: t.labelSm.copyWith(color: t.mintInk),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final acc in activeAccs)
                        Builder(
                          builder: (context) {
                            final bal = balances[acc.id] ?? acc.initialBalance;
                            final isSelected = acc.id == current;
                            final isOpposite =
                                forTransfer &&
                                oppositeId != null &&
                                acc.id == oppositeId;
                            final limit = acc.creditLimit;
                            final hasCreditLimit =
                                acc.accountType == 'CREDIT' &&
                                limit != null &&
                                limit > 0;
                            final usedCredit = bal < 0 ? -bal : 0;
                            final availableCredit =
                                hasCreditLimit && usedCredit <= limit
                                ? limit - usedCredit
                                : 0;
                            final balanceLine = masked
                                ? '余额 ****'
                                : '余额 ${formatMoney(bal, currency: acc.currency)}';
                            final creditLine = !hasCreditLimit
                                ? null
                                : (masked
                                      ? '总额度 **** · 可用：****'
                                      : '总额度 ${formatMoney(limit, currency: acc.currency)} · 可用：${formatMoney(availableCredit, currency: acc.currency)}');

                            return Opacity(
                              opacity: isOpposite ? 0.45 : 1.0,
                              child: Container(
                                key: Key('tx_account_picker_item_${acc.id}'),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? (forTransfer
                                            ? t.surfaceSunken
                                            : (t.isDark
                                                  ? t.mint.withValues(
                                                      alpha: 0.14,
                                                    )
                                                  : t.mint.withValues(
                                                      alpha: 0.18,
                                                    )))
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Material(
                                  color: Colors.transparent,
                                  child: ListTile(
                                    enabled: !isOpposite,
                                    leading: Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color: _accountBadgeBgForType(
                                          t,
                                          acc.accountType,
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: t.ink,
                                          width: TreazureTheme.strokeHairline,
                                        ),
                                      ),
                                      child: Icon(
                                        _accountIconForType(acc.accountType),
                                        size: 16,
                                        color: t.onAccentInk,
                                      ),
                                    ),
                                    title: Text('${acc.name} (${acc.currency})'),
                                    subtitle: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          balanceLine,
                                          style: t.labelSm.copyWith(
                                            color: t.inkSoft,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                        if (creditLine != null)
                                          Text(
                                            creditLine,
                                            style: t.labelSm.copyWith(
                                              color: t.inkFaint,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),
                                    trailing: isOpposite
                                        ? Text(
                                            isTarget ? '已选为转出' : '已选为转入',
                                            style: t.labelSm.copyWith(
                                              color: t.inkFaint,
                                            ),
                                          )
                                        : (isSelected
                                              ? Icon(
                                                  forTransfer
                                                      ? Icons.check_rounded
                                                      : Icons
                                                            .check_circle_rounded,
                                                  color: forTransfer
                                                      ? t.ink
                                                      : t.mintInk,
                                                )
                                              : null),
                                    onTap: isOpposite
                                        ? null
                                        : () => Navigator.of(ctx).pop(acc.id),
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
            ],
          ),
        );
      },
    );
    if (selected == null || !mounted) return;
    setState(() {
      if (forTransfer) {
        if (isTarget) {
          _transferToAccountId = selected;
        } else {
          _transferFromAccountId = selected;
        }
        if (!_isCrossCurrencyTransfer) {
          _editingToAmount = false;
        }
      } else {
        _accountId = selected;
      }
      _errorText = null;
    });
  }

  Future<void> _pickBook() async {
    final c = widget.controller;
    if (widget.existing != null) return;
    final writableBooks = c.books.where((b) => !b.readOnly).toList();
    if (writableBooks.length <= 1) return;
    final currentBookId = c.activeBookId;
    final selected = await showTreazureModalSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      builder: (ctx) {
        final t = TreazureTheme.of(ctx);
        final maxHeight = MediaQuery.sizeOf(ctx).height * 0.65;
        return TreazureBottomSheetShell(
          containerKey: const Key('tx_book_picker_sheet'),
          maxHeight: maxHeight,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('选择账本', style: t.headlineMd),
              const SizedBox(height: 8),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final book in writableBooks)
                        ListTile(
                          key: Key('tx_book_picker_item_${book.bookId}'),
                          leading: Icon(Icons.menu_book_outlined, color: t.ink),
                          title: Text('${book.displayName} (${book.currency})'),
                          trailing: book.bookId == currentBookId
                              ? Icon(
                                  Icons.check_circle_rounded,
                                  color: t.mintInk,
                                )
                              : null,
                          onTap: () => Navigator.of(ctx).pop(book.bookId),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
    if (selected == null || selected == currentBookId || !mounted) return;
    await c.switchBook(selected);
    if (!mounted) return;
    _editingBookId = selected;
    final nextAccs = c.activeAccounts;
    setState(() {
      _accountId = nextAccs.isNotEmpty ? nextAccs.first.id : null;
      _transferFromAccountId = null;
      _transferToAccountId = null;
      _editingToAmount = false;
      _categoryId = null;
      _selectedParentId = null;
      _syncCategorySelection();
      _errorText = null;
    });
  }

  Future<void> _editReceipt() async {
    final c = widget.controller;
    if (_saving || c.isReadOnlyBook) return;
    final book = c.activeBookId;
    try {
      await _loadImages();
      if (!mounted ||
          c.currentUserId != _imageUser ||
          c.workspaceSessionId != _imageSession ||
          c.activeBookId != book) {
        return;
      }
      final result = await showTreazureModalSheet<NoteImageChoice>(
        context: context,
        isScrollControlled: true,
        builder: (_) => NoteImageSheet(
          initialNote: _noteCtrl.text,
          initialImages: _noteImages,
        ),
      );
      if (result == null) return;
      if (!mounted ||
          c.currentUserId != _imageUser ||
          c.workspaceSessionId != _imageSession ||
          c.activeBookId != book) {
        await LocalNoteImages.discardPickerCopies(result.pickedCopies);
        return;
      }
      for (final f in result.pickedCopies) {
        _pendingPicks[f.path] = f;
      }
      setState(() {
        if (result.files.length != _noteImages.length ||
            List.generate(
                  result.files.length,
                  (i) => result.files[i].path,
                ).join('|') !=
                _noteImages.map((f) => f.path).join('|')) {
          _imagesChanged = true;
        }
        _noteImages = result.files;
        _noteCtrl.text = result.note;
      });
    } on Object {
      if (mounted) _errorText = '无法读取本机备注图片';
    }
  }

  Future<void> _save() async {
    if (_saving || ModalRoute.isCurrentOf(context) == false) return;
    final c = widget.controller;
    if (c.isReadOnlyBook) return;
    if (widget.existing?.syncStatus == SyncStatus.conflict) return;

    final targetAccountId = _activeFromAccountId;
    final fromAcc = _findAccount(targetAccountId);
    int? toAmount;
    if (_txType == TxType.transfer) {
      final toAcc = _findAccount(_transferToAccountId);
      if (fromAcc == null ||
          toAcc == null ||
          _transferFromAccountId == _transferToAccountId) {
        _errorText = '请选择不同的转出和转入账户';
        return;
      }
    } else if (fromAcc == null) {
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

    if (_txType == TxType.transfer && _isCrossCurrencyTransfer) {
      final toAcc = _findAccount(_transferToAccountId);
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
      final book = c.activeBookId;
      if (book == null ||
          book != _editingBookId ||
          c.currentUserId != _imageUser ||
          c.workspaceSessionId != _imageSession) {
        throw StateError('账本已切换，请重新打开录入');
      }
      Future<void> writeBill() async {
        if (c.activeBookId != book ||
            c.workspaceSessionId != _imageSession ||
            c.currentUserId != _imageUser) {
          throw StateError('账本已切换，请重新打开录入');
        }
        if (ex == null) {
          await c.createTransaction(
            id: _newRowId,
            accountId: targetAccountId!,
            txType: _txType,
            amount: amount,
            occurredAtMs: _occurredAt.toUtc().millisecondsSinceEpoch,
            toAccountId: _txType == TxType.transfer
                ? _transferToAccountId
                : null,
            categoryId: _txType == TxType.transfer ? null : _categoryId,
            toAmount: toAmount,
            note: noteText.isEmpty ? null : noteText,
            metadataPatch: metaPatch,
          );
        } else {
          await c.updateTransaction(
            ex.id,
            accountId: targetAccountId,
            txType: _txType,
            amount: amount,
            occurredAtMs: _occurredAt.toUtc().millisecondsSinceEpoch,
            toAccountId: _txType == TxType.transfer
                ? _transferToAccountId
                : null,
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
      }

      if (widget.duplicateFrom != null) await _loadImages();
      if (_imagesChanged ||
          (widget.duplicateFrom != null && _noteImages.isNotEmpty)) {
        await LocalNoteImages.instance.save(
          user: _imageUser,
          book: book,
          tx: ex?.id ?? _newRowId,
          photos: _noteImages,
          writeBill: writeBill,
        );
      } else {
        await writeBill();
      }
      _savedSuccessfully = true;
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        if (ex == null) {
          showTreazureSavedToast(context);
        } else {
          showTreazureToast(context, '已更新这笔账');
        }
        Navigator.of(context).pop(true);
      }
    } on LedgerValidationException catch (e) {
      if (mounted) _errorText = e.message;
    } on InsufficientRoleException {
      if (mounted) _errorText = kOwnerOnlyReasonText;
    } on FileSystemException {
      if (mounted) _errorText = '本机图片保存失败，请重试';
    } on FormatException catch (e) {
      if (mounted) _errorText = e.message;
    } on Object {
      if (mounted) _errorText = '保存失败，请检查输入后重试';
    }
    if (mounted && ModalRoute.isCurrentOf(context) != false) {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;
    final ex = widget.existing;
    final isConflictFrozen = ex?.syncStatus == SyncStatus.conflict;
    final readOnly = c.isReadOnlyBook || isConflictFrozen;

    final expenseAcc = _findAccount(_accountId);
    final transferFromAcc = _findAccount(_transferFromAccountId);
    final transferToAcc = _findAccount(_transferToAccountId);
    final activeFromAcc = _txType == TxType.transfer
        ? transferFromAcc
        : expenseAcc;

    final catTxType = _txType == TxType.income
        ? CategoryTxType.income
        : CategoryTxType.expense;
    final topCats = c.topCategoriesForTxType(catTxType);
    final subCats = c.subCategoriesOf(_selectedParentId);

    final dateText = formatEditorShortDateTime(_occurredAt);
    final bookName =
        c.currentBook?.name ?? c.activeBookEntry?.displayName ?? '默认账本';
    final canSwitchBook =
        !readOnly && ex == null && c.books.where((b) => !b.readOnly).length > 1;
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    final softKeyboardOpen = viewInsetsBottom > 0;
    final fromCur = activeFromAcc?.currency ?? c.currentBook?.currency ?? 'CNY';

    final editorContent = Column(
      children: [
        if (widget.asBottomSheet)
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 2),
            child: Center(
              child: Container(
                key: const Key('tx_editor_drag_handle'),
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: t.ink.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),

        // 1. 顶部栏：左关闭 + 居中三段页签（支出 / 收入 / 转账）
        Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            widget.asBottomSheet ? 4 : 10,
            16,
            8,
          ),
          child: Row(
            children: [
              GestureDetector(
                key: const Key('tx_editor_close_button'),
                onTap: _closeWithoutSaving,
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: t.surface,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: t.ink,
                      width: TreazureTheme.strokeHairline,
                    ),
                  ),
                  child: Icon(Icons.close_rounded, color: t.ink, size: 20),
                ),
              ),
              Expanded(
                child: Center(
                  child: _CatEarTypeToggle(
                    selectedType: _txType,
                    enabled: !readOnly,
                    onChanged: (nextType) {
                      if (nextType == _txType) return;
                      _editingToAmount = false;
                      _errorText = null;
                      setState(() {
                        _txType = nextType;
                        _syncCategorySelection();
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(width: 38),
            ],
          ),
        ),

        if (isConflictFrozen)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: StickyBanner(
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
          ),
        if (c.isReadOnlyBook)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: StickyBanner(
              title: '只读副本不能编辑或删除账单',
              accentColor: t.readOnlySurface,
              icon: Icons.lock_outline,
            ),
          ),

        // 2. 中部纵向可滚动区（支出 / 收入五列一级+行内二级气泡；转账上下胶囊账户卡与居中黄交换键）
        Expanded(
          child: _txType == TxType.transfer
              ? SingleChildScrollView(
                  key: const ValueKey('editor_body_transfer'),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                  child: _buildTransferBody(
                    context,
                    fromAcc: transferFromAcc,
                    toAcc: transferToAcc,
                    readOnly: readOnly,
                  ),
                )
              : SingleChildScrollView(
                  key: ValueKey('editor_body_$_txType'),
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                  child: RepaintBoundary(
                    child: _buildCategoryGridWithInlineBubble(
                      context,
                      topCats: topCats,
                      subCats: subCats,
                      readOnly: readOnly,
                    ),
                  ),
                ),
        ),

        // 3. 底部固定交互区：三模式统一约 108×36、13 间距、14 号居中文字胶囊（转账仅账本+时间左排）+ 备注与金额同行 + 错误提示
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BookInputSelectorBar(
                key: const Key('tx_bottom_selector_row'),
                pills: [
                  if (_txType != TxType.transfer)
                    BookInputSelector(
                      key: const Key('tx_selector_account'),
                      label: expenseAcc?.name ?? '选择账户',
                      onTap: readOnly
                          ? null
                          : () => _pickAccount(isTarget: false),
                    ),
                  BookInputSelector(
                    key: const Key('tx_selector_book'),
                    label: bookName,
                    onTap: canSwitchBook ? _pickBook : null,
                  ),
                  BookInputSelector(
                    key: const Key('tx_selector_time'),
                    label: dateText,
                    onTap: readOnly ? null : _pickDateTime,
                    fitText: true,
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // 备注（左，含小票添加入口）+ 金额（右）同行（支出 / 收入 / 转账共用，对齐 05 正式原型）
              Container(
                key: const Key('tx_note_amount_row'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: t.divider,
                    width: TreazureTheme.strokeHairline,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Tooltip(
                            message: '添加备注和图片',
                            child: InkWell(
                              key: const Key('tx_note_receipt_button'),
                              borderRadius: BorderRadius.circular(8),
                              onTap: readOnly ? null : _editReceipt,
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Icon(
                                  Icons.add_photo_alternate_outlined,
                                  size: 18,
                                  color: _noteImages.isNotEmpty
                                      ? t.coralInk
                                      : t.inkSoft,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: TextField(
                              key: const Key('tx_note_field'),
                              controller: _noteCtrl,
                              enabled: !readOnly,
                              style: t.bodyMd,
                              decoration: InputDecoration(
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                filled: false,
                                hintText: _receipt == null
                                    ? '备注（选填）'
                                    : '已附小票 · 备注…',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 1.2,
                      height: 24,
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      color: t.divider,
                    ),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: readOnly
                          ? null
                          : () {
                              if (_editingToAmount) {
                                _editingToAmount = false;
                              }
                            },
                      child: ConstrainedBox(
                        key: const Key('tx_amount_box'),
                        constraints: const BoxConstraints(
                          minWidth: 76,
                          maxWidth: 164,
                        ),
                        child: AnimatedBuilder(
                          animation: Listenable.merge([
                            _rawAmountNotifier,
                            _editingToAmountNotifier,
                          ]),
                          builder: (context, _) {
                            final rawAmt = _rawAmount;
                            final editingTarget =
                                _editingToAmount && _isCrossCurrencyTransfer;
                            final fromMinor = evaluateAmountExpression(
                              rawAmt,
                              currency: fromCur,
                            );
                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.baseline,
                                    textBaseline: TextBaseline.alphabetic,
                                    children: [
                                      Text(
                                        currencySpecOf(fromCur).symbol,
                                        style: t.headlineSm,
                                      ),
                                      const SizedBox(width: 2),
                                      Text(
                                        rawAmt.isEmpty ? '0' : rawAmt,
                                        key: const Key('tx_amount_display'),
                                        style: t.amountLg.copyWith(
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                      if (!readOnly && !editingTarget) ...[
                                        const SizedBox(width: 3),
                                        const _AmountCaret(),
                                      ],
                                    ],
                                  ),
                                ),
                                if ((rawAmt.contains('+') ||
                                        rawAmt.contains('-')) &&
                                    fromMinor != null)
                                  Text(
                                    '= ${formatMoney(fromMinor, currency: fromCur)}',
                                    style: t.labelSm.copyWith(color: t.mintInk),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                              ],
                            );
                          },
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
                            padding: const EdgeInsets.only(top: 6),
                            child: Container(
                              key: const Key('tx_editor_error_banner'),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: t.coralSoft,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: t.coralInk),
                              ),
                              child: Text(
                                errorText,
                                style: t.labelMd.copyWith(color: t.coralInk),
                              ),
                            ),
                          ),
                  );
                },
              ),
            ],
          ),
        ),

        // 4. 底部固定单手贴纸数字键盘（系统软键盘弹起时自动收起并提供紧凑保存条防溢出）
        if (!readOnly && !softKeyboardOpen)
          AnimatedBuilder(
            animation: _editingToAmountNotifier,
            builder: (context, _) {
              final editingTarget =
                  _editingToAmount && _isCrossCurrencyTransfer;
              final activeCurrency = editingTarget
                  ? (transferToAcc?.currency ?? 'CNY')
                  : fromCur;
              return AmountKeypad(
                key: const Key('tx_amount_keypad'),
                rawInput: editingTarget ? _rawToAmount : _rawAmount,
                readInput: () => editingTarget ? _rawToAmount : _rawAmount,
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
          )
        else if (!readOnly && softKeyboardOpen)
          Container(
            key: const Key('tx_soft_keyboard_bar'),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            decoration: BoxDecoration(
              color: t.surface,
              border: Border(
                top: BorderSide(
                  color: t.ink,
                  width: TreazureTheme.strokeHairline,
                ),
              ),
            ),
            child: Row(
              children: [
                TactileButton(
                  label: '数字键盘',
                  icon: Icons.dialpad_rounded,
                  compact: true,
                  variant: TactileButtonVariant.secondary,
                  onPressed: () => FocusScope.of(context).unfocus(),
                ),
                const Spacer(),
                TactileButton(
                  key: const Key('tx_save_button'),
                  label: _saving
                      ? '保存中…'
                      : (_txType == TxType.transfer ? '保存转账' : '保存'),
                  compact: true,
                  onPressed: _saving ? null : _save,
                ),
              ],
            ),
          ),
      ],
    );

    final guardedContent = PopScope(
      canPop: !_saving,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && !_savedSuccessfully) {
          unawaited(_restoreInitialBookIfNeeded());
        }
      },
      child: AbsorbPointer(absorbing: _saving, child: editorContent),
    );
    if (widget.asBottomSheet) {
      final mediaSize = MediaQuery.sizeOf(context);
      final maxAvailable = (mediaSize.height - viewInsetsBottom - 40.0).clamp(
        240.0,
        mediaSize.height,
      );
      final sheetHeight = (mediaSize.height * 0.88).clamp(240.0, maxAvailable);
      return Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1.0,
        child: Padding(
          padding: EdgeInsets.only(bottom: viewInsetsBottom),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SizedBox(
              height: sheetHeight,
              width: double.infinity,
              child: Container(
                key: const Key('tx_editor_sheet'),
                decoration: BoxDecoration(
                  color: t.canvas,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(TreazureTheme.radiusXl),
                  ),
                  border: Border(
                    top: BorderSide(
                      color: t.ink,
                      width: TreazureTheme.strokeRegular,
                    ),
                    left: BorderSide(
                      color: t.ink,
                      width: TreazureTheme.strokeRegular,
                    ),
                    right: BorderSide(
                      color: t.ink,
                      width: TreazureTheme.strokeRegular,
                    ),
                  ),
                  boxShadow: t.hardLg,
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(TreazureTheme.radiusXl - 2),
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: SafeArea(
                      top: false,
                      bottom: !softKeyboardOpen,
                      child: guardedContent,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(body: SafeArea(bottom: false, child: guardedContent));
  }

  void _swapTransferAccounts() {
    if (!_canSwapTransferAccounts) return;
    final wasCrossCurrency = _isCrossCurrencyTransfer;
    final prevFrom = _transferFromAccountId;
    final prevTo = _transferToAccountId;
    final prevRawFrom = _rawAmount;
    final prevRawTo = _rawToAmount;
    setState(() {
      _transferFromAccountId = prevTo;
      _transferToAccountId = prevFrom;
      if (wasCrossCurrency) {
        _rawAmount = prevRawTo;
        _rawToAmount = prevRawFrom;
      }
    });
    _editingToAmount = false;
    _errorText = null;
  }

  /// 构建支出 / 收入共用五列分类网格：
  /// - 所有一级分类纵向全量展示可滚动（不设更多/收起）；
  /// - 一级与二级使用完全相同的 5 列等宽与同尺寸图标逐列对齐；
  /// - 仅在当前选中一级分类所在行的正下方展开二级气泡，带指向该列的尖角。
  Widget _buildCategoryGridWithInlineBubble(
    BuildContext context, {
    required List<Category> topCats,
    required List<Category> subCats,
    required bool readOnly,
  }) {
    if (topCats.isEmpty) {
      return const SizedBox.shrink(key: Key('tx_category_grid'));
    }

    final rowCount =
        (topCats.length + _categoryColumns - 1) ~/ _categoryColumns;
    final rows = <Widget>[];

    for (var rowIdx = 0; rowIdx < rowCount; rowIdx++) {
      final start = rowIdx * _categoryColumns;
      final end = (start + _categoryColumns).clamp(0, topCats.length);
      final rowCats = topCats.sublist(start, end);

      int? selectedColInRow;
      for (var col = 0; col < rowCats.length; col++) {
        if (rowCats[col].id == _selectedParentId) {
          selectedColInRow = col;
          break;
        }
      }

      if (rowIdx > 0) {
        rows.add(const SizedBox(height: 8));
      }

      rows.add(
        Padding(
          key: Key('tx_category_row_$rowIdx'),
          padding: const EdgeInsets.symmetric(
            horizontal: TreazureTheme.strokeHairline,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var col = 0; col < _categoryColumns; col++)
                Expanded(
                  child: col < rowCats.length
                      ? Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: _CategoryGridTile(
                            key: Key('tx_parent_cat_${rowCats[col].id}'),
                            iconKey: Key(
                              'tx_parent_cat_icon_${rowCats[col].id}',
                            ),
                            label: rowCats[col].name,
                            icon: categoryIconData(rowCats[col].icon),
                            candyColor: categoryCandyColor(
                              rowCats[col].colorHex,
                              rowCats[col].icon,
                            ),
                            selected: _selectedParentId == rowCats[col].id,
                            onTap: readOnly
                                ? null
                                : () {
                                    final cat = rowCats[col];
                                    final subs = widget.controller
                                        .subCategoriesOf(cat.id);
                                    setState(() {
                                      if (_selectedParentId == cat.id &&
                                          subs.isNotEmpty) {
                                        _subCategoriesExpanded =
                                            !_subCategoriesExpanded;
                                      } else {
                                        _selectedParentId = cat.id;
                                        _categoryId = subs.isNotEmpty
                                            ? subs.first.id
                                            : cat.id;
                                        _subCategoriesExpanded =
                                            subs.isNotEmpty;
                                      }
                                    });
                                  },
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
            ],
          ),
        ),
      );

      final showBubbleForRow =
          selectedColInRow != null &&
          _subCategoriesExpanded &&
          subCats.isNotEmpty;
      if (showBubbleForRow) {
        rows.add(
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: _SubCategoryBubble(
              key: const Key('tx_sub_category_panel'),
              columns: _categoryColumns,
              pointerColumn: selectedColInRow,
              subCats: subCats,
              selectedSubId: _categoryId,
              readOnly: readOnly,
              onSelectSub: (subId) => setState(() => _categoryId = subId),
            ),
          ),
        );
      }
    }

    return Column(
      key: const Key('tx_category_grid'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: rows,
    );
  }

  /// 转账区（对照正式稿 `node 38:5675` 及相邻状态）：
  /// - 上转出、下转入两条胶囊账户卡，无框外标题；
  /// - 未选仅居中显示「转出账户 / 转入账户」；选中后左图标+名称、右余额；
  /// - 中间等长上下半箭头黄色交换键（仅双方均已选且非只读时可用）；
  /// - 仅在所选两账户跨币种时展开跨币种实收输入区，不干扰普通同币种界面。
  Widget _buildTransferBody(
    BuildContext context, {
    required Account? fromAcc,
    required Account? toAcc,
    required bool readOnly,
  }) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;
    final balances = c.accountBalances;
    final masked = c.privacyMasked;
    final swapEnabled = !readOnly && _canSwapTransferAccounts;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TransferAccountCapsule(
          key: const Key('tx_transfer_from_account'),
          balanceKey: const Key('tx_transfer_from_balance'),
          placeholder: '转出账户',
          account: fromAcc,
          balanceMinorUnits: fromAcc == null
              ? null
              : (balances[fromAcc.id] ?? fromAcc.initialBalance),
          masked: masked,
          readOnly: readOnly,
          iconBuilder: _accountIconForType,
          badgeBgBuilder: _accountBadgeBgForType,
          onTap: readOnly
              ? null
              : () => _pickAccount(isTarget: false, forTransfer: true),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Center(
            child: Semantics(
              button: true,
              enabled: swapEnabled,
              label: '交换转出与转入账户',
              child: Tooltip(
                message: swapEnabled ? '交换转出与转入账户' : '请先选择转出和转入账户',
                child: GestureDetector(
                  key: const Key('tx_transfer_swap_button'),
                  behavior: HitTestBehavior.opaque,
                  onTap: swapEnabled ? _swapTransferAccounts : null,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: swapEnabled ? t.butter : t.surfaceSunken,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: swapEnabled ? t.ink : t.divider,
                        width: TreazureTheme.strokeRegular,
                      ),
                      boxShadow: swapEnabled ? t.hardSm : const [],
                    ),
                    child: Center(
                      child: CustomPaint(
                        key: const Key('tx_transfer_swap_icon'),
                        size: const Size(20, 20),
                        painter: _HalfArrowSwapPainter(
                          color: swapEnabled ? t.onAccentInk : t.inkFaint,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        _TransferAccountCapsule(
          key: const Key('tx_transfer_to_account'),
          balanceKey: const Key('tx_transfer_to_balance'),
          placeholder: '转入账户',
          account: toAcc,
          balanceMinorUnits: toAcc == null
              ? null
              : (balances[toAcc.id] ?? toAcc.initialBalance),
          masked: masked,
          readOnly: readOnly,
          iconBuilder: _accountIconForType,
          badgeBgBuilder: _accountBadgeBgForType,
          onTap: readOnly
              ? null
              : () => _pickAccount(isTarget: true, forTransfer: true),
        ),
        if (_isCrossCurrencyTransfer && fromAcc != null && toAcc != null) ...[
          const SizedBox(height: 14),
          _buildCrossCurrencyPanel(
            context,
            fromAcc: fromAcc,
            toAcc: toAcc,
            readOnly: readOnly,
          ),
        ],
      ],
    );
  }

  Widget _buildCrossCurrencyPanel(
    BuildContext context, {
    required Account fromAcc,
    required Account toAcc,
    required bool readOnly,
  }) {
    final t = TreazureTheme.of(context);
    final fromCur = fromAcc.currency;
    final toCur = toAcc.currency;

    return AnimatedBuilder(
      animation: Listenable.merge([
        _rawAmountNotifier,
        _rawToAmountNotifier,
        _editingToAmountNotifier,
      ]),
      builder: (context, _) {
        final fromMinor = evaluateAmountExpression(
          _rawAmount,
          currency: fromCur,
        );
        final toMinor = evaluateAmountExpression(_rawToAmount, currency: toCur);
        final editingTarget = _editingToAmount;

        return GestureDetector(
          key: const Key('tx_transfer_cross_currency_card'),
          behavior: HitTestBehavior.opaque,
          onTap: readOnly ? null : () => _editingToAmount = true,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: t.mint.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: editingTarget ? t.ink : t.divider,
                width: TreazureTheme.strokeRegular,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('转入实收 ($toCur)', style: t.labelMd),
                    Text(
                      formatExchangeRatio(
                        fromMinor ?? 0,
                        fromCur,
                        toMinor ?? 0,
                        toCur,
                      ),
                      style: t.labelSm.copyWith(color: t.inkSoft),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      currencySpecOf(toCur).symbol,
                      style: t.headlineSm.copyWith(color: t.mintInk),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          _rawToAmount.isEmpty ? '0' : _rawToAmount,
                          key: const Key('tx_transfer_to_amount_display'),
                          style: t.amountLg.copyWith(
                            color: t.mintInk,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                    if (!readOnly && editingTarget) ...[
                      const SizedBox(width: 3),
                      const _AmountCaret(),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 转账页上下胶囊账户卡：未选仅居中占位文案；选中左图标+名称、右余额，无框外标题。
class _TransferAccountCapsule extends StatelessWidget {
  const _TransferAccountCapsule({
    super.key,
    required this.balanceKey,
    required this.placeholder,
    required this.account,
    required this.balanceMinorUnits,
    required this.masked,
    required this.readOnly,
    required this.iconBuilder,
    required this.badgeBgBuilder,
    required this.onTap,
  });

  final Key balanceKey;
  final String placeholder;
  final Account? account;
  final int? balanceMinorUnits;
  final bool masked;
  final bool readOnly;
  final IconData Function(String accountType) iconBuilder;
  final Color Function(TreazureTheme t, String accountType) badgeBgBuilder;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final acc = account;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        height: 58,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: readOnly ? t.readOnlySurface : t.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: readOnly ? t.readOnlyInk : t.ink,
            width: TreazureTheme.strokeRegular,
          ),
          boxShadow: readOnly ? const [] : t.hardSm,
        ),
        child: acc == null
            ? Center(
                child: Text(
                  placeholder,
                  style: t.labelLg.copyWith(
                    fontSize: 15,
                    color: t.inkSoft,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              )
            : Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: readOnly
                          ? t.readOnlySurface
                          : badgeBgBuilder(t, acc.accountType),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: readOnly ? t.readOnlyInk : t.ink,
                        width: TreazureTheme.strokeHairline,
                      ),
                    ),
                    child: Icon(
                      iconBuilder(acc.accountType),
                      size: 18,
                      color: readOnly ? t.readOnlyInk : t.onAccentInk,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      acc.name,
                      style: t.labelLg.copyWith(
                        fontSize: 15,
                        color: readOnly ? t.readOnlyInk : t.ink,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 10),
                  if (masked)
                    Text(
                      '****',
                      key: balanceKey,
                      style: t.labelLg.copyWith(color: t.inkSoft),
                    )
                  else
                    MoneyText(
                      key: balanceKey,
                      minorUnits: balanceMinorUnits ?? acc.initialBalance,
                      currency: acc.currency,
                      size: MoneySize.md,
                      color: (balanceMinorUnits ?? acc.initialBalance) < 0
                          ? t.coralInk
                          : t.ink,
                    ),
                ],
              ),
      ),
    );
  }
}

/// 等长上下半箭头交换图标（左竖向上半箭头、右竖向下半箭头）。
class _HalfArrowSwapPainter extends CustomPainter {
  const _HalfArrowSwapPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final topY = size.height * 0.18;
    final bottomY = size.height * 0.82;
    final leftX = size.width * 0.36;
    final rightX = size.width * 0.64;
    final barbDx = size.width * 0.18;
    final barbDy = size.height * 0.18;

    // 左侧等长向上半箭头
    final upPath = Path()
      ..moveTo(leftX, bottomY)
      ..lineTo(leftX, topY)
      ..lineTo(leftX - barbDx, topY + barbDy);
    canvas.drawPath(upPath, paint);

    // 右侧等长向下半箭头
    final downPath = Path()
      ..moveTo(rightX, topY)
      ..lineTo(rightX, bottomY)
      ..lineTo(rightX + barbDx, bottomY - barbDy);
    canvas.drawPath(downPath, paint);
  }

  @override
  bool shouldRepaint(_HalfArrowSwapPainter oldDelegate) =>
      color != oldDelegate.color;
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
    final activeBorder = Border.all(
      color: t.ink,
      width: TreazureTheme.strokeHairline,
    );
    return SizedBox(
      width: 228,
      child: TreazureSlidingSegment<int>(
        value: selectedType,
        enabled: enabled,
        onChanged: onChanged,
        backgroundColor: t.surfaceSunken,
        borderColor: t.ink,
        shadows: const [],
        textStyle: t.labelMd,
        itemPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        options: [
          TreazureSlidingSegmentOption<int>(
            value: TxType.expense,
            label: '支出',
            activeColor: t.mint,
            activeTextColor: t.onAccentInk,
            inactiveTextColor: t.inkSoft,
            indicatorBorder: activeBorder,
          ),
          TreazureSlidingSegmentOption<int>(
            value: TxType.income,
            label: '收入',
            activeColor: t.mint,
            activeTextColor: t.onAccentInk,
            inactiveTextColor: t.inkSoft,
            indicatorBorder: activeBorder,
          ),
          TreazureSlidingSegmentOption<int>(
            value: TxType.transfer,
            label: '转账',
            activeColor: t.mint,
            activeTextColor: t.onAccentInk,
            inactiveTextColor: t.inkSoft,
            indicatorBorder: activeBorder,
          ),
        ],
      ),
    );
  }
}

/// 一级与二级共用的等宽分类项：统一 40×40 图标尺寸 + 短标签，确保逐列严格对齐。
class _CategoryGridTile extends StatelessWidget {
  const _CategoryGridTile({
    super.key,
    required this.iconKey,
    required this.label,
    required this.icon,
    required this.candyColor,
    required this.selected,
    required this.onTap,
    this.isSubCategory = false,
  });

  final Key iconKey;
  final String label;
  final IconData icon;
  final Color candyColor;
  final bool selected;
  final VoidCallback? onTap;
  final bool isSubCategory;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final bgColor = selected
        ? t.mint
        : (isSubCategory ? t.surface : candyColor);
    final borderColor = selected
        ? t.mintInk
        : (isSubCategory ? t.divider : t.ink);
    final iconColor = selected
        ? t.onAccentInk
        : (isSubCategory ? t.ink : t.onAccentInk);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              key: iconKey,
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: borderColor,
                  width: selected ? 1.5 : TreazureTheme.strokeHairline,
                ),
              ),
              child: Icon(icon, size: 20, color: iconColor),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: t.labelSm.copyWith(
                color: selected ? t.mintInk : t.ink,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// 带向上尖角的二级分类气泡，仅在选中一级所在行下方展开，并与上方 5 列逐列对齐。
class _SubCategoryBubble extends StatelessWidget {
  const _SubCategoryBubble({
    super.key,
    required this.columns,
    required this.pointerColumn,
    required this.subCats,
    required this.selectedSubId,
    required this.readOnly,
    required this.onSelectSub,
  });

  final int columns;
  final int pointerColumn;
  final List<Category> subCats;
  final String? selectedSubId;
  final bool readOnly;
  final ValueChanged<String> onSelectSub;

  static const double _pointerWidth = 14;
  static const double _pointerHeight = 7;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final subRowCount = (subCats.length + columns - 1) ~/ columns;

    return LayoutBuilder(
      builder: (context, constraints) {
        final colWidth = constraints.maxWidth / columns;
        final pointerCenterX = (pointerColumn + 0.5) * colWidth;
        final pointerLeft = (pointerCenterX - _pointerWidth / 2).clamp(
          10.0,
          (constraints.maxWidth - _pointerWidth - 10.0).clamp(
            10.0,
            constraints.maxWidth,
          ),
        );

        return Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              margin: const EdgeInsets.only(top: _pointerHeight - 1),
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: t.surfaceSunken,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: t.divider,
                  width: TreazureTheme.strokeHairline,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var r = 0; r < subRowCount; r++) ...[
                    if (r > 0) const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var col = 0; col < columns; col++)
                          Expanded(
                            child: (r * columns + col) < subCats.length
                                ? Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 3,
                                    ),
                                    child: _CategoryGridTile(
                                      key: Key(
                                        'tx_sub_cat_${subCats[r * columns + col].id}',
                                      ),
                                      iconKey: Key(
                                        'tx_sub_cat_icon_${subCats[r * columns + col].id}',
                                      ),
                                      label: subCats[r * columns + col].name,
                                      icon: categoryIconData(
                                        subCats[r * columns + col].icon,
                                      ),
                                      candyColor: categoryCandyColor(
                                        subCats[r * columns + col].colorHex,
                                        subCats[r * columns + col].icon,
                                      ),
                                      selected:
                                          selectedSubId ==
                                          subCats[r * columns + col].id,
                                      isSubCategory: true,
                                      onTap: readOnly
                                          ? null
                                          : () => onSelectSub(
                                              subCats[r * columns + col].id,
                                            ),
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            AnimatedPositioned(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 115),
              curve: Curves.easeOutCubic,
              left: pointerLeft,
              top: 0,
              width: _pointerWidth,
              height: _pointerHeight,
              child: CustomPaint(
                key: const Key('tx_sub_category_pointer'),
                painter: _BubblePointerPainter(
                  fillColor: t.surfaceSunken,
                  borderColor: t.divider,
                  strokeWidth: TreazureTheme.strokeHairline,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _BubblePointerPainter extends CustomPainter {
  const _BubblePointerPainter({
    required this.fillColor,
    required this.borderColor,
    required this.strokeWidth,
  });

  final Color fillColor;
  final Color borderColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final fillPath = Path()
      ..moveTo(0, size.height)
      ..lineTo(size.width / 2, 0)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(
      fillPath,
      Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill,
    );

    final borderPath = Path()
      ..moveTo(0, size.height)
      ..lineTo(size.width / 2, 0)
      ..lineTo(size.width, size.height);
    canvas.drawPath(
      borderPath,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_BubblePointerPainter oldDelegate) =>
      fillColor != oldDelegate.fillColor ||
      borderColor != oldDelegate.borderColor ||
      strokeWidth != oldDelegate.strokeWidth;
}

/// No continuous frame callbacks while the keypad is idle.
class _AmountCaret extends StatelessWidget {
  const _AmountCaret();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 2,
      height: 22,
      decoration: BoxDecoration(
        color: TreazureTheme.of(context).mintInk,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}
