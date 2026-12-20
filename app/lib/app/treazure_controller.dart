/// Treazure 应用状态总控：连接本地 Drift 双库、SyncEngine、认证/共享接口与 UI。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:material_ui/material_ui.dart';

import '../core/logging/structured_log.dart';
import '../core/local_note_images.dart';
import '../data/local/app_database.dart';
import '../data/local/connection/connection_manager.dart';
import '../data/local/connection/native_connection.dart';
import '../data/local/daos/ledger_dao.dart';
import '../data/local/daos/sync_dao.dart';
import '../data/local/registry_database.dart';
import '../data/local/safe_database_opener.dart';
import '../data/local/session_storage.dart';
import '../data/remote/dio_auth_book_api.dart';
import '../data/remote/dio_sync_api.dart';
import '../data/sync/sync_catalog.dart';
import '../data/sync/sync_engine.dart';
import '../data/sync/sync_outcome.dart';
import '../data/sync/sync_results.dart';
import '../domain/ledger/ledger_exceptions.dart';
import '../domain/ledger/ledger_rules.dart';
import '../domain/ledger/money.dart';
import '../domain/seed/seed_ids.dart';
import '../domain/sync/app_terminology.dart';
import '../domain/sync/auth_models.dart';
import '../domain/sync/pause_reason.dart';
import '../domain/sync/sync_api.dart';
import '../domain/sync/sync_entity.dart';
import '../domain/sync/sync_models.dart';
import '../domain/sync/sync_trigger.dart';

/// 账单视图模型（联接账户、分类与同步/冲突元数据）。
class TransactionViewItem {
  const TransactionViewItem({
    required this.row,
    required this.accountName,
    required this.accountCurrency,
    this.toAccountName,
    this.toAccountCurrency,
    this.categoryName,
    this.parentCategoryName,
    this.leafCategoryName,
    this.categoryIcon,
    this.categoryColorHex,
    this.metadata = const {},
    this.tagsList = const [],
    this.localDate = '',
    this.localYear = 0,
    this.localMonth = 0,
    this.localDay = 0,
    this.searchHaystack = '',
    this.refundedAmount = 0,
    this.refundCount = 0,
    this.refundOfTxId,
    this.sameMonthRefundedAmount = 0,
    this.isCrossMonthRefund = false,
  });

  final LedgerTransaction row;
  final String accountName;
  final String accountCurrency;
  final String? toAccountName;
  final String? toAccountCurrency;
  final String? categoryName;
  final String? parentCategoryName;
  final String? leafCategoryName;
  final String? categoryIcon;
  final String? categoryColorHex;
  final Map<String, Object?> metadata;
  final List<String> tagsList;
  final String localDate;
  final int localYear;
  final int localMonth;
  final int localDay;
  final String searchHaystack;
  final int refundedAmount;
  final int refundCount;
  final String? refundOfTxId;

  /// 与原支出同月的退款合计（支出行净额化扣减用，SHARE-30 M6）。
  final int sameMonthRefundedAmount;

  /// 退款行标记：退款所属月与原支出月不同（现金流入记入退款月）。
  final bool isCrossMonthRefund;

  bool get isRefund =>
      metadata[kTxMetadataRecordKind] == TxRecordKind.refund;

  int get filterType => isRefund ? refundFilterType : row.txType;

  bool get hasRefund => row.txType == TxType.expense && refundedAmount > 0;

  bool get isFullyRefunded =>
      row.txType == TxType.expense &&
      row.amount > 0 &&
      refundedAmount >= row.amount;

  bool get isPartiallyRefunded => hasRefund && !isFullyRefunded;

  int get netExpenseAmount => row.txType == TxType.expense
      ? computeNetExpenseAmount(
          originalAmount: row.amount,
          refundedAmount: sameMonthRefundedAmount,
        )
      : 0;

  int get refundableRemaining => row.txType == TxType.expense
      ? computeNetExpenseAmount(
          originalAmount: row.amount,
          refundedAmount: refundedAmount,
        )
      : 0;

  String? get receiptText {
    final v = metadata['receipt'];
    return v is String && v.trim().isNotEmpty ? v.trim() : null;
  }

  String? get locationText {
    final v = metadata['location'];
    return v is String && v.trim().isNotEmpty ? v.trim() : null;
  }
}

/// 预览模式只读数据快照。
class PreviewSnapshotData {
  const PreviewSnapshotData({
    required this.snapshotId,
    required this.epoch,
    required this.snapshotSeq,
    required this.book,
    required this.accounts,
    required this.balances,
    required this.categories,
    required this.transactions,
  });

  final String snapshotId;
  final int epoch;
  final int snapshotSeq;
  final Book? book;
  final List<Account> accounts;
  final Map<String, int> balances;
  final List<Category> categories;
  final List<LedgerTransaction> transactions;
}

/// 本地未同步改变分类统计（用于 409 三选一向导与 Hard Reset 二次确认）。
class LocalUnsyncedBreakdown {
  const LocalUnsyncedBreakdown({
    required this.offlineCreatedTxs,
    required this.modifiedSyncedTxs,
    required this.deletedSyncedTxs,
    required this.otherDirtyRows,
    required this.openConflicts,
  });

  final List<LedgerTransaction> offlineCreatedTxs;
  final List<LedgerTransaction> modifiedSyncedTxs;
  final List<LedgerTransaction> deletedSyncedTxs;
  final int otherDirtyRows;
  final int openConflicts;

  int get totalDirtyRows =>
      offlineCreatedTxs.length +
      modifiedSyncedTxs.length +
      deletedSyncedTxs.length +
      otherDirtyRows;

  bool get hasChanges => totalDirtyRows > 0 || openConflicts > 0;
}

/// 筛选抽屉中的账户选项（携带所属账本元数据以支持多账本聚合）。
class FilterAccountOption {
  const FilterAccountOption({
    required this.bookId,
    required this.bookName,
    required this.accountId,
    required this.accountName,
    required this.currency,
  });

  final String bookId;
  final String bookName;
  final String accountId;
  final String accountName;
  final String currency;
}

/// 经当前用户账本目录鉴权后的多账本聚合快照。
///
/// 严禁越权读取不在当前用户目录中的账本；任何未登记 ID 会被显式拒绝并记录在
/// [rejectedBookIds]，本地缺失或打开失败的账本记录在 [unavailableBookIds]，不伪造成功。
class MultiBookFilterSnapshot {
  const MultiBookFilterSnapshot({
    required this.authorizedBookIds,
    required this.rejectedBookIds,
    required this.unavailableBookIds,
    required this.transactions,
    required this.accounts,
    required this.actors,
    required this.categoryParentsByBook,
    this.abortedBySessionChange = false,
  });

  static const MultiBookFilterSnapshot aborted = MultiBookFilterSnapshot(
    authorizedBookIds: [],
    rejectedBookIds: [],
    unavailableBookIds: [],
    transactions: [],
    accounts: [],
    actors: [],
    categoryParentsByBook: {},
    abortedBySessionChange: true,
  );

  final List<String> authorizedBookIds;
  final List<String> rejectedBookIds;
  final List<String> unavailableBookIds;
  final List<TransactionViewItem> transactions;
  final List<FilterAccountOption> accounts;
  final List<String> actors;
  final Map<String, Map<String, String?>> categoryParentsByBook;
  final bool abortedBySessionChange;
}

class TreazureController extends ChangeNotifier {
  TreazureController({
    required this.sessionStorage,
    required this.tokenStore,
    required this.dbManager,
    required this.syncApi,
    required this.authBookApi,
    required this.syncEngine,
    required this.log,
    Future<File> Function(String userId, String bookId)? bookFileProvider,
    Future<File> Function(String userId, String bookId)? previewFileProvider,
    QueryExecutor Function(File file)? previewExecutorProvider,
    Future<void> Function(AppDatabase db)? healthProbe,
    int Function()? clock,
    this._apiBaseUrl,
    this._onApiBaseUrlChanged,
  }) : _bookFileProvider = bookFileProvider ?? bookDatabaseFile,
       _previewFileProvider = previewFileProvider ?? previewDatabaseFile,
       _previewExecutorProvider =
           previewExecutorProvider ?? openReadOnlyDatabaseFile,
       _clock = clock ?? _systemClock,
       _dbProvider = syncEngine.databases is LocalDatabaseProvider
           ? syncEngine.databases as LocalDatabaseProvider
           : null {
    _safeOpener = SafeDatabaseOpener(
      manager: dbManager,
      log: log,
      bookFileProvider: _bookFileProvider,
      healthProbe: healthProbe,
      clock: _clock,
    );
  }

  /// 生产环境默认装配入口。
  static Future<TreazureController> createDefault({
    String? baseUrl,
  }) async {
    final storage = FileSessionStorage();
    final tokenStore = PersistentSyncTokenStore(storage);
    final session = await tokenStore.snapshot();
    final log = await openLocalStructuredLog();
    wireForeignKeyViolationLogging(log);

    final effectiveBaseUrl =
        baseUrl ?? session.apiBaseUrl ?? defaultPlatformApiBaseUrl();
    final manager = LocalDatabaseManager();
    final dbProvider = LocalDatabaseProvider(manager);
    final dio = createTreazureDio(
      baseUrl: effectiveBaseUrl,
      tokenStore: tokenStore,
    );
    final syncApi = DioSyncApi(dio: dio, deviceId: session.deviceId);
    final authBookApi = DioAuthBookApi(dio: dio, deviceId: session.deviceId);
    final engine = SyncEngine(
      api: syncApi,
      databases: dbProvider,
      openRegistry: manager.openRegistry,
      log: log,
      deviceId: session.deviceId,
    );

    return TreazureController(
      sessionStorage: storage,
      tokenStore: tokenStore,
      dbManager: manager,
      syncApi: syncApi,
      authBookApi: authBookApi,
      syncEngine: engine,
      log: log,
      apiBaseUrl: effectiveBaseUrl,
      onApiBaseUrlChanged: (next) {
        dio.options.baseUrl = next;
      },
    );
  }

  static int _systemClock() => DateTime.now().toUtc().millisecondsSinceEpoch;

  final SessionStorage sessionStorage;
  final PersistentSyncTokenStore tokenStore;
  final LocalDatabaseManager dbManager;
  final SyncApi syncApi;
  final AuthBookApi authBookApi;
  final SyncEngine syncEngine;
  final LocalStructuredLog log;
  final Future<File> Function(String userId, String bookId) _bookFileProvider;
  final Future<File> Function(String userId, String bookId) _previewFileProvider;
  final QueryExecutor Function(File file) _previewExecutorProvider;
  final int Function() _clock;
  final LocalDatabaseProvider? _dbProvider;
  final void Function(String nextUrl)? _onApiBaseUrlChanged;
  String? _apiBaseUrl;
  late final SafeDatabaseOpener _safeOpener;

  // —— 状态 ——
  bool _initialized = false;
  bool _disposed = false;
  bool _busy = false;
  bool _syncingNow = false;
  String? _statusMessage;
  SessionSnapshot _session = const SessionSnapshot(deviceId: 'init');
  RegistryDatabase? _registry;
  AppDatabase? _activeDb;
  String? _activeBookId;

  List<BookEntry> _books = const [];
  final Map<String, List<RemoteMember>> _membersByBook = {};
  Book? _currentBook;
  SyncState? _currentSyncState;
  List<Account> _accounts = const [];
  Map<String, int> _accountBalances = const {};
  List<Category> _categories = const [];
  List<LedgerTransaction> _transactions = const [];
  List<SyncConflict> _openConflicts = const [];
  List<SyncConflict> _historyConflicts = const [];
  List<LedgerTransaction> _rejectedTransactions = const [];
  List<Account> _rejectedAccounts = const [];
  List<Category> _rejectedCategories = const [];
  SyncOutboxBatch? _pendingOutboxBatch;
  int? _backoffRemainingSeconds;
  Timer? _backoffTimer;

  List<RemoteSnapshot> _snapshots = const [];
  PreviewSnapshotData? _previewData;
  CorruptRescueNotice? _corruptRescueNotice;
  SyncRoundResult? _lastSyncResult;
  EpochChange? _lastEpochChange;

  // —— 热路径视图与聚合缓存（仅在数据变化时失效，UI 偏好变化不失效） ——
  int _dataVersion = 0;
  int _workspaceSessionId = 0;
  final ValueNotifier<ThemeMode> _themeModeNotifier = ValueNotifier<ThemeMode>(
    ThemeMode.system,
  );
  Map<String, int>? _cachedNetAssets;
  List<Account>? _cachedActiveAccounts;
  List<Category>? _cachedActiveCategories;
  List<LedgerTransaction>? _cachedActiveTransactions;
  Map<String, Account>? _cachedAccountById;
  Map<String, Category>? _cachedCategoryById;
  Map<String, TransactionViewItem>? _cachedViewById;
  Map<int, List<TransactionViewItem>>? _cachedViewsByMonth;
  Map<int, List<Category>>? _cachedTopCategoriesByTxType;
  Map<String, List<Category>>? _cachedSubCategoriesByParent;
  int? _cachedPendingTxCount;
  List<String>? _cachedActiveActors;
  List<({Account account, int txCount})>? _cachedDeletedAccountsWithTxs;
  List<TransactionViewItem>? _cachedActiveViews;
  List<TransactionViewItem>? _cachedAllViews;
  Map<String, String?>? _cachedCategoryParents;
  static final Map<String, Map<String, Object?>> _decodedJsonCache = {};

  // —— Getters ——
  int get dataVersion => _dataVersion;
  int get workspaceSessionId => _workspaceSessionId;
  ValueNotifier<ThemeMode> get themeModeListenable => _themeModeNotifier;
  bool get initialized => _initialized;
  bool get busy => _busy;
  bool get isSyncingNow => _syncingNow;
  String? get statusMessage => _statusMessage;
  String get deviceId => _session.deviceId;
  AuthSession? get authSession => _session.auth;
  bool get isGuest => _session.auth == null;
  String get currentUserId => _session.auth?.userId ?? kGuestUserId;
  String get currentDisplayName => _session.auth?.displayName ?? '本地游客';
  bool get authRequired => syncEngine.isAuthRequiredFor(currentUserId);
  String get apiBaseUrl =>
      _apiBaseUrl ?? _session.apiBaseUrl ?? defaultPlatformApiBaseUrl();
  bool get privacyMasked => _session.privacyMasked;
  int? monthlyBudgetFor(String bookId, {String? yearMonth}) {
    if (yearMonth == null) return _session.monthlyBudgets[bookId];
    return _session.monthlyBudgets['$bookId:$yearMonth'] ??
        _session.monthlyBudgets[bookId];
  }

  static ThemeMode _parseThemeMode(String raw) {
    switch (raw) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  ThemeMode get themeMode => _parseThemeMode(_session.themeMode);

  List<BookEntry> get books => _books;
  String? get activeBookId => _activeBookId;
  BookEntry? get activeBookEntry {
    final id = _activeBookId;
    if (id == null) return null;
    for (final b in _books) {
      if (b.bookId == id) return b;
    }
    return null;
  }

  Book? get currentBook => _currentBook;
  SyncState? get currentSyncState => _currentSyncState;
  bool get isReadOnlyBook {
    final entry = activeBookEntry;
    if (entry != null && entry.readOnly) return true;
    final state = _currentSyncState;
    if (state == null) return false;
    return state.membershipStatus != MembershipStatus.active ||
        PauseReason.isTerminal(state.pauseReason);
  }

  bool get isOwner =>
      (_currentSyncState?.role ?? activeBookEntry?.role ?? BookRole.owner) ==
      BookRole.owner;

  List<RemoteMember> membersOf(String bookId) =>
      _membersByBook[bookId] ?? const [];

  List<Account> get accounts => _accounts;
  List<Account> get activeAccounts =>
      _cachedActiveAccounts ??= List<Account>.unmodifiable(
        _accounts.where((a) => !a.isDeleted),
      );
  Account? accountById(String? id) {
    if (id == null) return null;
    final map = _cachedAccountById ??= {for (final a in _accounts) a.id: a};
    return map[id];
  }

  Map<String, int> get accountBalances => _accountBalances;
  List<Category> get categories => _categories;
  List<Category> get activeCategories =>
      _cachedActiveCategories ??= List<Category>.unmodifiable(
        _categories.where((c) => !c.isDeleted),
      );
  Category? categoryById(String? id) {
    if (id == null) return null;
    final map = _cachedCategoryById ??= {for (final c in _categories) c.id: c};
    return map[id];
  }

  /// 按交易类型 O(1) 获取启用中的一级分类（保持 `sortOrder`）。
  List<Category> topCategoriesForTxType(int txType) {
    final map = _cachedTopCategoriesByTxType;
    if (map != null && map.containsKey(txType)) {
      return map[txType]!;
    }
    final bucket = _cachedTopCategoriesByTxType ??= {};
    final list = List<Category>.unmodifiable(
      activeCategories.where((c) => c.txType == txType && c.parentId == null),
    );
    bucket[txType] = list;
    return list;
  }

  /// O(1) 获取父分类下的全部活跃二级分类。
  List<Category> subCategoriesOf(String? parentId) {
    if (parentId == null) return const [];
    final map = _cachedSubCategoriesByParent ??= _buildSubCategoryIndex();
    return map[parentId] ?? const [];
  }

  Map<String, List<Category>> _buildSubCategoryIndex() {
    final temp = <String, List<Category>>{};
    for (final c in activeCategories) {
      final pid = c.parentId;
      if (pid != null) {
        temp.putIfAbsent(pid, () => []).add(c);
      }
    }
    return {
      for (final entry in temp.entries)
        entry.key: List<Category>.unmodifiable(entry.value),
    };
  }

  List<LedgerTransaction> get transactions => _transactions;
  List<LedgerTransaction> get activeTransactions =>
      _cachedActiveTransactions ??= List<LedgerTransaction>.unmodifiable(
        _transactions.where((t) => !t.isDeleted),
      );

  int get pendingTransactionCount {
    final cached = _cachedPendingTxCount;
    if (cached != null) return cached;
    var count = 0;
    for (final tx in _transactions) {
      if (tx.syncStatus == SyncStatus.pending) count++;
    }
    return _cachedPendingTxCount = count;
  }

  List<String> get activeActors {
    final cached = _cachedActiveActors;
    if (cached != null) return cached;
    final fallback = currentDisplayName;
    final set = <String>{
      for (final tx in activeTransactions) tx.createdByName ?? fallback,
    };
    final list = set.toList()..sort();
    return _cachedActiveActors = List<String>.unmodifiable(list);
  }

  List<SyncConflict> get openConflicts => _openConflicts;
  List<SyncConflict> get historyConflicts => _historyConflicts;
  List<LedgerTransaction> get rejectedTransactions => _rejectedTransactions;
  List<Account> get rejectedAccounts => _rejectedAccounts;
  List<Category> get rejectedCategories => _rejectedCategories;
  int get totalRejectedCount =>
      _rejectedTransactions.length +
      _rejectedAccounts.length +
      _rejectedCategories.length;

  int? get backoffRemainingSeconds => _backoffRemainingSeconds;
  List<RemoteSnapshot> get snapshots => _snapshots;
  PreviewSnapshotData? get previewData => _previewData;
  bool get isPreviewing =>
      _previewData != null ||
      _currentSyncState?.pauseReason == PauseReason.restorePreview;
  CorruptRescueNotice? get corruptRescueNotice => _corruptRescueNotice;
  SyncRoundResult? get lastSyncResult => _lastSyncResult;
  SyncRoundResult? get lastSyncResultForActiveBook {
    final result = _lastSyncResult;
    if (result == null || result.bookId != _activeBookId) return null;
    return result;
  }
  EpochChange? get lastEpochChange => _lastEpochChange;

  PendingRestoreIntent? pendingRestoreFor(String bookId) =>
      _session.pendingRestores[bookId];
  TransferRequestInfo? pendingTransferFor(String bookId) =>
      _session.pendingTransfers[bookId];

  LedgerDao? get activeLedgerDao =>
      _activeDb == null ? null : LedgerDao(_activeDb!, clock: _clock);
  SyncDao? get activeSyncDao =>
      _activeDb == null ? null : SyncDao(_activeDb!, clock: _clock);

  // ------------------------------------------------------------------
  // 启动与生命周期
  // ------------------------------------------------------------------

  Future<void> initialize({bool autoSync = true}) async {
    _session = await tokenStore.snapshot();
    _themeModeNotifier.value = _parseThemeMode(_session.themeMode);
    syncEngine.setActiveUser(isGuest ? null : currentUserId);
    await _loadUserWorkspace(autoSelectFirst: true);
    if (!isGuest && autoSync) {
      syncEngine.start();
      unawaited(refreshRemoteBooksAndSync());
    }
    _initialized = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _backoffTimer?.cancel();
    _themeModeNotifier.dispose();
    syncEngine.stop();
    super.dispose();
  }

  /// Releases only reconstructible indices; never notifies, touches a database,
  /// changes selection, or interrupts edits/sync on an app switch.
  void trimTransientCaches() {
    _invalidateDataCaches();
    _decodedJsonCache.clear();
  }

  void _invalidateDataCaches() {
    _cachedNetAssets = null;
    _cachedActiveAccounts = null;
    _cachedActiveCategories = null;
    _cachedActiveTransactions = null;
    _cachedAccountById = null;
    _cachedCategoryById = null;
    _cachedViewById = null;
    _cachedViewsByMonth = null;
    _cachedTopCategoriesByTxType = null;
    _cachedSubCategoriesByParent = null;
    _cachedPendingTxCount = null;
    _cachedActiveActors = null;
    _cachedDeletedAccountsWithTxs = null;
    _cachedActiveViews = null;
    _cachedAllViews = null;
    _cachedCategoryParents = null;
  }

  @override
  void notifyListeners() {
    _dataVersion++;
    _invalidateDataCaches();
    if (!_disposed) {
      super.notifyListeners();
    }
  }

  /// UI 偏好或状态提示更新：保留数据聚合缓存，不触发重算，仅通知订阅组件重绘。
  void _notifyUiPreferenceChanged() {
    if (!_disposed) {
      super.notifyListeners();
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    _session = _session.copyWith(themeMode: value);
    _themeModeNotifier.value = mode;
    await tokenStore.updateSnapshot(_session);
    _notifyUiPreferenceChanged();
  }

  Future<void> togglePrivacyMasked() async {
    _session = _session.copyWith(privacyMasked: !_session.privacyMasked);
    await tokenStore.updateSnapshot(_session);
    _notifyUiPreferenceChanged();
  }

  Future<void> setMonthlyBudget(
    String bookId,
    int? minorUnits, {
    String? yearMonth,
  }) async {
    final next = Map<String, int>.from(_session.monthlyBudgets);
    final key = yearMonth == null ? bookId : '$bookId:$yearMonth';
    if (minorUnits == null || minorUnits <= 0) {
      next.remove(key);
    } else {
      next[key] = minorUnits;
    }
    _session = _session.copyWith(monthlyBudgets: next);
    await tokenStore.updateSnapshot(_session);
    _notifyUiPreferenceChanged();
  }

  Future<void> setApiBaseUrl(String nextUrl) async {
    final normalized = nextUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (normalized.isEmpty) return;
    _apiBaseUrl = normalized;
    _onApiBaseUrlChanged?.call(normalized);
    _session = _session.copyWith(apiBaseUrl: normalized);
    await tokenStore.updateSnapshot(_session);
    _notifyUiPreferenceChanged();
  }

  Future<bool> testServerConnection([String? candidateUrl]) async {
    final base = (candidateUrl ?? apiBaseUrl).trim().replaceAll(
      RegExp(r'/+$'),
      '',
    );
    if (base.isEmpty) return false;
    final probe = Dio(
      BaseOptions(
        baseUrl: base,
        connectTimeout: const Duration(seconds: 3),
        receiveTimeout: const Duration(seconds: 3),
      ),
    );
    try {
      final resp = await probe.get<dynamic>('/actuator/health');
      final code = resp.statusCode ?? 0;
      return code >= 200 && code < 300;
    } on Object {
      return false;
    } finally {
      probe.close();
    }
  }

  Future<void> onAppForeground() async {
    if (isGuest) return;
    final results = await syncEngine.onForeground(currentUserId);
    if (results.isNotEmpty) {
      _lastSyncResult = results.last;
    }
    await reloadActiveBook();
  }

  Future<void> onNetworkRecovered() async {
    if (isGuest) return;
    await syncEngine.onNetworkRecovered(currentUserId);
    await reloadActiveBook();
  }

  void dismissStatusMessage() {
    _statusMessage = null;
    _notifyUiPreferenceChanged();
  }

  void dismissCorruptRescueNotice() {
    _corruptRescueNotice = null;
    _notifyUiPreferenceChanged();
  }

  // ------------------------------------------------------------------
  // 认证与游客认领
  // ------------------------------------------------------------------

  Future<List<BookEntry>> listGuestBooks() async {
    final guestReg = await dbManager.openRegistry(kGuestUserId);
    return (guestReg.select(guestReg.bookRegistry)
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .get();
  }

  Future<void> registerAccount({
    required String username,
    required String password,
    required String displayName,
    bool claimGuestBooks = true,
  }) async {
    await _runBusy(() async {
      final session = await authBookApi.register(
        username: username,
        password: password,
        displayName: displayName,
      );
      await _finishAuthentication(session, claimGuestBooks: claimGuestBooks);
    });
  }

  Future<void> loginAccount({
    required String username,
    required String password,
    bool claimGuestBooks = true,
  }) async {
    await _runBusy(() async {
      final session = await authBookApi.login(
        username: username,
        password: password,
      );
      await _finishAuthentication(session, claimGuestBooks: claimGuestBooks);
    });
  }

  /// F27：更新个人资料（昵称 / 头像）。成功后刷新本地会话缓存并持久化，
  /// 失败抛 [SyncApiException] 由调用方做人性化提示。
  Future<RemoteProfile> updateProfile({
    String? displayName,
    String? avatarKey,
  }) async {
    final api = authBookApi;
    if (api is! ProfileUpdateApi) {
      throw const SyncApiException(
        code: SyncErrorCode.unavailable,
        message: '当前版本暂不支持修改个人资料',
      );
    }
    // 当前语言版本不做交叉类型提升，守卫后显式转换。
    final profile = await (api as ProfileUpdateApi).updateProfile(
      displayName: displayName,
      avatarKey: avatarKey,
    );
    final auth = _session.auth;
    if (auth != null) {
      _session = _session.copyWith(
        auth: AuthSession(
          userId: profile.userId.isEmpty ? auth.userId : profile.userId,
          username: profile.username.isEmpty
              ? auth.username
              : profile.username,
          displayName: profile.displayName.isEmpty
              ? auth.displayName
              : profile.displayName,
          accessToken: auth.accessToken,
          refreshToken: auth.refreshToken,
        ),
      );
      await tokenStore.updateSnapshot(_session);
    }
    _notifyUiPreferenceChanged();
    return profile;
  }

  Future<void> _finishAuthentication(
    AuthSession session, {
    required bool claimGuestBooks,
  }) async {
    final previousGuestBooks = claimGuestBooks
        ? await listGuestBooks()
        : const <BookEntry>[];

    _workspaceSessionId++;
    _session = _session.copyWith(auth: session, clearActiveBookId: true);
    await tokenStore.updateSnapshot(_session);
    syncEngine.setActiveUser(session.userId);
    await syncEngine.clearAuthRequired(userId: session.userId);

    if (previousGuestBooks.isNotEmpty) {
      await _claimGuestBooksInto(session.userId, previousGuestBooks);
    }

    await _loadUserWorkspace(autoSelectFirst: true);
    await refreshRemoteBooksAndSync();
    syncEngine.start();
  }

  Future<void> _claimGuestBooksInto(
    String userId,
    List<BookEntry> guestBooks,
  ) async {
    await dbManager.closeAllForUser(kGuestUserId);
    final userReg = await dbManager.openRegistry(userId);
    final guestReg = await dbManager.openRegistry(kGuestUserId);

    for (final entry in guestBooks) {
      final srcFile = await _bookFileProvider(kGuestUserId, entry.bookId);
      final dstFile = await _bookFileProvider(userId, entry.bookId);
      if (await srcFile.exists()) {
        if (!await dstFile.parent.exists()) {
          await dstFile.parent.create(recursive: true);
        }
        await srcFile.copy(dstFile.path);
        final dstDb = await dbManager.openBook(
          userId,
          entry.bookId,
          readOnly: false,
        );
        await dstDb.customUpdate(
          'UPDATE sync_states SET user_id = ? WHERE book_id = ?',
          variables: [Variable.withString(userId), Variable.withString(entry.bookId)],
          updates: {dstDb.syncStates},
        );
        await dbManager.closeBook(userId, entry.bookId);
      }
      await userReg
          .into(userReg.bookRegistry)
          .insertOnConflictUpdate(
            BookRegistryCompanion.insert(
              bookId: entry.bookId,
              fileName: bookFileName(userId, entry.bookId),
              displayName: entry.displayName,
              currency: Value(entry.currency),
              role: BookRole.owner,
              membershipStatus: MembershipStatus.active,
              readOnly: const Value(false),
              memberCount: const Value(1),
              membershipUpdatedAtMs: _clock(),
              isDefault: Value(entry.isDefault),
              sortOrder: Value(entry.sortOrder),
            ),
          );
    }

    await guestReg.delete(guestReg.bookRegistry).go();
    await dbManager.closeAllForUser(kGuestUserId);
    if (guestBooks.isNotEmpty) {
      _session = _session.copyWith(activeBookId: guestBooks.first.bookId);
      await tokenStore.updateSnapshot(_session);
    }
  }

  Future<void> logout() async {
    await _runBusy(() async {
      _workspaceSessionId++;
      final refresh = _session.auth?.refreshToken;
      try {
        await authBookApi.logout(refresh);
      } on Object {
        // 本地登出必须能完成，不因离线卡住。
      }
      syncEngine.stop();
      syncEngine.setActiveUser(null);
      if (!isGuest) {
        await dbManager.closeAllForUser(currentUserId);
      }
      _activeDb = null;
      _activeBookId = null;
      _previewData = null;
      _lastSyncResult = null;
      _membersByBook.clear();
      _session = _session.copyWith(clearAuth: true, clearActiveBookId: true);
      await tokenStore.updateSnapshot(_session);
      await _loadUserWorkspace(autoSelectFirst: true);
    });
  }

  // ------------------------------------------------------------------
  // 账本目录、建账与切换
  // ------------------------------------------------------------------

  Future<void> _loadUserWorkspace({required bool autoSelectFirst}) async {
    _workspaceSessionId++;
    _registry = await dbManager.openRegistry(currentUserId);
    await _reloadBooksList();

    final preferred = _session.activeBookId;
    if (preferred != null && _books.any((b) => b.bookId == preferred)) {
      await _openBook(preferred);
      return;
    }

    if (autoSelectFirst && _books.isNotEmpty) {
      final defaultBook = _books.firstWhere(
        (b) => b.isDefault,
        orElse: () => _books.first,
      );
      await _openBook(defaultBook.bookId);
      return;
    }

    _activeBookId = null;
    _activeDb = null;
    _clearActiveBookState();
  }

  Future<void> _reloadBooksList() async {
    final reg = _registry;
    if (reg == null) {
      _books = const [];
      return;
    }
    _books = await (reg.select(reg.bookRegistry)
          ..orderBy([
            (t) => OrderingTerm.desc(t.isDefault),
            (t) => OrderingTerm.asc(t.sortOrder),
            (t) => OrderingTerm.asc(t.displayName),
          ]))
        .get();
  }

  Future<void> refreshLocalBooks() async {
    await _reloadBooksList();
    if (!_disposed) notifyListeners();
  }

  Future<void> refreshRemoteBooksAndSync() async {
    if (isGuest) return;
    try {
      final remoteBooks = await syncApi.listBooks();
      for (final b in remoteBooks) {
        _membersByBook[b.bookId] = b.members;
      }
      final reg = _registry ?? await dbManager.openRegistry(currentUserId);
      _registry = reg;
      final catalog = SyncCatalogStore(reg, clock: _clock);
      await catalog.refresh(currentUserId, remoteBooks);
      await _reloadBooksList();

      // 对于云端有、本地还没有文件的共享账本，初始化 Joined 状态并准备 Snapshot 拉取。
      for (final b in remoteBooks) {
        if (b.isReadOnly) continue;
        final file = await _bookFileProvider(currentUserId, b.bookId);
        if (!await file.exists()) {
          final db = await dbManager.openBook(
            currentUserId,
            b.bookId,
            readOnly: false,
          );
          final dao = SyncDao(db, clock: _clock);
          if (await dao.readState() == null) {
            await dao.initJoinedBookState(
              bookId: b.bookId,
              userId: currentUserId,
              deviceId: deviceId,
              role: b.role,
              epoch: b.epoch ?? 1,
            );
          }
          if (b.bookId != _activeBookId) {
            await dbManager.closeBook(currentUserId, b.bookId);
          }
        }
      }

      if (_activeBookId == null && _books.isNotEmpty) {
        await _openBook(_books.first.bookId);
      } else {
        await syncEngine.syncAll(currentUserId, trigger: SyncTrigger.manual);
        await reloadActiveBook();
      }
    } on SyncApiException catch (e) {
      if (e.code == SyncErrorCode.authRequired || e.isUnauthorized) {
        notifyListeners();
      } else {
        _statusMessage = humanizeApiError(e.code, e.message);
      }
    } on Object {
      // 离线时不阻塞本地浏览。
    }
    notifyListeners();
  }

  Future<void> switchBook(String bookId) async {
    await _runBusy(() async {
      await _openBook(bookId);
    });
  }

  Future<void> _openBook(String bookId) async {
    final previous = _activeBookId;
    if (previous != null && previous != bookId) {
      _dbProvider?.unpin(currentUserId, previous);
    }

    final entry = _books.cast<BookEntry?>().firstWhere(
      (b) => b?.bookId == bookId,
      orElse: () => null,
    );
    final readOnly = entry?.readOnly ?? false;
    final role = entry?.role ?? BookRole.owner;

    final result = await _safeOpener.openBookSafely(
      userId: currentUserId,
      bookId: bookId,
      readOnly: readOnly,
      deviceId: deviceId,
      role: role,
      epoch: 1,
      syncEngine: isGuest ? null : syncEngine,
      isGuest: isGuest,
    );

    _activeBookId = bookId;
    _activeDb = result.database;
    if (!readOnly) {
      _dbProvider?.pin(currentUserId, bookId);
    }
    if (result.rescueNotice != null) {
      _corruptRescueNotice = result.rescueNotice;
    }

    _session = _session.copyWith(activeBookId: bookId);
    await tokenStore.updateSnapshot(_session);
    await reloadActiveBook();
  }

  /// 创建账本：如果已登录先向服务端注册，再仅在建账设备跑一次 `bootstrapBook`。
  Future<String> createBook({
    required String name,
    String currency = 'CNY',
    String? defaultAccountName,
    int initialBalanceMinorUnits = 0,
    bool seedCategories = true,
    bool autoSync = true,
  }) async {
    late String bookId;
    await _runBusy(() async {
      bookId = newUuidV7();
      final now = _clock();
      var initialEpoch = 1;
      var registeredNow = false;

      if (!isGuest) {
        try {
          final regResult = await syncApi.registerBook(
            bookId: bookId,
            name: name.trim(),
            currency: currency,
            sortOrder: _books.length,
            createdAtMs: now,
            updatedAtMs: now,
          );
          initialEpoch = regResult.epoch;
          registeredNow = true;
        } on SyncApiException catch (e) {
          if (e.code == SyncErrorCode.quotaExceeded ||
              e.code == SyncErrorCode.bookIdTaken) {
            rethrow;
          }
          // 网络不可用时允许先在本地建账，等下次联网 SyncEngine._ensureRegistered 再注册。
        }
      }

      final db = await dbManager.openBook(currentUserId, bookId, readOnly: false);
      final ledgerDao = LedgerDao(db, clock: _clock);
      await ledgerDao.bootstrapBook(
        bookId: bookId,
        userId: currentUserId,
        deviceId: deviceId,
        name: name.trim(),
        currency: currency,
        sortOrder: _books.length,
        seedCategories: seedCategories ? kDefaultBookSeedCategories : const [],
      );
      if (registeredNow) {
        await SyncDao(db, clock: _clock).markRegistered(epoch: initialEpoch);
      }

      final accountLabel =
          (defaultAccountName == null || defaultAccountName.trim().isEmpty)
          ? '默认账户'
          : defaultAccountName.trim();
      await ledgerDao.createAccount(
        name: accountLabel,
        accountType: 'DEBIT',
        currency: currency,
        initialBalance: initialBalanceMinorUnits,
      );

      final reg = _registry ?? await dbManager.openRegistry(currentUserId);
      _registry = reg;
      await reg
          .into(reg.bookRegistry)
          .insertOnConflictUpdate(
            BookRegistryCompanion.insert(
              bookId: bookId,
              fileName: bookFileName(currentUserId, bookId),
              displayName: name.trim(),
              currency: Value(currency),
              role: BookRole.owner,
              membershipStatus: MembershipStatus.active,
              readOnly: const Value(false),
              memberCount: const Value(1),
              membershipUpdatedAtMs: now,
              isDefault: Value(_books.isEmpty),
              sortOrder: Value(_books.length),
            ),
          );

      await _reloadBooksList();
      await _openBook(bookId);

      if (!isGuest && autoSync) {
        unawaited(syncNow());
      }
    });
    return bookId;
  }

  /// 输入 8 位邀请码加入共享账本（不生成种子，直接拉全量快照）。
  Future<AcceptInviteResult> joinBookByCode(String code) async {
    late AcceptInviteResult result;
    await _runBusy(() async {
      result = await authBookApi.acceptInvite(code);
      final db = await dbManager.openBook(
        currentUserId,
        result.bookId,
        readOnly: false,
      );
      final syncDao = SyncDao(db, clock: _clock);
      if (await syncDao.readState() == null) {
        await syncDao.initJoinedBookState(
          bookId: result.bookId,
          userId: currentUserId,
          deviceId: deviceId,
          role: result.role,
          epoch: result.epoch,
        );
      }
      await refreshRemoteBooksAndSync();
      await _openBook(result.bookId);
      await syncNow();
    });
    return result;
  }

  // ------------------------------------------------------------------
  // 刷新当前账本数据
  // ------------------------------------------------------------------

  Future<void> reloadActiveBook() async {
    if (_disposed) return;
    final db = _activeDb;
    if (db == null) {
      _clearActiveBookState();
      notifyListeners();
      return;
    }

    final results = await Future.wait<Object?>([
      (db.select(db.books)..limit(1)).getSingleOrNull(),
      (db.select(db.syncStates)..limit(1)).getSingleOrNull(),
      (db.select(db.accounts)..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
          .get(),
      db.select(db.localAccountBalances).get(),
      (db.select(
        db.categories,
      )..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
          .get(),
      (db.select(
        db.transactions,
      )..orderBy([(t) => OrderingTerm.desc(t.occurredAtMs)]))
          .get(),
      (db.select(
        db.syncConflicts,
      )..orderBy([(t) => OrderingTerm.desc(t.openedAtMs)]))
          .get(),
      (db.select(db.syncOutbox)..limit(1)).getSingleOrNull(),
    ]);

    if (_disposed) return;

    _currentBook = results[0] as Book?;
    _currentSyncState = results[1] as SyncState?;
    _accounts = results[2] as List<Account>;
    final balRows = results[3] as List<LocalAccountBalance>;
    _accountBalances = {for (final b in balRows) b.accountId: b.computedBalance};
    _categories = results[4] as List<Category>;
    _transactions = results[5] as List<LedgerTransaction>;
    final allConflicts = results[6] as List<SyncConflict>;
    _pendingOutboxBatch = results[7] as SyncOutboxBatch?;

    final openConflicts = <SyncConflict>[];
    final historyConflicts = <SyncConflict>[];
    for (final c in allConflicts) {
      if (c.state == ConflictState.open) {
        openConflicts.add(c);
      } else {
        historyConflicts.add(c);
      }
    }
    _openConflicts = List<SyncConflict>.unmodifiable(openConflicts);
    _historyConflicts = List<SyncConflict>.unmodifiable(historyConflicts);

    _rejectedTransactions = List<LedgerTransaction>.unmodifiable(
      _transactions.where((t) => t.syncStatus == SyncStatus.rejected),
    );
    _rejectedAccounts = List<Account>.unmodifiable(
      _accounts.where((a) => a.syncStatus == SyncStatus.rejected),
    );
    _rejectedCategories = List<Category>.unmodifiable(
      _categories.where((c) => c.syncStatus == SyncStatus.rejected),
    );

    _updateBackoffTimer(notify: false);

    if (_activeBookId != null && _registry != null) {
      final storedCount = activeBookEntry?.openConflictCount;
      if (storedCount != _openConflicts.length) {
        await SyncCatalogStore(
          _registry!,
          clock: _clock,
        ).updateOpenConflictCount(_activeBookId!, _openConflicts.length);
        await _reloadBooksList();
      }
    }

    if (_currentSyncState?.pauseReason == PauseReason.epochMismatch &&
        !isGuest &&
        _activeBookId != null) {
      unawaited(_refreshEpochChangeInfo(_activeBookId!));
    }

    if (_currentSyncState?.pauseReason == PauseReason.restorePreview &&
        _previewData == null &&
        _activeBookId != null) {
      await _tryRestorePreviewView(_activeBookId!);
    }

    notifyListeners();
  }

  void _clearActiveBookState() {
    _dataVersion++;
    _invalidateDataCaches();
    _currentBook = null;
    _currentSyncState = null;
    _accounts = const [];
    _accountBalances = const {};
    _categories = const [];
    _transactions = const [];
    _openConflicts = const [];
    _historyConflicts = const [];
    _rejectedTransactions = const [];
    _rejectedAccounts = const [];
    _rejectedCategories = const [];
    _pendingOutboxBatch = null;
    _snapshots = const [];
    _previewData = null;
    _lastEpochChange = null;
  }

  void _updateBackoffTimer({bool notify = true}) {
    _backoffTimer?.cancel();
    final nextMs = _pendingOutboxBatch?.nextAttemptAtMs;
    if (nextMs == null) {
      _backoffRemainingSeconds = null;
      return;
    }
    void computeDelta() {
      final deltaMs = nextMs - _clock();
      if (deltaMs <= 0) {
        _backoffRemainingSeconds = null;
        _backoffTimer?.cancel();
      } else {
        _backoffRemainingSeconds = (deltaMs + 999) ~/ 1000;
      }
    }

    computeDelta();
    if (notify) {
      _notifyUiPreferenceChanged();
    }
    if (_backoffRemainingSeconds != null) {
      _backoffTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        computeDelta();
        _notifyUiPreferenceChanged();
      });
    }
  }

  Future<void> _refreshEpochChangeInfo(String bookId) async {
    try {
      final state = await syncApi.fetchState(bookId);
      _lastEpochChange = state.lastEpochChange;
      notifyListeners();
    } on Object {
      // 无网络时使用本地默认文案。
    }
  }

  // ------------------------------------------------------------------
  // 业务记账与骨架管理（全部走 LedgerDao）
  // ------------------------------------------------------------------

  Future<String> createTransaction({
    String? id,
    required String accountId,
    required int txType,
    required int amount,
    required int occurredAtMs,
    String? toAccountId,
    String? categoryId,
    int? toAmount,
    int? tzOffsetMin,
    String? note,
    Map<String, Object?>? metadataPatch,
  }) async {
    final dao = activeLedgerDao;
    if (dao == null) throw StateError('未打开账本');
    final metadataJson = _mergeMetadataJson('{}', metadataPatch);
    final rowId = await dao.createTransaction(
      id: id,
      accountId: accountId,
      txType: txType,
      amount: amount,
      occurredAtMs: occurredAtMs,
      toAccountId: toAccountId,
      categoryId: categoryId,
      toAmount: toAmount,
      tzOffsetMin: tzOffsetMin ?? DateTime.now().timeZoneOffset.inMinutes,
      note: note,
      metadataJson: metadataJson,
    );
    await reloadActiveBook();
    _scheduleLocalWriteSync();
    return rowId;
  }

  /// 为指定支出账单创建一笔独立退款流水（按到账时间参与倒序，不计入收入，回退账户余额）。
  Future<String> createRefundTransaction({
    required String originalTxId,
    required int amount,
    required int occurredAtMs,
    String? accountId,
    int? tzOffsetMin,
    String? note,
  }) async {
    final dao = activeLedgerDao;
    if (dao == null) throw StateError('未打开账本');
    if (isReadOnlyBook) throw StateError('当前账本为只读副本，无法记退款');

    final original = transactionViewById(originalTxId);
    if (original == null ||
        original.row.isDeleted ||
        original.row.bookId != _activeBookId) {
      throw StateError('原支出账单不存在或不在当前账本');
    }
    if (original.row.txType != TxType.expense || original.isRefund) {
      throw ArgumentError('仅支出账单支持记退款');
    }
    if (original.row.syncStatus == SyncStatus.conflict) {
      throw StateError('该账单存在未合并冲突，请先处理冲突后再记退款');
    }
    if (amount <= 0 || amount > original.refundableRemaining) {
      throw ArgumentError('退款金额必须大于 0 且不能超过剩余可退金额');
    }

    final targetAccountId = accountId ?? original.row.accountId;
    final targetAccount = accountById(targetAccountId);
    if (targetAccount == null || targetAccount.isDeleted) {
      throw StateError('退回账户不可用');
    }
    if (targetAccount.currency != original.accountCurrency) {
      throw ArgumentError('退款账户币种需与原支出币种一致（${original.accountCurrency}）');
    }

    final trimmedNote = note?.trim() ?? '';
    final resolvedNote = trimmedNote.isEmpty ? null : trimmedNote;

    final id = await dao.createTransaction(
      accountId: targetAccountId,
      txType: TxType.income,
      amount: amount,
      occurredAtMs: occurredAtMs,
      categoryId: original.row.categoryId,
      tzOffsetMin: tzOffsetMin ?? DateTime.now().timeZoneOffset.inMinutes,
      note: resolvedNote,
      metadataJson: jsonEncode({
        kTxMetadataRecordKind: TxRecordKind.refund,
        kTxMetadataRefundOf: originalTxId,
      }),
    );
    await reloadActiveBook();
    _scheduleLocalWriteSync();
    return id;
  }

  /// 计算编辑某笔已有退款时允许的最高金额（整数最小货币单位）：
  /// 上限 = 原支出金额 - 同一原支出下其他未删除退款之和（下限为 0）。
  int maxEditableRefundAmount(TransactionViewItem refundItem) {
    if (!refundItem.isRefund || refundItem.refundOfTxId == null) return 0;
    final original = originalTransactionForRefund(refundItem);
    if (original == null ||
        original.row.isDeleted ||
        original.row.bookId != _activeBookId ||
        original.row.txType != TxType.expense ||
        original.isRefund) {
      return 0;
    }
    final otherRefunded = original.refundedAmount - refundItem.row.amount;
    return computeNetExpenseAmount(
      originalAmount: original.row.amount,
      refundedAmount: otherRefunded,
    );
  }

  /// 更新单笔退款记录：锁定原支出关联与退款类型，仅更新本退款的金额、到账时间、退回账户与备注，
  /// 并重新校验上限（原金额减其他已退款）、整数规则、同币种、只读与冲突冻结边界。
  Future<void> updateRefundTransaction({
    required String refundTxId,
    required int amount,
    required int occurredAtMs,
    required String accountId,
    int? tzOffsetMin,
    String? note,
  }) async {
    final dao = activeLedgerDao;
    if (dao == null) throw StateError('未打开账本');
    if (isReadOnlyBook) throw StateError('当前账本为只读副本，无法编辑退款');

    final existing = transactionViewById(refundTxId);
    if (existing == null ||
        existing.row.isDeleted ||
        existing.row.bookId != _activeBookId) {
      throw StateError('退款记录不存在或不在当前账本');
    }
    if (!existing.isRefund || existing.refundOfTxId == null) {
      throw ArgumentError('目标记录不是退款流水');
    }
    if (existing.row.syncStatus == SyncStatus.conflict) {
      throw StateError('该退款记录存在未合并冲突，请先处理冲突后再编辑');
    }

    final original = originalTransactionForRefund(existing);
    if (original == null ||
        original.row.isDeleted ||
        original.row.bookId != _activeBookId ||
        original.row.txType != TxType.expense ||
        original.isRefund) {
      throw StateError('关联原支出账单已删除或不可用，无法编辑退款');
    }
    if (original.row.syncStatus == SyncStatus.conflict) {
      throw StateError('关联原支出账单存在未合并冲突，请先处理冲突后再编辑退款');
    }

    final maxAllowed = maxEditableRefundAmount(existing);
    if (amount <= 0 || amount > kMaxAmount || amount > maxAllowed) {
      throw ArgumentError('退款金额必须大于 0 且不能超过可退上限');
    }

    final targetAccount = accountById(accountId);
    if (targetAccount == null || targetAccount.isDeleted) {
      throw StateError('退回账户不可用');
    }
    if (targetAccount.currency != original.accountCurrency) {
      throw ArgumentError('退款账户币种需与原支出币种一致（${original.accountCurrency}）');
    }

    final trimmedNote = note?.trim() ?? '';
    // A programmatic edit that does not touch the note preserves it. An
    // explicitly blank editor clears it; never substitute the original's note.
    final resolvedNote = note == null
        ? existing.row.note
        : (trimmedNote.isEmpty ? null : trimmedNote);

    // 锁定退款类型与原账单关联元数据，避免误改为普通收入或改绑原账单
    final lockedMeta = Map<String, Object?>.from(existing.metadata)
      ..[kTxMetadataRecordKind] = TxRecordKind.refund
      ..[kTxMetadataRefundOf] = original.row.id;

    await dao.updateTransaction(
      refundTxId,
      accountId: accountId,
      txType: TxType.income,
      amount: amount,
      occurredAtMs: occurredAtMs,
      clearToAccount: true,
      categoryId: original.row.categoryId,
      clearCategory: original.row.categoryId == null,
      clearToAmount: true,
      tzOffsetMin: tzOffsetMin ?? existing.row.tzOffsetMin,
      note: resolvedNote,
      clearNote: resolvedNote == null,
      metadataJson: jsonEncode(lockedMeta),
    );
    await reloadActiveBook();
    _scheduleLocalWriteSync();
  }

  Future<void> updateTransaction(
    String id, {
    String? accountId,
    int? txType,
    int? amount,
    int? occurredAtMs,
    String? toAccountId,
    bool clearToAccount = false,
    String? categoryId,
    bool clearCategory = false,
    int? toAmount,
    bool clearToAmount = false,
    int? tzOffsetMin,
    String? note,
    bool clearNote = false,
    Map<String, Object?>? metadataPatch,
  }) async {
    final dao = activeLedgerDao;
    if (dao == null) throw StateError('未打开账本');
    String? nextMetadataJson;
    if (metadataPatch != null) {
      final existing = _transactions.where((t) => t.id == id).firstOrNull;
      nextMetadataJson = _mergeMetadataJson(
        existing?.metadataJson ?? '{}',
        metadataPatch,
      );
    }
    await dao.updateTransaction(
      id,
      accountId: accountId,
      txType: txType,
      amount: amount,
      occurredAtMs: occurredAtMs,
      toAccountId: toAccountId,
      clearToAccount: clearToAccount,
      categoryId: categoryId,
      clearCategory: clearCategory,
      toAmount: toAmount,
      clearToAmount: clearToAmount,
      tzOffsetMin: tzOffsetMin,
      note: note,
      clearNote: clearNote,
      metadataJson: nextMetadataJson,
    );
    await reloadActiveBook();
    _scheduleLocalWriteSync();
  }

  static String _mergeMetadataJson(
    String existingRaw,
    Map<String, Object?>? patch,
  ) {
    final base = _decodeJsonMap(existingRaw);
    if (patch == null || patch.isEmpty) {
      return jsonEncode(base);
    }
    final merged = Map<String, Object?>.from(base);
    for (final entry in patch.entries) {
      if (entry.value == null) {
        merged.remove(entry.key);
      } else {
        merged[entry.key] = entry.value;
      }
    }
    return jsonEncode(merged);
  }

  Future<void> softDeleteTransaction(String id) async {
    final dao = activeLedgerDao;
    if (dao == null) throw StateError('未打开账本');
    await dao.softDeleteTransaction(id);
    await reloadActiveBook();
    _scheduleLocalWriteSync();
  }

  Future<void> restoreTransaction(String id) async {
    final dao = activeLedgerDao;
    if (dao == null) throw StateError('未打开账本');
    await dao.restoreTransaction(id);
    await reloadActiveBook();
    _scheduleLocalWriteSync();
  }

  Future<String> createAccount({
    required String name,
    required String accountType,
    required String currency,
    int initialBalance = 0,
    bool includeInNet = true,
    int? creditLimit,
    int? repaymentDay,
  }) async {
    final dao = activeLedgerDao;
    if (dao == null) throw StateError('未打开账本');
    final id = await dao.createAccount(
      name: name,
      accountType: accountType,
      currency: currency,
      initialBalance: initialBalance,
      includeInNet: includeInNet,
      sortOrder: _accounts.length,
      creditLimit: creditLimit,
      repaymentDay: repaymentDay,
    );
    await reloadActiveBook();
    _scheduleLocalWriteSync();
    return id;
  }

  Future<void> updateAccount(
    String id, {
    String? name,
    String? accountType,
    String? currency,
    int? initialBalance,
    bool? includeInNet,
    int? creditLimit,
    int? repaymentDay,
    bool clearCreditLimit = false,
    bool clearRepaymentDay = false,
  }) async {
    final dao = activeLedgerDao;
    if (dao == null) throw StateError('未打开账本');
    await dao.updateAccount(
      id,
      name: name,
      accountType: accountType,
      currency: currency,
      initialBalance: initialBalance,
      includeInNet: includeInNet,
      creditLimit: creditLimit,
      repaymentDay: repaymentDay,
      clearCreditLimit: clearCreditLimit,
      clearRepaymentDay: clearRepaymentDay,
    );
    await reloadActiveBook();
    _scheduleLocalWriteSync();
  }

  Future<void> softDeleteAccount(String id) async {
    final dao = activeLedgerDao;
    if (dao == null) throw StateError('未打开账本');
    await dao.softDeleteAccount(id);
    await reloadActiveBook();
    _scheduleLocalWriteSync();
  }

  Future<String> createCategory({
    required String name,
    required int txType,
    required String icon,
    String? colorHex,
    String? parentId,
  }) async {
    final dao = activeLedgerDao;
    if (dao == null) throw StateError('未打开账本');
    final id = await dao.createCategory(
      name: name,
      txType: txType,
      icon: icon,
      colorHex: colorHex,
      parentId: parentId,
      sortOrder: _categories.length,
    );
    await reloadActiveBook();
    _scheduleLocalWriteSync();
    return id;
  }

  Future<void> updateCategory(
    String id, {
    String? name,
    String? icon,
    String? colorHex,
    String? parentId,
    bool clearParent = false,
  }) async {
    final dao = activeLedgerDao;
    if (dao == null) throw StateError('未打开账本');
    await dao.updateCategory(
      id,
      name: name,
      icon: icon,
      colorHex: colorHex,
      parentId: parentId,
      clearParent: clearParent,
    );
    await reloadActiveBook();
    _scheduleLocalWriteSync();
  }

  Future<void> softDeleteCategory(String id) async {
    final dao = activeLedgerDao;
    if (dao == null) throw StateError('未打开账本');
    await dao.softDeleteCategory(id);
    await reloadActiveBook();
    _scheduleLocalWriteSync();
  }

  Future<void> reorderCategories(List<String> orderedIds) async {
    final dao = activeLedgerDao;
    if (dao == null || !isOwner || isReadOnlyBook) return;
    await dao.reorderCategories(orderedIds);
    await reloadActiveBook();
    _scheduleLocalWriteSync();
  }

  Future<void> reorderBooks(List<String> orderedBookIds) async {
    final reg = _registry;
    if (reg == null) return;
    await reg.transaction(() async {
      for (var i = 0; i < orderedBookIds.length; i++) {
        await (reg.update(reg.bookRegistry)
              ..where((t) => t.bookId.equals(orderedBookIds[i])))
            .write(BookRegistryCompanion(sortOrder: Value(i)));
      }
    });
    if (_activeBookId != null && isOwner && !isReadOnlyBook) {
      final idx = orderedBookIds.indexOf(_activeBookId!);
      if (idx >= 0) {
        await activeLedgerDao?.updateBook(sortOrder: idx);
      }
    }
    await _reloadBooksList();
    notifyListeners();
  }

  /// 查询存在历史交易的已删除账户，供「编辑账户与余额校准」迁移提示卡片使用。
  List<({Account account, int txCount})> deletedAccountsWithTransactions() {
    final existing = _cachedDeletedAccountsWithTxs;
    if (existing != null) return existing;
    final deleted = _accounts.where((a) => a.isDeleted).toList(growable: false);
    if (deleted.isEmpty) {
      return _cachedDeletedAccountsWithTxs = const [];
    }
    final counts = <String, int>{};
    for (final tx in activeTransactions) {
      counts[tx.accountId] = (counts[tx.accountId] ?? 0) + 1;
      if (tx.toAccountId != null) {
        counts[tx.toAccountId!] = (counts[tx.toAccountId!] ?? 0) + 1;
      }
    }
    return _cachedDeletedAccountsWithTxs = List.unmodifiable([
      for (final a in deleted)
        if ((counts[a.id] ?? 0) > 0) (account: a, txCount: counts[a.id]!),
    ]);
  }

  Future<int> migrateDeletedAccountTransactions({
    required String fromAccountId,
    required String toAccountId,
  }) async {
    if (fromAccountId == toAccountId ||
        !_accounts.any(
          (account) => account.id == toAccountId && !account.isDeleted,
        )) {
      throw const LedgerValidationException('请选择一个未删除的目标账户');
    }
    final dao = activeLedgerDao;
    if (dao == null) return 0;
    final migrated = await dao.migrateAccountTransactions(
      fromAccountId: fromAccountId,
      toAccountId: toAccountId,
    );
    if (migrated > 0) {
      await reloadActiveBook();
      _scheduleLocalWriteSync();
    }
    return migrated;
  }

  void _scheduleLocalWriteSync() {
    if (isGuest || isReadOnlyBook || _activeBookId == null) return;
    syncEngine.onLocalWrite(currentUserId, _activeBookId!);
  }

  // ------------------------------------------------------------------
  // 净资产与视图聚合（按币种分组，禁止跨币种相加）
  // ------------------------------------------------------------------

  /// 返回按币种分组的净资产（仅统计 `includeInNet == true && !isDeleted` 账户）。
  Map<String, int> netAssetsByCurrency() {
    final existing = _cachedNetAssets;
    if (existing != null) return existing;
    final totals = <String, int>{};
    for (final a in _accounts) {
      if (a.isDeleted || !a.includeInNet) continue;
      final balance = _accountBalances[a.id] ?? a.initialBalance;
      totals[a.currency] = (totals[a.currency] ?? 0) + balance;
    }
    return _cachedNetAssets = Map.unmodifiable(totals);
  }

  /// 设备本地月键（与视图 localYear/localMonth 同源），用于判定退款是否跨月。
  static int _deviceMonthKey(int occurredAtMs) {
    final d = DateTime.fromMillisecondsSinceEpoch(occurredAtMs);
    return d.year * 12 + d.month;
  }

  /// 退款聚合（SHARE-30 M6 现金口径）：
  /// - refundedSum / refundCount：原支出行已收退款总额与笔数（徽标、可退余额）；
  /// - sameMonthRefundSum：与原支出同月的退款（支出行净额化与净支出扣减）；
  /// - crossMonthByRefundId：按退款行标记跨月退款（现金流入记入退款所属月）。
  ({
    Map<String, int> refundedSum,
    Map<String, int> refundCount,
    Map<String, int> sameMonthRefundSum,
    Map<String, bool> crossMonthByRefundId,
  }) _refundAggregates(List<LedgerTransaction> rows) {
    final rowById = <String, LedgerTransaction>{};
    for (final r in rows) {
      if (!r.isDeleted) rowById[r.id] = r;
    }
    final refundedSum = <String, int>{};
    final refundCount = <String, int>{};
    final sameMonthRefundSum = <String, int>{};
    final crossMonthByRefundId = <String, bool>{};
    for (final row in rows) {
      if (row.isDeleted) continue;
      final meta = _decodeJsonMap(row.metadataJson);
      if (meta[kTxMetadataRecordKind] != TxRecordKind.refund) continue;
      final originId = meta[kTxMetadataRefundOf];
      if (originId is! String || originId.isEmpty) continue;
      refundedSum[originId] = (refundedSum[originId] ?? 0) + row.amount;
      refundCount[originId] = (refundCount[originId] ?? 0) + 1;
      final origin = rowById[originId];
      final sameMonth =
          origin != null &&
          _deviceMonthKey(origin.occurredAtMs) ==
              _deviceMonthKey(row.occurredAtMs);
      if (sameMonth) {
        sameMonthRefundSum[originId] =
            (sameMonthRefundSum[originId] ?? 0) + row.amount;
      }
      crossMonthByRefundId[row.id] = origin == null || !sameMonth;
    }
    return (
      refundedSum: refundedSum,
      refundCount: refundCount,
      sameMonthRefundSum: sameMonthRefundSum,
      crossMonthByRefundId: crossMonthByRefundId,
    );
  }

  List<TransactionViewItem> _baseTransactionViews(bool includeDeleted) {
    final cached = includeDeleted ? _cachedAllViews : _cachedActiveViews;
    if (cached != null) return cached;

    // The ordinary ledger, detail and search must not retain separate copies
    // of each view (including metadata, normalized search text and dates).
    Map<String, TransactionViewItem>? activeIndex;
    if (includeDeleted) {
      final active = _baseTransactionViews(false);
      activeIndex = _cachedViewById ??= {for (final v in active) v.row.id: v};
      if (active.length == _transactions.length) return _cachedAllViews = active;
    }
    final accountMap = _cachedAccountById ??= {for (final a in _accounts) a.id: a};
    final catMap = _cachedCategoryById ??= {for (final c in _categories) c.id: c};
    _cachedCategoryParents ??= {for (final c in _categories) c.id: c.parentId};

    final defaultTzMin = DateTime.now().timeZoneOffset.inMinutes;
    final defaultCurrency = _currentBook?.currency ?? 'CNY';
    final fallbackActor = currentDisplayName;

    final refundAgg = _refundAggregates(_transactions);
    final refundedSumByOriginal = refundAgg.refundedSum;
    final refundCountByOriginal = refundAgg.refundCount;

    final items = <TransactionViewItem>[];
    final byMonth = includeDeleted ? null : <int, List<TransactionViewItem>>{};

    for (final row in _transactions) {
      if (!includeDeleted && row.isDeleted) continue;
      if (activeIndex != null && !row.isDeleted) {
        items.add(activeIndex[row.id]!);
        continue;
      }
      final acc = accountMap[row.accountId];
      final toAcc = row.toAccountId == null ? null : accountMap[row.toAccountId!];
      final cat = row.categoryId == null ? null : catMap[row.categoryId!];
      final parentCat =
          cat?.parentId == null ? null : catMap[cat!.parentId!];

      final metadata = _decodeJsonMap(row.metadataJson);
      final isRefundRow = metadata[kTxMetadataRecordKind] == TxRecordKind.refund;
      final rawRefundOf = metadata[kTxMetadataRefundOf];
      final refundOfTxId =
          isRefundRow && rawRefundOf is String && rawRefundOf.isNotEmpty
              ? rawRefundOf
              : null;
      final rawTags = metadata['tags'];
      final List<String> tagsList;
      if (rawTags is List && rawTags.isNotEmpty) {
        final parsed = <String>[];
        for (final entry in rawTags) {
          final s = '$entry'.trim();
          if (s.isNotEmpty) parsed.add(s);
        }
        tagsList = parsed.isEmpty ? const [] : List<String>.unmodifiable(parsed);
      } else {
        tagsList = const [];
      }

      final tzMin = row.tzOffsetMin ?? defaultTzMin;
      final offsetLocal = DateTime.fromMillisecondsSinceEpoch(
        row.occurredAtMs + tzMin * 60 * 1000,
        isUtc: true,
      );
      final localDate =
          '${offsetLocal.year.toString().padLeft(4, '0')}-'
          '${offsetLocal.month.toString().padLeft(2, '0')}-'
          '${offsetLocal.day.toString().padLeft(2, '0')}';

      final deviceLocal = DateTime.fromMillisecondsSinceEpoch(row.occurredAtMs);
      final accountName = acc == null
          ? '已删除账户'
          : (acc.isDeleted ? '${acc.name}（已删除）' : acc.name);
      final toAccountName = toAcc == null
          ? null
          : (toAcc.isDeleted ? '${toAcc.name}（已删除）' : toAcc.name);

      final parentName = parentCat?.name ?? cat?.name;
      final leafName = parentCat != null ? cat?.name : null;
      final displayCatName = cat == null
          ? (row.txType == TxType.transfer ? '转账 · 跨币种' : '未分类')
          : (cat.isDeleted
                ? '${cat.name}（已删除）'
                : (parentCat != null
                      ? '${parentCat.name} · ${cat.name}'
                      : cat.name));

      final actor = row.createdByName ?? fallbackActor;
      final note = row.note ?? '';
      final loc = metadata['location'];
      final refundTag = isRefundRow ? '退款' : '';
      final haystack =
          '$note\u0000$displayCatName\u0000$accountName\u0000${toAccountName ?? ''}\u0000$actor\u0000${tagsList.join(' ')}\u0000${loc ?? ''}\u0000${metadata['receipt'] ?? ''}\u0000$refundTag'
              .toLowerCase();

      final view = TransactionViewItem(
        row: row,
        accountName: accountName,
        accountCurrency: acc?.currency ?? defaultCurrency,
        toAccountName: toAccountName,
        toAccountCurrency: toAcc?.currency,
        categoryName: displayCatName,
        parentCategoryName: parentName,
        leafCategoryName: leafName,
        categoryIcon: cat?.icon,
        // 两级外观独立：只取本分类颜色，缺失时由 categoryCandyColor 按图标回退。
        categoryColorHex: cat?.colorHex,
        metadata: metadata,
        tagsList: tagsList,
        localDate: localDate,
        localYear: deviceLocal.year,
        localMonth: deviceLocal.month,
        localDay: deviceLocal.day,
        searchHaystack: haystack,
        refundedAmount: refundedSumByOriginal[row.id] ?? 0,
        refundCount: refundCountByOriginal[row.id] ?? 0,
        refundOfTxId: refundOfTxId,
        sameMonthRefundedAmount: refundAgg.sameMonthRefundSum[row.id] ?? 0,
        isCrossMonthRefund: refundAgg.crossMonthByRefundId[row.id] ?? false,
      );
      items.add(view);
      activeIndex?[row.id] = view;
      if (byMonth != null) {
        final monthKey = deviceLocal.year * 12 + deviceLocal.month;
        byMonth.putIfAbsent(monthKey, () => []).add(view);
      }
    }

    final unmodifiable = List<TransactionViewItem>.unmodifiable(items);
    if (includeDeleted) {
      _cachedAllViews = unmodifiable;
    } else {
      _cachedActiveViews = unmodifiable;
      _cachedViewsByMonth = {
        for (final entry in byMonth!.entries)
          entry.key: List<TransactionViewItem>.unmodifiable(entry.value),
      };
    }
    return unmodifiable;
  }

  /// 查询某笔原支出关联的全部活跃退款流水（按到账时间倒序）。
  List<TransactionViewItem> refundsForTransaction(String originalTxId) {
    final base = _baseTransactionViews(false);
    return List<TransactionViewItem>.unmodifiable([
      for (final item in base)
        if (item.isRefund && item.refundOfTxId == originalTxId) item,
    ]);
  }

  /// 查询某笔退款流水对应的原支出账单。
  TransactionViewItem? originalTransactionForRefund(
    TransactionViewItem refundItem,
  ) {
    final originId = refundItem.refundOfTxId;
    if (!refundItem.isRefund || originId == null) return null;
    return transactionViewById(originId);
  }

  /// O(1) 按账单 ID 查找详情视图（包含已删除行）。
  TransactionViewItem? transactionViewById(String id) {
    final active = _baseTransactionViews(false);
    final index = _cachedViewById ??= {for (final v in active) v.row.id: v};
    final hit = index[id];
    if (hit != null || active.length == _transactions.length) return hit;
    // Deleted rows are uncommon and only materialized if actually requested.
    _baseTransactionViews(true);
    return index[id];
  }

  /// O(1) 获取指定公历年月下的所有活跃账单（与 `buildTransactionViews` 月份过滤完全等价）。
  List<TransactionViewItem> transactionViewsForMonth(int year, int month) {
    if (_cachedViewsByMonth == null) {
      _baseTransactionViews(false);
    }
    return _cachedViewsByMonth?[year * 12 + month] ?? const [];
  }

  List<TransactionViewItem> buildTransactionViews({
    int? filterTxType,
    String? filterActorName,
    String? searchQuery,
    DateTime? startDate,
    DateTime? endDate,
    String? accountId,
    String? categoryId,
    bool onlyPending = false,
    bool includeDeleted = false,
  }) {
    final base = _baseTransactionViews(includeDeleted);
    final query = searchQuery?.trim().toLowerCase();
    final hasQuery = query != null && query.isNotEmpty;

    if (filterTxType == null &&
        filterActorName == null &&
        !hasQuery &&
        startDate == null &&
        endDate == null &&
        accountId == null &&
        categoryId == null &&
        !onlyPending) {
      return base;
    }

    // 快速月桶路径：未包含已删除行且起止时间在同年同月完整范围内，直接命中 O(1) 月桶。
    Iterable<TransactionViewItem> candidates = base;
    if (!includeDeleted && startDate != null && endDate != null) {
      final monthSpan =
          (endDate.year - startDate.year) * 12 +
          (endDate.month - startDate.month);
      if (monthSpan == 0 &&
          startDate.day == 1 &&
          endDate.day >=
              DateTime(endDate.year, endDate.month + 1, 0).day) {
        final monthItems = transactionViewsForMonth(
          startDate.year,
          startDate.month,
        );
        if (filterTxType == null &&
            filterActorName == null &&
            !hasQuery &&
            accountId == null &&
            categoryId == null &&
            !onlyPending) {
          return monthItems;
        }
        candidates = monthItems;
      } else if (monthSpan >= 0 && monthSpan <= 12) {
        final combined = <TransactionViewItem>[];
        // 从最新月份向更早月份拼接，严格保持与 base 一致的 occurredAtMs 降序。
        for (var offset = monthSpan; offset >= 0; offset--) {
          final bucketMonth = startDate.year * 12 + startDate.month + offset;
          final items = _cachedViewsByMonth?[bucketMonth];
          if (items != null) combined.addAll(items);
        }
        candidates = combined;
      }
    }

    final startMs = startDate == null
        ? null
        : DateTime(startDate.year, startDate.month, startDate.day)
              .millisecondsSinceEpoch;
    final endMs = endDate == null
        ? null
        : DateTime(
            endDate.year,
            endDate.month,
            endDate.day,
            23,
            59,
            59,
            999,
          ).millisecondsSinceEpoch;
    final parentByCat = _cachedCategoryParents ?? const {};

    final filtered = <TransactionViewItem>[];
    for (final item in candidates) {
      final row = item.row;
      if (filterTxType != null && item.filterType != filterTxType) continue;
      if (onlyPending && row.syncStatus != SyncStatus.pending) continue;
      if (startMs != null && row.occurredAtMs < startMs) continue;
      if (endMs != null && row.occurredAtMs > endMs) continue;
      if (accountId != null &&
          row.accountId != accountId &&
          row.toAccountId != accountId) {
        continue;
      }
      if (filterActorName != null &&
          (row.createdByName ?? currentDisplayName) != filterActorName) {
        continue;
      }

      if (categoryId != null) {
        final matchDirect = row.categoryId == categoryId;
        final matchParent =
            row.categoryId != null && parentByCat[row.categoryId!] == categoryId;
        if (!matchDirect && !matchParent) continue;
      }

      if (hasQuery && !item.searchHaystack.contains(query)) {
        continue;
      }

      filtered.add(item);
    }
    return filtered;
  }

  /// 从指定已授权账本集合加载聚合流水、账户与成员列表。
  ///
  /// 鉴权边界：仅允许读取当前用户目录（[_books]）中已登记的账本；任何未登记或
  /// 跨用户的 `bookId` 均不会打开数据库，直接记录至 [MultiBookFilterSnapshot.rejectedBookIds]。
  Future<MultiBookFilterSnapshot> loadMultiBookFilterData(
    Set<String> requestedBookIds,
  ) async {
    final sessionId = _workspaceSessionId;
    final userId = currentUserId;
    final fallbackActor = currentDisplayName;
    final activeBookIdAtStart = _activeBookId;
    final activeBookReadOnlyAtStart = isReadOnlyBook;
    bool isStale() =>
        _disposed ||
        _workspaceSessionId != sessionId ||
        currentUserId != userId;

    final byBookId = {for (final b in _books) b.bookId: b};
    final effectiveRequested = requestedBookIds.isEmpty
        ? (activeBookIdAtStart != null
              ? <String>{activeBookIdAtStart}
              : const <String>{})
        : requestedBookIds;

    final authorized = <BookEntry>[];
    final rejectedIds = <String>[];
    for (final id in effectiveRequested) {
      final entry = byBookId[id];
      if (entry == null) {
        rejectedIds.add(id);
      } else {
        authorized.add(entry);
      }
    }

    final unavailableIds = <String>[];
    final allTransactions = <TransactionViewItem>[];
    final allAccounts = <FilterAccountOption>[];
    final actorSet = <String>{};
    final categoryParentsByBook = <String, Map<String, String?>>{};

    for (final entry in authorized) {
      if (isStale()) return MultiBookFilterSnapshot.aborted;
      if (entry.bookId == _activeBookId && _activeDb != null) {
        final activeViews = _baseTransactionViews(false);
        allTransactions.addAll(activeViews);
        final bName = _currentBook?.name ?? entry.displayName;
        for (final acc in activeAccounts) {
          allAccounts.add(
            FilterAccountOption(
              bookId: entry.bookId,
              bookName: bName,
              accountId: acc.id,
              accountName: acc.name,
              currency: acc.currency,
            ),
          );
        }
        actorSet.addAll(activeActors);
        categoryParentsByBook[entry.bookId] =
            Map<String, String?>.unmodifiable(
              _cachedCategoryParents ??
                  {for (final c in _categories) c.id: c.parentId},
            );
        continue;
      }

      try {
        // 先刷新当前活跃账本在连接池中的 MRU 位置，防止 LRU 回收正在展示的主账本连接。
        if (activeBookIdAtStart != null &&
            _activeBookId == activeBookIdAtStart &&
            _activeDb != null) {
          await dbManager.openBook(
            userId,
            activeBookIdAtStart,
            readOnly: activeBookReadOnlyAtStart,
          );
          if (isStale()) return MultiBookFilterSnapshot.aborted;
        }
        final db = await dbManager.openBook(
          userId,
          entry.bookId,
          readOnly: entry.readOnly,
        );
        if (isStale()) return MultiBookFilterSnapshot.aborted;
        final results = await Future.wait<Object?>([
          (db.select(db.books)..limit(1)).getSingleOrNull(),
          (db.select(db.accounts)
                ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
              .get(),
          (db.select(db.categories)
                ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
              .get(),
          (db.select(db.transactions)
                ..orderBy([(t) => OrderingTerm.desc(t.occurredAtMs)]))
              .get(),
        ]);
        if (isStale()) return MultiBookFilterSnapshot.aborted;
        final bookRow = results[0] as Book?;
        if (bookRow == null) {
          unavailableIds.add(entry.bookId);
          continue;
        }
        final accRows = results[1] as List<Account>;
        final catRows = results[2] as List<Category>;
        final txRows = results[3] as List<LedgerTransaction>;

        final views = _buildViewsFromRawRows(
          bookCurrency: bookRow.currency,
          accounts: accRows,
          categories: catRows,
          transactions: txRows,
          fallbackActor: fallbackActor,
        );
        allTransactions.addAll(views);

        for (final acc in accRows) {
          if (acc.isDeleted) continue;
          allAccounts.add(
            FilterAccountOption(
              bookId: entry.bookId,
              bookName: bookRow.name,
              accountId: acc.id,
              accountName: acc.name,
              currency: acc.currency,
            ),
          );
        }
        for (final tx in txRows) {
          if (tx.isDeleted) continue;
          actorSet.add(tx.createdByName ?? fallbackActor);
        }
        categoryParentsByBook[entry.bookId] = Map<String, String?>.unmodifiable(
          {for (final c in catRows) c.id: c.parentId},
        );
      } on Object {
        if (isStale()) return MultiBookFilterSnapshot.aborted;
        unavailableIds.add(entry.bookId);
      }
    }

    if (isStale()) return MultiBookFilterSnapshot.aborted;

    if (authorized.length > 1) {
      allTransactions.sort(
        (a, b) => b.row.occurredAtMs.compareTo(a.row.occurredAtMs),
      );
    }

    final sortedActors = actorSet.toList()..sort();
    return MultiBookFilterSnapshot(
      authorizedBookIds: List<String>.unmodifiable(
        authorized.map((e) => e.bookId),
      ),
      rejectedBookIds: List<String>.unmodifiable(rejectedIds),
      unavailableBookIds: List<String>.unmodifiable(unavailableIds),
      transactions: List<TransactionViewItem>.unmodifiable(allTransactions),
      accounts: List<FilterAccountOption>.unmodifiable(allAccounts),
      actors: List<String>.unmodifiable(sortedActors),
      categoryParentsByBook: Map<String, Map<String, String?>>.unmodifiable(
        categoryParentsByBook,
      ),
    );
  }

  /// 对单账本或多账本视图集合执行多选条件过滤（与 `buildTransactionViews` 规则完全一致）。
  List<TransactionViewItem> filterTransactionViews(
    List<TransactionViewItem> source, {
    Set<int>? filterTxTypes,
    Set<String>? filterAccountIds,
    Set<String>? filterActorNames,
    String? searchQuery,
    DateTime? startDate,
    DateTime? endDate,
    String? categoryId,
    bool onlyPending = false,
    Map<String, Map<String, String?>>? categoryParentsByBook,
  }) {
    final query = searchQuery?.trim().toLowerCase();
    final hasQuery = query != null && query.isNotEmpty;
    final hasTypes = filterTxTypes != null && filterTxTypes.isNotEmpty;
    final hasAccounts = filterAccountIds != null && filterAccountIds.isNotEmpty;
    final hasActors = filterActorNames != null && filterActorNames.isNotEmpty;

    final startMs = startDate == null
        ? null
        : DateTime(startDate.year, startDate.month, startDate.day)
              .millisecondsSinceEpoch;
    final endMs = endDate == null
        ? null
        : DateTime(
            endDate.year,
            endDate.month,
            endDate.day,
            23,
            59,
            59,
            999,
          ).millisecondsSinceEpoch;

    final fallbackParentMap = _cachedCategoryParents ?? const {};
    final filtered = <TransactionViewItem>[];
    for (final item in source) {
      final row = item.row;
      if (hasTypes && !filterTxTypes.contains(item.filterType)) continue;
      if (onlyPending && row.syncStatus != SyncStatus.pending) continue;
      if (startMs != null && row.occurredAtMs < startMs) continue;
      if (endMs != null && row.occurredAtMs > endMs) continue;
      if (hasAccounts &&
          !filterAccountIds.contains(row.accountId) &&
          (row.toAccountId == null ||
              !filterAccountIds.contains(row.toAccountId!))) {
        continue;
      }
      if (hasActors &&
          !filterActorNames.contains(row.createdByName ?? currentDisplayName)) {
        continue;
      }

      if (categoryId != null) {
        final parentMap =
            categoryParentsByBook?[row.bookId] ?? fallbackParentMap;
        final matchDirect = row.categoryId == categoryId;
        final matchParent =
            row.categoryId != null && parentMap[row.categoryId!] == categoryId;
        if (!matchDirect && !matchParent) continue;
      }

      if (hasQuery && !item.searchHaystack.contains(query)) {
        continue;
      }

      filtered.add(item);
    }
    return filtered;
  }

  List<TransactionViewItem> _buildViewsFromRawRows({
    required String bookCurrency,
    required List<Account> accounts,
    required List<Category> categories,
    required List<LedgerTransaction> transactions,
    required String fallbackActor,
  }) {
    final accountMap = {for (final a in accounts) a.id: a};
    final catMap = {for (final c in categories) c.id: c};
    final defaultTzMin = DateTime.now().timeZoneOffset.inMinutes;

    final refundAgg = _refundAggregates(transactions);
    final refundedSumByOriginal = refundAgg.refundedSum;
    final refundCountByOriginal = refundAgg.refundCount;

    final items = <TransactionViewItem>[];
    for (final row in transactions) {
      if (row.isDeleted) continue;
      final acc = accountMap[row.accountId];
      final toAcc =
          row.toAccountId == null ? null : accountMap[row.toAccountId!];
      final cat = row.categoryId == null ? null : catMap[row.categoryId!];
      final parentCat = cat?.parentId == null ? null : catMap[cat!.parentId!];

      final metadata = _decodeJsonMap(row.metadataJson);
      final isRefundRow =
          metadata[kTxMetadataRecordKind] == TxRecordKind.refund;
      final rawRefundOf = metadata[kTxMetadataRefundOf];
      final refundOfTxId =
          isRefundRow && rawRefundOf is String && rawRefundOf.isNotEmpty
          ? rawRefundOf
          : null;
      final rawTags = metadata['tags'];
      final List<String> tagsList;
      if (rawTags is List && rawTags.isNotEmpty) {
        final parsed = <String>[];
        for (final entry in rawTags) {
          final s = '$entry'.trim();
          if (s.isNotEmpty) parsed.add(s);
        }
        tagsList = parsed.isEmpty
            ? const []
            : List<String>.unmodifiable(parsed);
      } else {
        tagsList = const [];
      }

      final tzMin = row.tzOffsetMin ?? defaultTzMin;
      final offsetLocal = DateTime.fromMillisecondsSinceEpoch(
        row.occurredAtMs + tzMin * 60 * 1000,
        isUtc: true,
      );
      final localDate =
          '${offsetLocal.year.toString().padLeft(4, '0')}-'
          '${offsetLocal.month.toString().padLeft(2, '0')}-'
          '${offsetLocal.day.toString().padLeft(2, '0')}';

      final deviceLocal = DateTime.fromMillisecondsSinceEpoch(row.occurredAtMs);
      final accountName = acc == null
          ? '已删除账户'
          : (acc.isDeleted ? '${acc.name}（已删除）' : acc.name);
      final toAccountName = toAcc == null
          ? null
          : (toAcc.isDeleted ? '${toAcc.name}（已删除）' : toAcc.name);

      final parentName = parentCat?.name ?? cat?.name;
      final leafName = parentCat != null ? cat?.name : null;
      final displayCatName = cat == null
          ? (row.txType == TxType.transfer ? '转账 · 跨币种' : '未分类')
          : (cat.isDeleted
                ? '${cat.name}（已删除）'
                : (parentCat != null
                      ? '${parentCat.name} · ${cat.name}'
                      : cat.name));

      final actor = row.createdByName ?? fallbackActor;
      final note = row.note ?? '';
      final loc = metadata['location'];
      final refundTag = isRefundRow ? '退款' : '';
      final haystack =
          '$note\u0000$displayCatName\u0000$accountName\u0000${toAccountName ?? ''}\u0000$actor\u0000${tagsList.join(' ')}\u0000${loc ?? ''}\u0000${metadata['receipt'] ?? ''}\u0000$refundTag'
              .toLowerCase();

      items.add(
        TransactionViewItem(
          row: row,
          accountName: accountName,
          accountCurrency: acc?.currency ?? bookCurrency,
          toAccountName: toAccountName,
          toAccountCurrency: toAcc?.currency,
          categoryName: displayCatName,
          parentCategoryName: parentName,
          leafCategoryName: leafName,
          categoryIcon: cat?.icon,
          // 两级外观独立：只取本分类颜色，缺失时由 categoryCandyColor 按图标回退。
          categoryColorHex: cat?.colorHex,
          metadata: metadata,
          tagsList: tagsList,
          localDate: localDate,
          localYear: deviceLocal.year,
          localMonth: deviceLocal.month,
          localDay: deviceLocal.day,
          searchHaystack: haystack,
          refundedAmount: refundedSumByOriginal[row.id] ?? 0,
          refundCount: refundCountByOriginal[row.id] ?? 0,
          refundOfTxId: refundOfTxId,
          sameMonthRefundedAmount: refundAgg.sameMonthRefundSum[row.id] ?? 0,
          isCrossMonthRefund: refundAgg.crossMonthByRefundId[row.id] ?? false,
        ),
      );
    }
    return items;
  }

  // ------------------------------------------------------------------
  // 成员、邀请、转让、退出与删除
  // ------------------------------------------------------------------

  Future<BookInviteInfo> createInvite() async {
    final bookId = _activeBookId;
    if (bookId == null) throw StateError('未选择账本');
    late BookInviteInfo info;
    await _runBusy(() async {
      info = await authBookApi.createInvite(bookId);
    });
    return info;
  }

  Future<void> revokeInvite(String inviteId) async {
    final bookId = _activeBookId;
    if (bookId == null) return;
    await _runBusy(() async {
      await authBookApi.revokeInvite(bookId: bookId, inviteId: inviteId);
    });
  }

  Future<void> removeMember(String targetUserId) async {
    final bookId = _activeBookId;
    if (bookId == null) return;
    await _runBusy(() async {
      await authBookApi.removeMember(
        bookId: bookId,
        targetUserId: targetUserId,
      );
      await refreshRemoteBooksAndSync();
    });
  }

  Future<void> leaveCurrentBook() async {
    final bookId = _activeBookId;
    if (bookId == null) return;
    await _runBusy(() async {
      await authBookApi.leaveBook(bookId);
      final dao = activeSyncDao;
      if (dao != null) {
        await dao.markMembershipTerminal(
          reason: PauseReason.memberRemoved,
          membershipStatus: MembershipStatus.left,
        );
      }
      if (_registry != null) {
        await SyncCatalogStore(_registry!, clock: _clock).markReadOnly(
          bookId: bookId,
          membershipStatus: MembershipStatus.left,
          removedAtMs: _clock(),
        );
      }
      await dbManager.closeBook(currentUserId, bookId);
      await _reloadBooksList();
      await _openBook(bookId);
    });
  }

  Future<void> deleteCurrentBook() async {
    final bookId = _activeBookId;
    if (bookId == null) return;
    await _runBusy(() async {
      if (!isGuest) {
        await authBookApi.deleteBook(bookId);
      } else {
        await activeLedgerDao?.softDeleteBook();
      }
      if (_registry != null) {
        await SyncCatalogStore(_registry!, clock: _clock).markReadOnly(
          bookId: bookId,
          membershipStatus: MembershipStatus.removed,
          removedAtMs: _clock(),
        );
      }
      await dbManager.closeBook(currentUserId, bookId);
      await _reloadBooksList();
      await _openBook(bookId);
    });
  }

  Future<void> deleteReadOnlyLocalCopy(String bookId) async {
    await _runBusy(() async {
      _dbProvider?.unpin(currentUserId, bookId);
      await dbManager.closeBook(currentUserId, bookId);
      final file = await _bookFileProvider(currentUserId, bookId);
      await LocalNoteImages.instance.purgeBook(currentUserId,bookId);
      for (final p in [file.path, '${file.path}-wal', '${file.path}-shm']) {
        final f = File(p);
        if (await f.exists()) await f.delete();
      }
      if (_registry != null) {
        await (_registry!.delete(
          _registry!.bookRegistry,
        )..where((t) => t.bookId.equals(bookId))).go();
      }
      await _reloadBooksList();
      if (_activeBookId == bookId) {
        _activeBookId = null;
        _activeDb = null;
        if (_books.isNotEmpty) {
          await _openBook(_books.first.bookId);
        } else {
          _clearActiveBookState();
        }
      }
    });
  }

  Future<TransferRequestInfo> initiateOwnershipTransfer({
    required String toUserId,
    required String toDisplayName,
  }) async {
    final bookId = _activeBookId;
    if (bookId == null) throw StateError('未选择账本');
    late TransferRequestInfo info;
    await _runBusy(() async {
      final raw = await authBookApi.createTransfer(
        bookId: bookId,
        toUserId: toUserId,
      );
      info = TransferRequestInfo(
        id: raw.id,
        bookId: raw.bookId,
        fromUserId: raw.fromUserId,
        toUserId: raw.toUserId,
        status: raw.status,
        createdAtMs: raw.createdAtMs,
        toDisplayName: toDisplayName,
      );
      _session = _session.copyWith(
        pendingTransfers: {..._session.pendingTransfers, bookId: info},
      );
      await tokenStore.updateSnapshot(_session);
    });
    return info;
  }

  Future<void> cancelOwnershipTransfer(String requestId) async {
    final bookId = _activeBookId;
    if (bookId == null) return;
    await _runBusy(() async {
      await authBookApi.cancelTransfer(bookId: bookId, requestId: requestId);
      final next = Map<String, TransferRequestInfo>.from(
        _session.pendingTransfers,
      )..remove(bookId);
      _session = _session.copyWith(pendingTransfers: next);
      await tokenStore.updateSnapshot(_session);
    });
  }

  Future<void> acceptOwnershipTransfer(String requestId) async {
    final bookId = _activeBookId;
    if (bookId == null) return;
    await _runBusy(() async {
      await authBookApi.acceptTransfer(bookId: bookId, requestId: requestId);
      await refreshRemoteBooksAndSync();
    });
  }

  Future<void> declineOwnershipTransfer(String requestId) async {
    final bookId = _activeBookId;
    if (bookId == null) return;
    await _runBusy(() async {
      await authBookApi.declineTransfer(bookId: bookId, requestId: requestId);
      await refreshRemoteBooksAndSync();
    });
  }

  // ------------------------------------------------------------------
  // 同步、冲突合并、无法同步修正、409 对齐与重置
  // ------------------------------------------------------------------

  Future<SyncRoundResult?> syncNow() async {
    final bookId = _activeBookId;
    if (bookId == null || isGuest || isReadOnlyBook || _syncingNow) {
      return null;
    }
    _syncingNow = true;
    _statusMessage = null;
    _notifyUiPreferenceChanged();
    SyncRoundResult? result;
    try {
      result = await syncEngine.syncBook(
        currentUserId,
        bookId,
        trigger: SyncTrigger.manual,
      );
      _lastSyncResult = result;
      await reloadActiveBook();
    } finally {
      _syncingNow = false;
      _notifyUiPreferenceChanged();
    }
    return result;
  }

  Future<ConflictResolveOutcome> resolveConflict({
    required String localTicketId,
    required String resolution,
    bool keepBoth = false,
    Map<String, Object?>? mergedFields,
  }) async {
    final bookId = _activeBookId;
    if (bookId == null) throw StateError('未选择账本');
    late ConflictResolveOutcome outcome;
    await _runBusy(() async {
      outcome = await syncEngine.resolveConflict(
        userId: currentUserId,
        bookId: bookId,
        localTicketId: localTicketId,
        resolution: resolution,
        keepBoth: keepBoth,
        fields: mergedFields,
      );
      await reloadActiveBook();
      if (outcome.resolved && outcome.recreatedRowId != null && !isGuest) {
        unawaited(syncNow());
      }
    });
    return outcome;
  }

  Future<String> recreateGoneTicket(SyncConflict ticket) async {
    final dao = activeSyncDao;
    if (dao == null) throw StateError('未打开账本');
    late String newId;
    await _runBusy(() async {
      newId = await dao.recreateGoneRow(
        entity: ticket.entity,
        rowId: ticket.rowId,
        ticketId: ticket.id,
      );
      await reloadActiveBook();
      _scheduleLocalWriteSync();
    });
    return newId;
  }

  Future<void> discardGoneTicket(SyncConflict ticket) async {
    final dao = activeSyncDao;
    if (dao == null) throw StateError('未打开账本');
    await _runBusy(() async {
      await dao.discardGoneRow(
        entity: ticket.entity,
        rowId: ticket.rowId,
        ticketId: ticket.id,
      );
      await reloadActiveBook();
    });
  }

  /// 修正无法同步账单（`v1-19`）：修改后重置为 `PENDING` 并发起同步。
  Future<void> fixRejectedTransaction({
    required String txId,
    required int amount,
    required String accountId,
    String? toAccountId,
    String? categoryId,
    int? toAmount,
    String? note,
  }) async {
    final db = _activeDb;
    final dao = activeLedgerDao;
    if (db == null || dao == null) throw StateError('未打开账本');
    await _runBusy(() async {
      final row = await (db.select(
        db.transactions,
      )..where((t) => t.id.equals(txId))).getSingle();
      await dao.updateTransaction(
        txId,
        accountId: accountId,
        toAccountId: toAccountId,
        clearToAccount: row.txType != TxType.transfer,
        categoryId: categoryId,
        clearCategory: categoryId == null,
        amount: amount,
        toAmount: toAmount,
        clearToAmount: toAmount == null,
        note: note,
        clearNote: note == null || note.isEmpty,
      );
      await db.customUpdate(
        'UPDATE transactions SET missing_parent_attempts = 0 WHERE id = ?',
        variables: [Variable.withString(txId)],
        updates: {db.transactions},
      );
      await reloadActiveBook();
      if (!isGuest) {
        await syncNow();
      }
    });
  }

  /// 撤销无法同步记录的本地修改（绝不执行会误删其他未同步账单的 Hard Reset）。
  Future<void> discardRejectedRow(String entityWire, String rowId) async {
    final db = _activeDb;
    if (db == null) return;
    await _runBusy(() async {
      final entity = SyncEntity.fromWire(entityWire);
      if (entity == SyncEntity.transactions) {
        final row = await (db.select(
          db.transactions,
        )..where((t) => t.id.equals(rowId))).getSingleOrNull();
        if (row != null && row.version == 0) {
          await db.transaction(() async {
            await (db.delete(
              db.transactions,
            )..where((t) => t.id.equals(rowId))).go();
            await activeLedgerDao?.recalculateAllBalances();
          });
        } else {
          await (db.update(db.transactions)..where((t) => t.id.equals(rowId)))
              .write(
                const TransactionsCompanion(
                  syncStatus: Value(SyncStatus.synced),
                ),
              );
          await syncEngine.softReset(currentUserId, _activeBookId!);
        }
      } else {
        // 骨架行撤销：仅把该条拒收行标记退回后走安全校准（Soft Reset），保留全部未同步流水与冲突工单。
        if (entity == SyncEntity.accounts) {
          final acc = await (db.select(
            db.accounts,
          )..where((t) => t.id.equals(rowId))).getSingleOrNull();
          if (acc != null && acc.version == 0) {
            await db.transaction(() async {
              await (db.delete(
                db.accounts,
              )..where((t) => t.id.equals(rowId))).go();
              await activeLedgerDao?.recalculateAllBalances();
            });
          } else {
            await (db.update(db.accounts)..where((t) => t.id.equals(rowId)))
                .write(
                  const AccountsCompanion(syncStatus: Value(SyncStatus.synced)),
                );
            await syncEngine.softReset(currentUserId, _activeBookId!);
          }
        } else if (entity == SyncEntity.categories) {
          final cat = await (db.select(
            db.categories,
          )..where((t) => t.id.equals(rowId))).getSingleOrNull();
          if (cat != null && cat.version == 0) {
            await (db.delete(
              db.categories,
            )..where((t) => t.id.equals(rowId))).go();
          } else {
            await (db.update(db.categories)..where((t) => t.id.equals(rowId)))
                .write(
                  const CategoriesCompanion(
                    syncStatus: Value(SyncStatus.synced),
                  ),
                );
            await syncEngine.softReset(currentUserId, _activeBookId!);
          }
        } else {
          await (db.update(db.books)..where((t) => t.id.equals(rowId))).write(
            const BooksCompanion(syncStatus: Value(SyncStatus.synced)),
          );
          await syncEngine.softReset(currentUserId, _activeBookId!);
        }
      }
      await reloadActiveBook();
    });
  }

  Future<LocalUnsyncedBreakdown> inspectUnsyncedBreakdown() async {
    final db = _activeDb;
    if (db == null) {
      return const LocalUnsyncedBreakdown(
        offlineCreatedTxs: [],
        modifiedSyncedTxs: [],
        deletedSyncedTxs: [],
        otherDirtyRows: 0,
        openConflicts: 0,
      );
    }
    final dirtyTxs = await (db.select(
      db.transactions,
    )..where((t) => t.syncStatus.equals(SyncStatus.synced).not())).get();
    final created = <LedgerTransaction>[];
    final modified = <LedgerTransaction>[];
    final deleted = <LedgerTransaction>[];
    for (final tx in dirtyTxs) {
      if (tx.version == 0 && !tx.isDeleted) {
        created.add(tx);
      } else if (tx.isDeleted) {
        deleted.add(tx);
      } else {
        modified.add(tx);
      }
    }
    final dirtyAccounts = await (db.select(
      db.accounts,
    )..where((t) => t.syncStatus.equals(SyncStatus.synced).not())).get();
    final dirtyCats = await (db.select(
      db.categories,
    )..where((t) => t.syncStatus.equals(SyncStatus.synced).not())).get();
    final dirtyBooks = await (db.select(
      db.books,
    )..where((t) => t.syncStatus.equals(SyncStatus.synced).not())).get();

    return LocalUnsyncedBreakdown(
      offlineCreatedTxs: created,
      modifiedSyncedTxs: modified,
      deletedSyncedTxs: deleted,
      otherDirtyRows:
          dirtyAccounts.length + dirtyCats.length + dirtyBooks.length,
      openConflicts: _openConflicts.length,
    );
  }

  Future<EpochAlignmentResult> alignAfterEpochMismatch({
    required EpochAlignmentChoice choice,
    List<String> carryOverIds = const [],
    Map<String, ({String accountId, String? categoryId})> remappedParents =
        const {},
    Future<void> Function(RescueExport export)? onRescueExport,
  }) async {
    final bookId = _activeBookId;
    if (bookId == null) throw StateError('未选择账本');
    late EpochAlignmentResult result;
    await _runBusy(() async {
      // 如果用户在重连向导里提前为离线新建选好了新账户/分类，先写回本地再执行 Hard Reset + 重插。
      if (choice == EpochAlignmentChoice.keepNewOnly &&
          remappedParents.isNotEmpty) {
        final db = _activeDb;
        if (db != null) {
          for (final entry in remappedParents.entries) {
            await (db.update(
              db.transactions,
            )..where((t) => t.id.equals(entry.key))).write(
              TransactionsCompanion(
                accountId: Value(entry.value.accountId),
                categoryId: Value(entry.value.categoryId),
              ),
            );
          }
        }
      }
      result = await syncEngine.alignAfterEpochMismatch(
        currentUserId,
        bookId,
        choice: choice,
        carryOverIds: carryOverIds,
        onRescueExport: onRescueExport,
      );
      await reloadActiveBook();
    });
    return result;
  }

  Future<void> softResetCurrentBook() async {
    final bookId = _activeBookId;
    if (bookId == null || isReadOnlyBook) return;
    await _runBusy(() async {
      await syncEngine.softReset(currentUserId, bookId);
      await reloadActiveBook();
    });
  }

  Future<void> hardResetCurrentBook() async {
    final bookId = _activeBookId;
    if (bookId == null || isReadOnlyBook) return;
    await _runBusy(() async {
      await syncEngine.hardReset(currentUserId, bookId);
      await reloadActiveBook();
    });
  }

  // ------------------------------------------------------------------
  // 快照管理与只读预览（v1-14 / v1-18）
  // ------------------------------------------------------------------

  Future<void> loadSnapshots() async {
    final bookId = _activeBookId;
    final state = _currentSyncState;
    if (bookId == null || state == null || isGuest) return;
    await _runBusy(() async {
      _snapshots = await syncApi.listSnapshots(
        bookId: bookId,
        epoch: state.syncEpoch,
      );
    });
  }

  Future<RemoteSnapshot> createManualSnapshot() async {
    final bookId = _activeBookId;
    final state = _currentSyncState;
    if (bookId == null || state == null) throw StateError('未选择账本');
    late RemoteSnapshot created;
    await _runBusy(() async {
      created = await authBookApi.createSnapshot(
        bookId: bookId,
        epoch: state.syncEpoch,
      );
      _snapshots = [created, ..._snapshots];
    });
    return created;
  }

  Future<RemoteSnapshot> uploadSnapshotJson(String rawJson) async {
    final bookId = _activeBookId;
    final state = _currentSyncState;
    if (bookId == null || state == null) throw StateError('未选择账本');
    late RemoteSnapshot uploaded;
    await _runBusy(() async {
      final bytes = utf8.encode(rawJson);
      final digest = await Sha256().hash(bytes);
      final sha = [
        for (final b in digest.bytes) b.toRadixString(16).padLeft(2, '0'),
      ].join();
      uploaded = await authBookApi.uploadSnapshot(
        bookId: bookId,
        epoch: state.syncEpoch,
        bytes: bytes,
        checksumSha256: sha,
      );
      _snapshots = [uploaded, ..._snapshots];
    });
    return uploaded;
  }

  Future<PreviewSnapshotData> startRestorePreview(String snapshotId) async {
    final bookId = _activeBookId;
    if (bookId == null) throw StateError('未选择账本');
    late PreviewSnapshotData loaded;
    await _runBusy(() async {
      final res = await syncEngine.startRestorePreview(
        userId: currentUserId,
        bookId: bookId,
        snapshotId: snapshotId,
      );
      loaded = await _loadPreviewDatabase(
        File(res.previewFilePath),
        snapshotId: snapshotId,
        epoch: res.epoch,
        snapshotSeq: res.snapshotSeq,
      );
      _previewData = loaded;
      await reloadActiveBook();
    });
    return loaded;
  }

  Future<void> _tryRestorePreviewView(String bookId) async {
    try {
      final file = await _previewFileProvider(currentUserId, bookId);
      if (await file.exists()) {
        _previewData = await _loadPreviewDatabase(
          file,
          snapshotId: _session.pendingRestores[bookId]?.snapshotId ?? '',
          epoch: _currentSyncState?.syncEpoch ?? 1,
          snapshotSeq: _currentSyncState?.lastSyncSeq ?? 0,
        );
      }
    } on Object {
      // 无法打开预览库时不阻塞主账本界面，用户可点击取消还原解除锁定。
    }
  }

  Future<PreviewSnapshotData> _loadPreviewDatabase(
    File file, {
    required String snapshotId,
    required int epoch,
    required int snapshotSeq,
  }) async {
    final previewDb = AppDatabase(_previewExecutorProvider(file));
    try {
      final state = await (previewDb.select(
        previewDb.syncStates,
      )..limit(1)).getSingleOrNull();
      final book = await (previewDb.select(
        previewDb.books,
      )..limit(1)).getSingleOrNull();
      final accs = await (previewDb.select(
        previewDb.accounts,
      )..orderBy([(t) => OrderingTerm.asc(t.sortOrder)])).get();
      final bals = await previewDb.select(previewDb.localAccountBalances).get();
      final cats = await previewDb.select(previewDb.categories).get();
      final txs = await (previewDb.select(
        previewDb.transactions,
      )..orderBy([(t) => OrderingTerm.desc(t.occurredAtMs)])).get();
      return PreviewSnapshotData(
        snapshotId: snapshotId,
        epoch: state?.syncEpoch ?? epoch,
        snapshotSeq: state?.lastSyncSeq ?? snapshotSeq,
        book: book,
        accounts: accs,
        balances: {for (final b in bals) b.accountId: b.computedBalance},
        categories: cats,
        transactions: txs,
      );
    } finally {
      await previewDb.close();
    }
  }

  Future<void> cancelRestorePreview() async {
    final bookId = _activeBookId;
    if (bookId == null) return;
    await _runBusy(() async {
      _previewData = null;
      await syncEngine.cancelRestorePreview(
        userId: currentUserId,
        bookId: bookId,
      );
      await reloadActiveBook();
    });
  }

  Future<RestoreImpact> fetchRestoreImpact(String snapshotId) async {
    final bookId = _activeBookId;
    final state = _currentSyncState;
    if (bookId == null || state == null) throw StateError('未选择账本');
    return syncApi.restoreImpact(
      bookId: bookId,
      epoch: state.syncEpoch,
      snapshotId: snapshotId,
    );
  }

  Future<RestoreConfirmResult> confirmRestore(String snapshotId) async {
    final bookId = _activeBookId;
    if (bookId == null) throw StateError('未选择账本');
    late RestoreConfirmResult result;
    await _runBusy(() async {
      // 跨进程幂等：如果之前对同一快照已有未完成的 restoreRequestId 则沿用，否则生成并先持久化。
      final existingIntent = _session.pendingRestores[bookId];
      final requestId =
          (existingIntent != null && existingIntent.snapshotId == snapshotId)
          ? existingIntent.restoreRequestId
          : newUuidV7();
      final nextRestores = Map<String, PendingRestoreIntent>.from(
        _session.pendingRestores,
      );
      nextRestores[bookId] = PendingRestoreIntent(
        restoreRequestId: requestId,
        snapshotId: snapshotId,
        createdAtMs: _clock(),
      );
      _session = _session.copyWith(pendingRestores: nextRestores);
      await tokenStore.updateSnapshot(_session);

      _previewData = null;
      result = await syncEngine.confirmRestore(
        userId: currentUserId,
        bookId: bookId,
        snapshotId: snapshotId,
        restoreRequestId: requestId,
      );

      final cleared = Map<String, PendingRestoreIntent>.from(
        _session.pendingRestores,
      )..remove(bookId);
      _session = _session.copyWith(pendingRestores: cleared);
      await tokenStore.updateSnapshot(_session);

      await reloadActiveBook();
      await loadSnapshots();
    });
    return result;
  }

  // ------------------------------------------------------------------
  // 导出（JSON 救援 / CSV 含冲突双版 / 近 7 天同步日志）
  // ------------------------------------------------------------------

  Future<String> exportRescueJson() async {
    final dao = activeSyncDao;
    if (dao == null) return '{}';
    final rescue = await dao.buildRescueExport();
    return encodeJsonDocument(rescue.document);
  }

  Future<String> exportBookCsv() async {
    final accMap = {for (final a in _accounts) a.id: a};
    final catMap = {for (final c in _categories) c.id: c};
    final buf = StringBuffer();
    buf.writeln(
      'record_kind,id,tx_type,amount_minor,currency,to_amount_minor,account,to_account,category,occurred_at_iso,note,actor_name,sync_state,is_deleted',
    );
    for (final tx in _transactions) {
      final acc = accMap[tx.accountId];
      final toAcc = tx.toAccountId == null ? null : accMap[tx.toAccountId!];
      final cat = tx.categoryId == null ? null : catMap[tx.categoryId!];
      final occurred = DateTime.fromMillisecondsSinceEpoch(
        tx.occurredAtMs,
        isUtc: true,
      ).toIso8601String();
      buf.writeln(
        [
          'TRANSACTION',
          tx.id,
          txTypeLabel(tx.txType),
          tx.amount,
          acc?.currency ?? (_currentBook?.currency ?? 'CNY'),
          tx.toAmount ?? '',
          acc?.name ?? '',
          toAcc?.name ?? '',
          cat?.name ?? '',
          occurred,
          tx.note ?? '',
          tx.createdByName ?? currentDisplayName,
          tx.syncStatus,
          tx.isDeleted,
        ].map(_csvCell).join(','),
      );
    }

    // 导出待确认冲突双版（v1-20 要求同时导出本地版本与云端版本）。
    for (final ticket in _openConflicts) {
      final localMap = _decodeJsonMap(ticket.localRowJson);
      final remoteMap = ticket.serverRowJson == null
          ? const <String, Object?>{}
          : _decodeJsonMap(ticket.serverRowJson!);
      buf.writeln(
        [
          'CONFLICT_LOCAL',
          ticket.rowId,
          ticket.entity,
          localMap['amount'] ?? '',
          '',
          localMap['to_amount'] ?? '',
          localMap['account_id'] ?? '',
          localMap['to_account_id'] ?? '',
          localMap['category_id'] ?? '',
          localMap['occurred_at'] ?? localMap['occurred_at_ms'] ?? '',
          localMap['note'] ?? '',
          currentDisplayName,
          ticket.state,
          localMap['is_deleted'] ?? '',
        ].map(_csvCell).join(','),
      );
      if (remoteMap.isNotEmpty) {
        buf.writeln(
          [
            'CONFLICT_SERVER',
            ticket.rowId,
            ticket.entity,
            remoteMap['amount'] ?? '',
            '',
            remoteMap['to_amount'] ?? '',
            remoteMap['account_id'] ?? '',
            remoteMap['to_account_id'] ?? '',
            remoteMap['category_id'] ?? '',
            remoteMap['occurred_at'] ?? '',
            remoteMap['note'] ?? '',
            ticket.remoteActorName ?? '成员',
            ticket.state,
            remoteMap['is_deleted'] ?? '',
          ].map(_csvCell).join(','),
        );
      }
    }
    return buf.toString();
  }

  Future<String> exportSyncLogs() => log.export();

  static Map<String, Object?> _decodeJsonMap(String raw) {
    if (raw.isEmpty || raw == '{}') return const {};
    final cached = _decodedJsonCache[raw];
    if (cached != null) return cached;
    try {
      final d = jsonDecode(raw);
      if (d is Map) {
        final result = Map<String, Object?>.unmodifiable(
          d.map((k, v) => MapEntry('$k', v)),
        );
        if (_decodedJsonCache.length >= 1024) {
          _decodedJsonCache.clear();
        }
        _decodedJsonCache[raw] = result;
        return result;
      }
    } on Object {
      // ignore
    }
    return const {};
  }

  static String _csvCell(Object? value) {
    final s = '${value ?? ''}';
    if (s.contains(',') || s.contains('"') || s.contains('\n')) {
      return '"${s.replaceAll('"', '""')}"';
    }
    return s;
  }

  Future<void> _runBusy(Future<void> Function() action) async {
    _busy = true;
    _statusMessage = null;
    _notifyUiPreferenceChanged();
    try {
      await action();
    } finally {
      _busy = false;
      _notifyUiPreferenceChanged();
    }
  }
}
