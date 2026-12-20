import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:treazure/app/treazure_controller.dart';
import 'package:treazure/core/logging/structured_log.dart';
import 'package:treazure/data/local/app_database.dart';
import 'package:treazure/data/local/connection/connection_manager.dart';
import 'package:treazure/data/local/connection/native_connection.dart';
import 'package:treazure/data/local/registry_database.dart';
import 'package:treazure/data/local/session_storage.dart';
import 'package:treazure/data/sync/sync_engine.dart';
import 'package:treazure/domain/ledger/ledger_rules.dart';
import 'package:treazure/domain/sync/app_terminology.dart';
import 'package:treazure/domain/sync/auth_models.dart';
import 'package:treazure/domain/sync/sync_api.dart';
import 'package:treazure/domain/sync/sync_models.dart';
import 'package:treazure/ui/pages/ledger_home_page.dart';
import 'package:treazure/ui/pages/main_shell_page.dart';
import 'package:treazure/ui/pages/search_filter_page.dart';
import 'package:treazure/ui/pages/stats_page.dart';
import 'package:treazure/ui/theme/treazure_theme.dart';
import 'package:treazure/ui/widgets/money_widgets.dart';

class _NoopSyncApi implements SyncApi {
  List<RemoteBook> remoteBooks = const [];

  @override
  Future<SnapshotDownload> downloadSnapshot({
    required String bookId,
    required int epoch,
    required String snapshotId,
  }) => throw UnimplementedError();

  @override
  Future<ServerSyncState> fetchState(String bookId) =>
      throw UnimplementedError();

  @override
  Future<List<RemoteBook>> listBooks() async => remoteBooks;

  @override
  Future<List<ServerConflict>> listConflicts({
    required String bookId,
    required int epoch,
    String? status,
    int? changedSinceMs,
  }) async => const [];

  @override
  Future<BookEventPage> listEvents({
    required String bookId,
    required int afterId,
    int limit = 100,
  }) async => const BookEventPage(events: [], nextId: 0, hasMore: false);

  @override
  Future<List<RemoteSnapshot>> listSnapshots({
    required String bookId,
    required int epoch,
  }) async => const [];

  @override
  Future<PullPage> pull({
    required String bookId,
    required int epoch,
    required int cursor,
    int limit = 500,
  }) => throw UnimplementedError();

  @override
  Future<PushResponse> push({
    required String bookId,
    required int epoch,
    required String frozenPayloadJson,
  }) => throw UnimplementedError();

  @override
  Future<BookRegistrationResult> registerBook({
    required String bookId,
    required String name,
    required String currency,
    String? icon,
    int? sortOrder,
    int? createdAtMs,
    int? updatedAtMs,
  }) async => BookRegistrationResult(
    bookId: bookId,
    epoch: 1,
    currentSeq: 0,
    role: BookRole.owner,
  );

  @override
  Future<ResolveConflictResult> resolveConflict({
    required String bookId,
    required int epoch,
    required ResolveConflictRequest request,
  }) => throw UnimplementedError();

  @override
  Future<RestoreResult> restore({
    required String bookId,
    required String restoreRequestId,
    required String snapshotId,
    required int expectedEpoch,
  }) => throw UnimplementedError();

  @override
  Future<RestoreImpact> restoreImpact({
    required String bookId,
    required int epoch,
    required String snapshotId,
  }) => throw UnimplementedError();

  @override
  Future<SnapshotPage> snapshot({
    required String bookId,
    required int epoch,
    String? cursor,
    int limit = 1000,
  }) => throw UnimplementedError();
}

class _NoopAuthApi implements AuthBookApi {
  AuthSession? nextLoginSession;

  @override
  Future<AcceptInviteResult> acceptInvite(String code) =>
      throw UnimplementedError();

  @override
  Future<void> acceptTransfer({
    required String bookId,
    required String requestId,
  }) => throw UnimplementedError();

  @override
  Future<void> cancelTransfer({
    required String bookId,
    required String requestId,
  }) => throw UnimplementedError();

  @override
  Future<BookInviteInfo> createInvite(String bookId) =>
      throw UnimplementedError();

  @override
  Future<RemoteSnapshot> createSnapshot({
    required String bookId,
    required int epoch,
  }) => throw UnimplementedError();

  @override
  Future<TransferRequestInfo> createTransfer({
    required String bookId,
    required String toUserId,
  }) => throw UnimplementedError();

  @override
  Future<void> declineTransfer({
    required String bookId,
    required String requestId,
  }) => throw UnimplementedError();

  @override
  Future<void> deleteBook(String bookId) async {}

  @override
  Future<void> leaveBook(String bookId) async {}

  @override
  Future<AuthSession> login({
    required String username,
    required String password,
  }) async =>
      nextLoginSession ??
      AuthSession(
        userId: 'user-$username',
        username: username,
        displayName: username,
        accessToken: 'access-$username',
        refreshToken: 'refresh-$username',
      );

  @override
  Future<void> logout(String? refreshToken) async {}

  @override
  Future<AuthSession> register({
    required String username,
    required String password,
    required String displayName,
  }) => throw UnimplementedError();

  @override
  Future<void> removeMember({
    required String bookId,
    required String targetUserId,
  }) async {}

  @override
  Future<void> revokeInvite({
    required String bookId,
    required String inviteId,
  }) async {}

  @override
  Future<RemoteSnapshot> uploadSnapshot({
    required String bookId,
    required int epoch,
    required List<int> bytes,
    required String checksumSha256,
  }) => throw UnimplementedError();
}

class _TrackingMemDbManager extends LocalDatabaseManager {
  final Map<String, AppDatabase> _books = {};
  final Map<String, RegistryDatabase> _regs = {};
  final List<String> openedBookKeys = [];
  Future<void> Function(String userId, String bookId)? onBeforeOpenBook;

  @override
  Future<AppDatabase> openBook(
    String userId,
    String bookId, {
    bool readOnly = false,
  }) async {
    final hook = onBeforeOpenBook;
    if (hook != null) {
      await hook(userId, bookId);
    }
    final key = '$userId/$bookId';
    openedBookKeys.add(key);
    return _books.putIfAbsent(key, () => AppDatabase(NativeDatabase.memory()));
  }

  @override
  Future<RegistryDatabase> openRegistry(String userId) async {
    return _regs.putIfAbsent(
      userId,
      () => RegistryDatabase(NativeDatabase.memory()),
    );
  }

  @override
  Future<void> closeBook(String userId, String bookId) async {
    // 保持内存库以支持多账本隔离回归测试。
  }

  @override
  Future<void> closeAll() async {
    for (final db in _books.values) {
      await db.close();
    }
    _books.clear();
    for (final reg in _regs.values) {
      await reg.close();
    }
    _regs.clear();
  }
}

Future<
  ({
    TreazureController controller,
    _TrackingMemDbManager manager,
    _NoopSyncApi syncApi,
    _NoopAuthApi authApi,
    Directory dir,
  })
>
_buildController({AuthSession? initialAuth}) async {
  final dir = Directory.systemTemp.createTempSync('treazure_stats_filter_');
  final storage = InMemorySessionStorage();
  await storage.save(
    SessionSnapshot(deviceId: 'dev-stats-filter', auth: initialAuth),
  );
  final tokenStore = PersistentSyncTokenStore(storage);
  final manager = _TrackingMemDbManager();
  final log = LocalStructuredLog(Directory('${dir.path}/logs'));
  final syncApi = _NoopSyncApi();
  final authApi = _NoopAuthApi();
  final engine = SyncEngine(
    api: syncApi,
    databases: LocalDatabaseProvider(manager),
    openRegistry: manager.openRegistry,
    log: log,
    deviceId: 'dev-stats-filter',
  );
  final controller = TreazureController(
    sessionStorage: storage,
    tokenStore: tokenStore,
    dbManager: manager,
    syncApi: syncApi,
    authBookApi: authApi,
    syncEngine: engine,
    log: log,
    bookFileProvider: (u, b) async => File('${dir.path}/$u-$b.sqlite'),
    previewFileProvider: (u, b) async =>
        File('${dir.path}/$u-$b-preview.sqlite'),
  );
  await controller.initialize(autoSync: false);
  return (
    controller: controller,
    manager: manager,
    syncApi: syncApi,
    authApi: authApi,
    dir: dir,
  );
}

Widget _app(Widget home) => MaterialApp(
  theme: buildTreazureMaterialTheme(TreazureTheme.light),
  home: home,
);

void _assertZeroForbiddenTerms(WidgetTester tester) {
  for (final widget in tester.widgetList<Text>(find.byType(Text))) {
    final value = widget.data ?? widget.textSpan?.toPlainText() ?? '';
    if (value.isEmpty) continue;
    expect(
      containsForbiddenTechnicalTerm(value),
      isFalse,
      reason: '发现违禁技术术语：$value',
    );
  }
}

void main() {
  test('多账本聚合鉴权隔离：真实目录刷新后未初始化账本归 unavailable，未登记与已清理账本严禁打开', () async {
    final env = await _buildController(
      initialAuth: const AuthSession(
        userId: 'user-owner',
        username: 'owner',
        displayName: '账本主人',
        accessToken: 'tok-owner',
        refreshToken: 'ref-owner',
      ),
    );
    try {
      final c = env.controller;
      final book1 = await c.createBook(
        name: '家庭账本',
        currency: 'CNY',
        defaultAccountName: '招行卡',
        initialBalanceMinorUnits: 100000,
        autoSync: false,
      );
      final acc1 = c.activeAccounts.first;
      final cat1 = c.topCategoriesForTxType(CategoryTxType.expense).first;
      await c.createTransaction(
        accountId: acc1.id,
        txType: TxType.expense,
        amount: 6000,
        categoryId: cat1.id,
        occurredAtMs: DateTime.now().millisecondsSinceEpoch,
        note: '家庭买菜',
      );

      final book2 = await c.createBook(
        name: '旅行账本',
        currency: 'CNY',
        defaultAccountName: '信用卡',
        initialBalanceMinorUnits: 50000,
        autoSync: false,
      );
      final acc2 = c.activeAccounts.first;
      final cat2 = c.topCategoriesForTxType(CategoryTxType.expense).first;
      await c.createTransaction(
        accountId: acc2.id,
        txType: TxType.expense,
        amount: 4000,
        categoryId: cat2.id,
        occurredAtMs: DateTime.now().millisecondsSinceEpoch,
        note: '景区门票',
      );

      // 走真实的远端目录刷新入口，将尚未拉取快照的共享账本同步到注册表与内存 _books
      const missingBookId = 'book-uninitialized-local';
      env.syncApi.remoteBooks = [
        RemoteBook(
          bookId: book1,
          name: '家庭账本',
          currency: 'CNY',
          role: BookRole.owner,
          membershipStatus: MembershipStatus.active,
          memberCount: 1,
          epoch: 1,
        ),
        RemoteBook(
          bookId: book2,
          name: '旅行账本',
          currency: 'CNY',
          role: BookRole.owner,
          membershipStatus: MembershipStatus.active,
          memberCount: 1,
          epoch: 1,
        ),
        const RemoteBook(
          bookId: missingBookId,
          name: '未下载账本',
          currency: 'CNY',
          role: BookRole.editor,
          membershipStatus: MembershipStatus.active,
          memberCount: 2,
          epoch: 1,
        ),
      ];
      await c.refreshRemoteBooksAndSync();
      await c.switchBook(book1);

      env.manager.openedBookKeys.clear();
      const unauthorizedBookId = 'other-user-secret-book';
      final snapshot = await c.loadMultiBookFilterData({
        book1,
        book2,
        missingBookId,
        unauthorizedBookId,
      });

      expect(snapshot.rejectedBookIds, [unauthorizedBookId]);
      expect(
        env.manager.openedBookKeys.any((k) => k.contains(unauthorizedBookId)),
        isFalse,
      );
      expect(snapshot.unavailableBookIds, [missingBookId]);
      expect(
        snapshot.authorizedBookIds,
        containsAll([book1, book2, missingBookId]),
      );
      expect(snapshot.transactions.length, 2);
      expect(
        snapshot.transactions.fold<int>(
          0,
          (sum, e) => sum + e.netExpenseAmount,
        ),
        10000,
      );

      // 删除本地只读副本后，该账本从目录移除，后续请求必须拒绝且不再打开
      await c.switchBook(book2);
      await c.deleteCurrentBook();
      await c.deleteReadOnlyLocalCopy(book2);
      env.manager.openedBookKeys.clear();
      final afterDelete = await c.loadMultiBookFilterData({book1, book2});
      expect(afterDelete.rejectedBookIds, [book2]);
      expect(env.manager.openedBookKeys.any((k) => k.contains(book2)), isFalse);
    } finally {
      env.controller.dispose();
      await env.manager.closeAll();
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    }
  });

  test('跨账本查询 await 期间退出/切换用户工作区：立即中止且不泄露旧会话数据', () async {
    final env = await _buildController(
      initialAuth: const AuthSession(
        userId: 'user-a',
        username: 'alice',
        displayName: 'Alice',
        accessToken: 'tok-a',
        refreshToken: 'ref-a',
      ),
    );
    try {
      final c = env.controller;
      final book1 = await c.createBook(
        name: 'A账本1',
        currency: 'CNY',
        defaultAccountName: 'A卡1',
        autoSync: false,
      );
      final acc1 = c.activeAccounts.first;
      final cat1 = c.topCategoriesForTxType(CategoryTxType.expense).first;
      await c.createTransaction(
        accountId: acc1.id,
        txType: TxType.expense,
        amount: 6000,
        categoryId: cat1.id,
        occurredAtMs: DateTime.now().millisecondsSinceEpoch,
        note: 'A私密消费1',
      );

      final book2 = await c.createBook(
        name: 'A账本2',
        currency: 'CNY',
        defaultAccountName: 'A卡2',
        autoSync: false,
      );
      final acc2 = c.activeAccounts.first;
      final cat2 = c.topCategoriesForTxType(CategoryTxType.expense).first;
      await c.createTransaction(
        accountId: acc2.id,
        txType: TxType.expense,
        amount: 4000,
        categoryId: cat2.id,
        occurredAtMs: DateTime.now().millisecondsSinceEpoch,
        note: 'A私密消费2',
      );

      final book3 = await c.createBook(
        name: 'A账本3',
        currency: 'CNY',
        defaultAccountName: 'A卡3',
        autoSync: false,
      );
      await c.switchBook(book1);

      final reachedBook2 = Completer<void>();
      final releaseBook2 = Completer<void>();
      env.manager.onBeforeOpenBook = (userId, bookId) async {
        if (bookId == book2 && !reachedBook2.isCompleted) {
          reachedBook2.complete();
          await releaseBook2.future;
        }
      };

      final inFlight = c.loadMultiBookFilterData({book1, book2, book3});
      await reachedBook2.future;

      // 在跨账本查询挂起期间退出登录切换到游客工作区
      await c.logout();
      env.manager.openedBookKeys.clear();
      releaseBook2.complete();

      final staleResult = await inFlight;
      expect(staleResult.abortedBySessionChange, isTrue);
      expect(staleResult.transactions, isEmpty);
      expect(staleResult.accounts, isEmpty);
      expect(staleResult.actors, isEmpty);
      expect(staleResult.authorizedBookIds, isEmpty);
      expect(env.manager.openedBookKeys.any((k) => k.contains(book3)), isFalse);
      expect(
        env.manager.openedBookKeys.any(
          (k) => k.startsWith('$kGuestUserId/$book2'),
        ),
        isFalse,
      );
    } finally {
      env.controller.dispose();
      await env.manager.closeAll();
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    }
  });

  testWidgets('统计页跨年日期范围完整展示起止年份，右漏斗等高无文字，贴底抽屉无时间且需查看结果才应用', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildController());
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    final now = DateTime.now();
    final prevYear = now.year - 1;
    late String book1;
    late String book2;
    late String acc1Id;
    late String acc2Id;

    await tester.runAsync(() async {
      book1 = await env.controller.createBook(
        name: '日常手账',
        currency: 'CNY',
        defaultAccountName: '微信钱包',
        initialBalanceMinorUnits: 100000,
        autoSync: false,
      );
      acc1Id = env.controller.activeAccounts.first.id;
      final cat1 = env.controller
          .topCategoriesForTxType(CategoryTxType.expense)
          .first;

      // 当月支出：¥ 50.00（成员：本地游客；置于 10 日避免与 1 月 5 日跨年区间重叠）
      await env.controller.createTransaction(
        accountId: acc1Id,
        txType: TxType.expense,
        amount: 5000,
        categoryId: cat1.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          10,
          10,
          0,
        ).millisecondsSinceEpoch,
        note: '本月咖啡',
      );
      // 跨年区间内支出（去年 12 月 20 日）：¥ 80.00
      await env.controller.createTransaction(
        accountId: acc1Id,
        txType: TxType.expense,
        amount: 8000,
        categoryId: cat1.id,
        occurredAtMs: DateTime(prevYear, 12, 20, 12, 0).millisecondsSinceEpoch,
        note: '跨年礼盒',
      );
      // 跨年区间内支出（今年 1 月 5 日）：¥ 40.00
      await env.controller.createTransaction(
        accountId: acc1Id,
        txType: TxType.expense,
        amount: 4000,
        categoryId: cat1.id,
        occurredAtMs: DateTime(now.year, 1, 5, 12, 0).millisecondsSinceEpoch,
        note: '新年书本',
      );

      // 第二本账本（含不同成员记录）
      book2 = await env.controller.createBook(
        name: '家庭共享',
        currency: 'CNY',
        defaultAccountName: '家庭卡',
        initialBalanceMinorUnits: 200000,
        autoSync: false,
      );
      acc2Id = env.controller.activeAccounts.first.id;
      final cat2 = env.controller
          .topCategoriesForTxType(CategoryTxType.expense)
          .first;
      final tx2Id = await env.controller.createTransaction(
        accountId: acc2Id,
        txType: TxType.expense,
        amount: 7000,
        categoryId: cat2.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          11,
          10,
          0,
        ).millisecondsSinceEpoch,
        note: '家庭采购',
      );
      // 模拟共享成员「小白」记账
      final db2 = await env.manager.openBook(
        env.controller.currentUserId,
        book2,
      );
      await (db2.update(db2.transactions)..where((t) => t.id.equals(tx2Id)))
          .write(const TransactionsCompanion(createdByName: Value('小白')));

      // 切回 book1 作为当前活跃账本
      await env.controller.switchBook(book1);
    });

    await tester.pumpWidget(_app(StatsPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 250));

    // 1. 默认本月 + 左右按钮等高 + 右按钮仅漏斗图标无文字
    final dateBtnFinder = find.byKey(const Key('stats_date_filter_button'));
    final filterBtnFinder = find.byKey(const Key('stats_filter_drawer_button'));
    expect(dateBtnFinder, findsOneWidget);
    expect(filterBtnFinder, findsOneWidget);
    expect(find.text('${now.year}年${now.month}月'), findsOneWidget);

    final dateRect = tester.getRect(dateBtnFinder);
    final filterRect = tester.getRect(filterBtnFinder);
    expect(filterRect.height, dateRect.height);
    expect(
      find.descendant(of: filterBtnFinder, matching: find.byType(Text)),
      findsNothing,
    );
    expect(
      find.descendant(
        of: filterBtnFinder,
        matching: find.byIcon(Icons.filter_alt_outlined),
      ),
      findsOneWidget,
    );

    // 2. 打开右抽屉：贴底、无时间项、按内容收缩（不撑满全屏留大块空白）
    await tester.tap(filterBtnFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final sheetFinder = find.byKey(const Key('treazure_filter_drawer_sheet'));
    expect(sheetFinder, findsOneWidget);
    final sheetRect = tester.getRect(sheetFinder);
    expect(sheetRect.top, greaterThan(40.0));
    expect(sheetRect.bottom, closeTo(869.0, 1.0));
    expect(sheetRect.height, lessThan(460.0));
    expect(find.text('筛选账单'), findsOneWidget);
    expect(find.text('筛选条件'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('filter_row_types')),
        matching: find.text('账单类型'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('filter_row_time')), findsNothing);
    expect(find.text('时间'), findsNothing);
    _assertZeroForbiddenTerms(tester);

    // 3. 多选记账本 -> 点「确认」后汇总显示「已选 2 项」；但点真正的抽屉外侧遮罩不点「查看结果」则关闭且页面不变
    await tester.tap(find.byKey(const Key('filter_row_books')));
    await tester.pump();
    await tester.tap(find.byKey(Key('filter_opt_book_$book2')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('filter_section_confirm_button')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump();

    expect(
      find.descendant(
        of: find.byKey(const Key('filter_row_books')),
        matching: find.text('已选 2 项'),
      ),
      findsOneWidget,
    );

    // 重新测量抽屉实际顶部坐标，点击抽屉外侧真实遮罩：抽屉关闭且不应用（仍为 book1 单账本本月 ¥ 50.00）
    final dismissSheetRect = tester.getRect(sheetFinder);
    expect(dismissSheetRect.top, greaterThan(40.0));
    await tester.tapAt(
      Offset(dismissSheetRect.center.dx, dismissSheetRect.top / 2),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(sheetFinder, findsNothing);
    expect(
      find.byWidgetPredicate(
        (w) => w is MoneyText && w.minorUnits == 5000 && w.currency == 'CNY',
      ),
      findsWidgets,
    );

    // 4. 再次打开抽屉：多选两本账本 + 勾选成员「小白」+ 账户，确认后点「查看结果」才生效
    await tester.tap(filterBtnFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const Key('filter_row_books')));
    await tester.pump();
    await tester.tap(find.byKey(Key('filter_opt_book_$book2')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('filter_section_confirm_button')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pump();

    // 多选账户（两本账本的账户均已加载）
    await tester.tap(find.byKey(const Key('filter_row_accounts')));
    await tester.pump();
    await tester.tap(find.byKey(Key('filter_opt_account_$acc1Id')));
    await tester.tap(find.byKey(Key('filter_opt_account_$acc2Id')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('filter_section_confirm_button')));
    await tester.pump();
    expect(
      find.descendant(
        of: find.byKey(const Key('filter_row_accounts')),
        matching: find.text('已选 2 项'),
      ),
      findsOneWidget,
    );

    // 默认账单类型为收支双选（已选 2 项）；取消勾选收入再重新勾选确认，验证多选汇总准确
    expect(
      find.descendant(
        of: find.byKey(const Key('filter_row_types')),
        matching: find.text('已选 2 项'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('filter_row_types')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('filter_opt_type_${TxType.income}')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('filter_section_confirm_button')));
    await tester.pump();
    expect(
      find.descendant(
        of: find.byKey(const Key('filter_row_types')),
        matching: find.text('已选 1 项'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('filter_row_types')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('filter_opt_type_${TxType.income}')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('filter_section_confirm_button')));
    await tester.pump();
    expect(
      find.descendant(
        of: find.byKey(const Key('filter_row_types')),
        matching: find.text('已选 2 项'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('filter_row_actors')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('filter_opt_actor_本地游客')));
    await tester.tap(find.byKey(const Key('filter_opt_actor_小白')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('filter_section_confirm_button')));
    await tester.pump();
    expect(
      find.descendant(
        of: find.byKey(const Key('filter_row_actors')),
        matching: find.text('已选 2 项'),
      ),
      findsOneWidget,
    );

    // 点击「查看结果」应用多账本聚合：50.00 + 70.00 = 120.00（12000 分）
    await tester.tap(find.byKey(const Key('filter_drawer_apply_button')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      find.byWidgetPredicate(
        (w) => w is MoneyText && w.minorUnits == 12000 && w.currency == 'CNY',
      ),
      findsWidgets,
    );

    // 5. 跨年日历起止范围选择：prevYear-12-20 至 now.year-1-5，摘要完整显示两端年份
    await tester.tap(dateBtnFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byKey(const Key('stats_date_mode_sheet')), findsOneWidget);
    await tester.tap(find.byKey(const Key('stats_date_mode_custom')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // 在日历弹窗内翻到 prevYear 年 12 月点 20 日，再翻到 now.year 年 1 月点 5 日
    await tester.tap(find.byKey(const Key('treazure_date_prev_year')));
    await tester.pump();
    while (find.text('$prevYear年12月').evaluate().isEmpty) {
      await tester.tap(find.byKey(const Key('treazure_date_next_month')));
      await tester.pump();
    }
    await tester.tap(find.byKey(Key('treazure_date_day_${prevYear}_12_20')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('treazure_date_next_month')));
    await tester.pump();
    expect(find.text('${now.year}年1月'), findsOneWidget);
    await tester.tap(find.byKey(Key('treazure_date_day_${now.year}_1_5')));
    await tester.pump();

    expect(
      find.text('已选区间：$prevYear年12月20日  →  ${now.year}年1月5日'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('treazure_date_confirm_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // 左日期按钮完整显示起止年份，且汇总 80.00 + 40.00 = 120.00（12000 分）
    expect(find.text('$prevYear年12月20日 - ${now.year}年1月5日'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is MoneyText && w.minorUnits == 12000 && w.currency == 'CNY',
      ),
      findsWidgets,
    );

    // 重新打开已应用的跨年区间，不能同时选中「按月」和「日期范围」。
    bool activeMode(String key) {
      final finder = find.descendant(
        of: find.byKey(Key(key)),
        matching: find.byType(Container),
      );
      return (tester.widget<Container>(finder.first).decoration
                  as BoxDecoration)
              .color ==
          TreazureTheme.light.mint;
    }

    await tester.tap(dateBtnFinder);
    await tester.pumpAndSettle();
    expect(activeMode('stats_date_mode_custom'), isTrue);
    expect(activeMode('stats_date_mode_month'), isFalse);
    expect(activeMode('stats_date_mode_year'), isFalse);
    expect(find.byKey(const Key('stats_date_current_range')), findsOneWidget);
    expect(find.byKey(const Key('stats_date_prev_year')), findsNothing);
    // 修改尚未确认，返回不应改掉正在汇总的自定义期间。
    await tester.tap(find.byKey(const Key('stats_date_mode_year')));
    await tester.pumpAndSettle();
    expect(activeMode('stats_date_mode_custom'), isFalse);
    expect(activeMode('stats_date_mode_year'), isTrue);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('$prevYear年12月20日 - ${now.year}年1月5日'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('明细搜索页共用筛选抽屉且保留自己的时间项（支持抽屉内时间与多账本筛选）', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildController());
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    final now = DateTime.now();
    late String book1;
    late String book2;

    await tester.runAsync(() async {
      book1 = await env.controller.createBook(
        name: '明细账本A',
        currency: 'CNY',
        defaultAccountName: '卡A',
        autoSync: false,
      );
      final acc1 = env.controller.activeAccounts.first;
      final cat1 = env.controller
          .topCategoriesForTxType(CategoryTxType.expense)
          .first;
      await env.controller.createTransaction(
        accountId: acc1.id,
        txType: TxType.expense,
        amount: 3000,
        categoryId: cat1.id,
        occurredAtMs: now.millisecondsSinceEpoch,
        note: '账本A午餐',
      );

      book2 = await env.controller.createBook(
        name: '明细账本B',
        currency: 'CNY',
        defaultAccountName: '卡B',
        autoSync: false,
      );
      final acc2 = env.controller.activeAccounts.first;
      final cat2 = env.controller
          .topCategoriesForTxType(CategoryTxType.expense)
          .first;
      await env.controller.createTransaction(
        accountId: acc2.id,
        txType: TxType.expense,
        amount: 4500,
        categoryId: cat2.id,
        occurredAtMs: now.millisecondsSinceEpoch,
        note: '账本B晚餐',
      );
      await env.controller.switchBook(book1);
    });

    await tester.pumpWidget(_app(SearchFilterPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 250));

    // 明细搜索页原有时间胶囊保留
    expect(find.byKey(const Key('search_time_filter_pill')), findsOneWidget);
    expect(find.text('账本A午餐'), findsOneWidget);
    expect(find.text('账本B晚餐'), findsNothing);

    // 打开共用筛选抽屉：包含「时间」项
    await tester.tap(find.byKey(const Key('search_filter_drawer_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      find.byKey(const Key('treazure_filter_drawer_sheet')),
      findsOneWidget,
    );
    expect(find.text('筛选账单'), findsOneWidget);
    expect(find.text('筛选条件'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('filter_row_types')),
        matching: find.text('账单类型'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('filter_row_time')), findsOneWidget);
    expect(find.text('时间'), findsOneWidget);

    // 抽屉内选择「本月」+ 勾选第二本账本 -> 确认 -> 查看结果
    await tester.tap(find.byKey(const Key('filter_row_time')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('filter_opt_time_thisMonth')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('filter_section_confirm_button')));
    await tester.pump();

    await tester.tap(find.byKey(const Key('filter_row_books')));
    await tester.pump();
    await tester.tap(find.byKey(Key('filter_opt_book_$book2')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('filter_section_confirm_button')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pump();

    await tester.tap(find.byKey(const Key('filter_drawer_apply_button')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('本月 ▾'), findsOneWidget);
    expect(find.text('账本A午餐'), findsOneWidget);
    expect(find.text('账本B晚餐'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('统计页跨账本查询 await 期间切换工作区：旧会话结果不回写到新工作区 UI', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildController());
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    final now = DateTime.now();
    late String userBook1;
    late String userBook2;

    await tester.runAsync(() async {
      // 先在游客工作区建立一笔 ¥ 12.00（1200 分）作为切换后的新工作区基线
      await env.controller.createBook(
        name: '游客账本',
        currency: 'CNY',
        defaultAccountName: '游客钱包',
        autoSync: false,
      );
      final guestAcc = env.controller.activeAccounts.first;
      final guestCat = env.controller
          .topCategoriesForTxType(CategoryTxType.expense)
          .first;
      await env.controller.createTransaction(
        accountId: guestAcc.id,
        txType: TxType.expense,
        amount: 1200,
        categoryId: guestCat.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          8,
          10,
          0,
        ).millisecondsSinceEpoch,
        note: '游客早点',
      );

      // 登录用户 A（不认领游客账本），建立两本独立账本（¥ 50.00 + ¥ 70.00）
      env.authApi.nextLoginSession = const AuthSession(
        userId: 'user-a',
        username: 'alice',
        displayName: 'Alice',
        accessToken: 'tok-a',
        refreshToken: 'ref-a',
      );
      await env.controller.loginAccount(
        username: 'alice',
        password: 'pw',
        claimGuestBooks: false,
      );

      userBook1 = await env.controller.createBook(
        name: 'A主账本',
        currency: 'CNY',
        defaultAccountName: 'A卡1',
        autoSync: false,
      );
      final acc1 = env.controller.activeAccounts.first;
      final cat1 = env.controller
          .topCategoriesForTxType(CategoryTxType.expense)
          .first;
      await env.controller.createTransaction(
        accountId: acc1.id,
        txType: TxType.expense,
        amount: 5000,
        categoryId: cat1.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          9,
          10,
          0,
        ).millisecondsSinceEpoch,
        note: 'A私密午餐',
      );

      userBook2 = await env.controller.createBook(
        name: 'A副账本',
        currency: 'CNY',
        defaultAccountName: 'A卡2',
        autoSync: false,
      );
      final acc2 = env.controller.activeAccounts.first;
      final cat2 = env.controller
          .topCategoriesForTxType(CategoryTxType.expense)
          .first;
      await env.controller.createTransaction(
        accountId: acc2.id,
        txType: TxType.expense,
        amount: 7000,
        categoryId: cat2.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          10,
          10,
          0,
        ).millisecondsSinceEpoch,
        note: 'A私密晚餐',
      );
      await env.controller.switchBook(userBook1);
    });

    await tester.pumpWidget(_app(StatsPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      find.byWidgetPredicate(
        (w) => w is MoneyText && w.minorUnits == 5000 && w.currency == 'CNY',
      ),
      findsWidgets,
    );

    // 在抽屉里多选 userBook2 并确认，再拦截查看结果触发的跨账本查询
    await tester.tap(find.byKey(const Key('stats_filter_drawer_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('filter_row_books')));
    await tester.pump();
    await tester.tap(find.byKey(Key('filter_opt_book_$userBook2')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('filter_section_confirm_button')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pump();

    final reachedBook2 = Completer<void>();
    final releaseBook2 = Completer<void>();
    env.manager.onBeforeOpenBook = (userId, bookId) async {
      if (userId == 'user-a' &&
          bookId == userBook2 &&
          !reachedBook2.isCompleted) {
        reachedBook2.complete();
        await releaseBook2.future;
      }
    };

    await tester.tap(find.byKey(const Key('filter_drawer_apply_button')));
    await tester.pump();
    await tester.runAsync(() => reachedBook2.future);

    // 在跨账本聚合查询挂起期间退出登录，切回游客工作区（¥ 12.00）
    await tester.runAsync(() => env.controller.logout());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    // 放行旧会话挂起查询，验证绝不会把用户 A 的 ¥ 120.00 / 多账本标签回写到游客界面
    releaseBook2.complete();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(
      find.byWidgetPredicate(
        (w) => w is MoneyText && w.minorUnits == 1200 && w.currency == 'CNY',
      ),
      findsWidgets,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is MoneyText && w.minorUnits == 12000 && w.currency == 'CNY',
      ),
      findsNothing,
    );
    expect(find.text('记账本 2 项'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('共用筛选抽屉小视口（360×640）：按钮可达无溢出且外侧遮罩点击关闭不应用', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildController());
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    final now = DateTime.now();
    await tester.runAsync(() async {
      await env.controller.createBook(
        name: '小视口测试账本',
        currency: 'CNY',
        defaultAccountName: '微信钱包',
        initialBalanceMinorUnits: 100000,
        autoSync: false,
      );
      final acc = env.controller.activeAccounts.first;
      final expCat = env.controller
          .topCategoriesForTxType(CategoryTxType.expense)
          .first;
      final incCat = env.controller
          .topCategoriesForTxType(CategoryTxType.income)
          .first;
      await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 5000,
        categoryId: expCat.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          6,
          12,
          0,
        ).millisecondsSinceEpoch,
        note: '小视口支出',
      );
      await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.income,
        amount: 9000,
        categoryId: incCat.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          7,
          12,
          0,
        ).millisecondsSinceEpoch,
        note: '小视口收入',
      );
    });

    await tester.pumpWidget(_app(StatsPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 250));

    await tester.tap(find.byKey(const Key('stats_filter_drawer_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final sheetFinder = find.byKey(const Key('treazure_filter_drawer_sheet'));
    expect(sheetFinder, findsOneWidget);
    expect(find.text('筛选账单'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('filter_row_types')),
        matching: find.text('账单类型'),
      ),
      findsOneWidget,
    );

    // 主汇总页底部「重置」「查看结果」均在 640px 视口内可达且无溢出
    final resetRect = tester.getRect(
      find.byKey(const Key('filter_drawer_reset_button')),
    );
    final applyRect = tester.getRect(
      find.byKey(const Key('filter_drawer_apply_button')),
    );
    expect(resetRect.bottom, lessThanOrEqualTo(640.0));
    expect(applyRect.bottom, lessThanOrEqualTo(640.0));
    expect(tester.takeException(), isNull);

    // 进入「账单类型」子维度，校验底部「返回」「确认」同样在 640px 视口内可达
    await tester.tap(find.byKey(const Key('filter_row_types')));
    await tester.pump();
    expect(find.text('选择账单类型（可多选）'), findsOneWidget);
    expect(
      tester
          .getRect(find.byKey(const Key('filter_section_cancel_button')))
          .bottom,
      lessThanOrEqualTo(640.0),
    );
    expect(
      tester
          .getRect(find.byKey(const Key('filter_section_confirm_button')))
          .bottom,
      lessThanOrEqualTo(640.0),
    );
    // 默认收支双选（已选 2 项），取消勾选收入改为仅支出草稿（已选 1 项）
    await tester.tap(find.byKey(const Key('filter_opt_type_${TxType.income}')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('filter_section_confirm_button')));
    await tester.pump();
    expect(
      find.descendant(
        of: find.byKey(const Key('filter_row_types')),
        matching: find.text('已选 1 项'),
      ),
      findsOneWidget,
    );

    // 点击外侧真实遮罩关闭，不应用未提交的筛选草稿（收入 90.00 与支出 50.00 均保留，且无「仅支出」筛选胶囊）
    final sheetRect = tester.getRect(sheetFinder);
    expect(sheetRect.top, greaterThan(40.0));
    await tester.tapAt(Offset(sheetRect.center.dx, sheetRect.top / 2));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(sheetFinder, findsNothing);
    expect(find.text('仅支出'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (w) => w is MoneyText && w.minorUnits == 5000 && w.currency == 'CNY',
      ),
      findsWidgets,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is MoneyText && w.minorUnits == 9000 && w.currency == 'CNY',
      ),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('统计首页（node 3:151）：单行顶栏、模块顺序、左环右明细卡内切换与分类下钻', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildController());
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    final now = DateTime.now();
    await tester.runAsync(() async {
      await env.controller.createBook(
        name: '小黑日常',
        currency: 'CNY',
        defaultAccountName: '招商银行',
        initialBalanceMinorUnits: 200000,
        autoSync: false,
      );
      final acc = env.controller.activeAccounts.first;
      final expCats = env.controller.topCategoriesForTxType(
        CategoryTxType.expense,
      );
      final incCats = env.controller.topCategoriesForTxType(
        CategoryTxType.income,
      );
      await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.income,
        amount: 50000,
        categoryId: incCats.first.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          3,
          9,
          0,
        ).millisecondsSinceEpoch,
        note: '兼职收入',
      );
      await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 12000,
        categoryId: expCats.first.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          5,
          12,
          0,
        ).millisecondsSinceEpoch,
        note: '聚餐',
      );
      await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 8000,
        categoryId: expCats.length > 1 ? expCats[1].id : expCats.first.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          8,
          18,
          0,
        ).millisecondsSinceEpoch,
        note: '交通充值',
      );
    });

    await tester.pumpWidget(_app(StatsPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.takeException(), isNull);
    _assertZeroForbiddenTerms(tester);

    // 1. 单行顶栏：返回 + 日期胶囊 + 等高纯漏斗按钮（无第二排重复月/年按钮）
    final backRect = tester.getRect(find.byKey(const Key('stats_back_button')));
    final dateRect = tester.getRect(
      find.byKey(const Key('stats_date_filter_button')),
    );
    final filterRect = tester.getRect(
      find.byKey(const Key('stats_filter_drawer_button')),
    );
    expect(backRect.height, dateRect.height);
    expect(filterRect.height, dateRect.height);
    expect(backRect.top, closeTo(dateRect.top, 1.0));
    expect(filterRect.top, closeTo(dateRect.top, 1.0));
    expect(backRect.right, lessThan(dateRect.left));
    expect(dateRect.right, lessThan(filterRect.left));
    expect(find.text('月'), findsNothing);
    expect(find.text('年'), findsNothing);

    // 2. 垂直模块顺序：顶栏 → 紧凑结余卡 → 分类构成（左环右明细 + 卡内切换）→ 每日收支趋势 → 分类排行
    final topBarRect = tester.getRect(find.byKey(const Key('stats_top_bar')));
    final balanceRect = tester.getRect(
      find.byKey(const Key('stats_balance_card')),
    );
    final breakdownRect = tester.getRect(
      find.byKey(const Key('stats_category_breakdown_card')),
    );
    final trendRect = tester.getRect(find.byKey(const Key('stats_trend_card')));
    expect(topBarRect.bottom, lessThan(balanceRect.top));
    expect(balanceRect.bottom, lessThan(breakdownRect.top));
    expect(breakdownRect.bottom, lessThan(trendRect.top));

    // 分类构成卡内：左环图、右明细，支出/收入切换位于卡内
    final donutRect = tester.getRect(
      find.byKey(const Key('stats_donut_chart')),
    );
    final legendRect = tester.getRect(
      find.byKey(const Key('stats_breakdown_legend')),
    );
    final toggleRect = tester.getRect(
      find.byKey(const Key('stats_breakdown_type_toggle')),
    );
    expect(donutRect.right, lessThan(legendRect.left));
    expect(toggleRect.top, greaterThanOrEqualTo(breakdownRect.top));
    expect(toggleRect.bottom, lessThanOrEqualTo(breakdownRect.bottom));

    // 紧凑结余卡数据：收入 500.00、净支出 200.00、结余 +300.00、占比 40%
    expect(find.text('小黑日常'), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('stats_expense_ratio_label')))
          .data,
      '40%',
    );

    // 滚动验证分类排行位于趋势卡下方，并可点击子类下钻到 SearchFilterPage
    await tester.scrollUntilVisible(
      find.byKey(const Key('stats_category_ranking_card')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    final trendAfterScroll = tester.getRect(
      find.byKey(const Key('stats_trend_card')),
    );
    final rankingRect = tester.getRect(
      find.byKey(const Key('stats_category_ranking_card')),
    );
    expect(trendAfterScroll.bottom, lessThan(rankingRect.top));

    // 排行初始折叠，展开首行后点击子类下钻明细筛选。
    expect(find.textContaining('¥ 120.00'), findsNothing);
    final firstRank = find.byWidgetPredicate((widget) =>
        widget.key is ValueKey<String> &&
        (widget.key as ValueKey<String>).value.startsWith('stats_rank_row_')).first;
    await tester.ensureVisible(firstRank);
    await tester.tap(firstRank);
    await tester.pumpAndSettle();
    final firstLeafChip = find
        .descendant(
          of: find.byKey(const Key('stats_category_ranking_card')),
          matching: find.textContaining('¥ 120.00'),
        )
        .last;
    await tester.ensureVisible(firstLeafChip);
    await tester.pump();
    await tester.tap(firstLeafChip);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(SearchFilterPage), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('统计首页：退款冲减净支出不计收入、无收入防除零与跨币种不混算', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildController());
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    final now = DateTime.now();
    late String cnyAccId;
    late String incCatId;
    await tester.runAsync(() async {
      await env.controller.createBook(
        name: '退款与多币种账本',
        currency: 'CNY',
        defaultAccountName: '招行储蓄',
        initialBalanceMinorUnits: 100000,
        autoSync: false,
      );
      cnyAccId = env.controller.activeAccounts.first.id;
      final usdAccId = await env.controller.createAccount(
        name: '美元账户',
        accountType: 'DEBIT',
        currency: 'USD',
        initialBalance: 50000,
      );
      final expCat = env.controller
          .topCategoriesForTxType(CategoryTxType.expense)
          .first;
      incCatId = env.controller
          .topCategoriesForTxType(CategoryTxType.income)
          .first
          .id;

      // 原支出 ¥ 120.00 + 部分退款 ¥ 40.00 -> 净支出 ¥ 80.00，且退款严禁计入收入
      final origId = await env.controller.createTransaction(
        accountId: cnyAccId,
        txType: TxType.expense,
        amount: 12000,
        categoryId: expCat.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          6,
          10,
          0,
        ).millisecondsSinceEpoch,
        note: '耳机购买',
      );
      await env.controller.createRefundTransaction(
        originalTxId: origId,
        accountId: cnyAccId,
        amount: 4000,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          7,
          10,
          0,
        ).millisecondsSinceEpoch,
        note: '价保退款',
      );
      // 不同币种 USD $50.00：不可混入 CNY 汇总
      await env.controller.createTransaction(
        accountId: usdAccId,
        txType: TxType.expense,
        amount: 5000,
        categoryId: expCat.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          8,
          10,
          0,
        ).millisecondsSinceEpoch,
        note: '美元订阅',
      );
    });

    await tester.pumpWidget(_app(StatsPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.takeException(), isNull);

    // 无收入有支出时（F07 6 态规范）：隐藏进度条、显示「本期支出 ¥ 80.00」且无除零异常；收入为 ¥ 0.00，净支出为 ¥ 80.00，结余 -¥ 80.00
    expect(
      find.descendant(
        of: find.byKey(const Key('stats_expense_ratio_row')),
        matching: find.text('本期支出 ¥ 80.00'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('stats_expense_ratio_bar')), findsNothing);
    final incomeMoney = tester.widget<MoneyText>(
      find.byKey(const Key('stats_income_amount')),
    );
    final expenseMoney = tester.widget<MoneyText>(
      find.byKey(const Key('stats_expense_amount')),
    );
    final balanceMoney = tester.widget<MoneyText>(
      find.byKey(const Key('stats_balance_amount')),
    );
    expect(incomeMoney.minorUnits, 0);
    expect(expenseMoney.minorUnits, 8000);
    expect(balanceMoney.minorUnits, -8000);
    expect(expenseMoney.currency, 'CNY');

    // 存在多币种胶囊，切换 USD 仅显示 $50.00，不与 CNY 混算
    expect(find.byKey(const Key('stats_currency_selector')), findsOneWidget);
    await tester.tap(find.byKey(const Key('stats_currency_USD')));
    await tester.pump();
    final usdExpense = tester.widget<MoneyText>(
      find.byKey(const Key('stats_expense_amount')),
    );
    expect(usdExpense.currency, 'USD');
    expect(usdExpense.minorUnits, 5000);

    // 切回 CNY 并补一笔 ¥ 200.00 真实收入：净支出 80 / 收入 200 = 40%，结余 +¥ 120.00
    await tester.tap(find.byKey(const Key('stats_currency_CNY')));
    await tester.pump();
    await tester.runAsync(() async {
      await env.controller.createTransaction(
        accountId: cnyAccId,
        txType: TxType.income,
        amount: 20000,
        categoryId: incCatId,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          9,
          10,
          0,
        ).millisecondsSinceEpoch,
        note: '设计稿费',
      );
    });
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      tester
          .widget<Text>(find.byKey(const Key('stats_expense_ratio_label')))
          .data,
      '40%',
    );
    expect(
      tester
          .widget<MoneyText>(find.byKey(const Key('stats_balance_amount')))
          .minorUnits,
      12000,
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('统计页点顶栏返回回到原账单视图而非退出 App', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildController());
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    await tester.runAsync(() async {
      await env.controller.createBook(
        name: '导航路由测试账本',
        currency: 'CNY',
        defaultAccountName: '零钱',
        autoSync: false,
      );
    });

    await tester.pumpWidget(_app(MainShellPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(LedgerHomePage), findsOneWidget);

    // 切换到统计 Tab
    await tester.tap(find.byKey(const Key('ledger_stats_button')));
    await tester.pumpAndSettle();
    expect(find.byType(StatsPage), findsOneWidget);
    expect(find.byKey(const Key('stats_back_button')), findsOneWidget);

    // 点击统计顶栏返回键：回到明细 Tab，且 MainShellPage 未被弹出/退出
    await tester.tap(find.byKey(const Key('stats_back_button')));
    await tester.pumpAndSettle();
    expect(find.byType(MainShellPage), findsOneWidget);
    expect(find.byType(LedgerHomePage), findsOneWidget);
    expect(find.byType(StatsPage), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('统计首页极窄屏（320×568）：全模块零溢出、卡内切换与分类下钻均可达', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildController());
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    final now = DateTime.now();
    await tester.runAsync(() async {
      await env.controller.createBook(
        name: '超长测试家庭共同日常消费记录账本名称',
        currency: 'CNY',
        defaultAccountName: '招商银行储蓄卡',
        initialBalanceMinorUnits: 500000,
        autoSync: false,
      );
      final acc = env.controller.activeAccounts.first;
      final expCats = env.controller.topCategoriesForTxType(
        CategoryTxType.expense,
      );
      final incCats = env.controller.topCategoriesForTxType(
        CategoryTxType.income,
      );
      await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.income,
        amount: 1234567,
        categoryId: incCats.first.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          2,
          10,
          0,
        ).millisecondsSinceEpoch,
        note: '月度薪资',
      );
      final origId = await env.controller.createTransaction(
        accountId: acc.id,
        txType: TxType.expense,
        amount: 345600,
        categoryId: expCats.first.id,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          5,
          12,
          0,
        ).millisecondsSinceEpoch,
        note: '大额支出',
      );
      await env.controller.createRefundTransaction(
        originalTxId: origId,
        accountId: acc.id,
        amount: 45600,
        occurredAtMs: DateTime(
          now.year,
          now.month,
          6,
          12,
          0,
        ).millisecondsSinceEpoch,
        note: '部分退款',
      );
    });

    await tester.pumpWidget(_app(StatsPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 250));

    // 卡内切换收入再切回支出无溢出
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('stats_breakdown_type_toggle')),
        matching: find.text('收入'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('stats_breakdown_type_toggle')),
        matching: find.text('支出'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // 滚动到趋势卡与分类排行卡并确认无溢出
    await tester.scrollUntilVisible(
      find.byKey(const Key('stats_category_ranking_card')),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    expect(find.byKey(const Key('stats_trend_card')), findsOneWidget);
    expect(
      find.byKey(const Key('stats_category_ranking_card')),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('统计页与首页全期原单净额口径：跨月退款不二次扣减退款月、sum(分类排行) == expenseTotal 且永不为负（ADR-0002）', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildController());
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    final now = DateTime.now();
    final thisMonth = DateTime(now.year, now.month, 1);
    final lastMonth = DateTime(now.year, now.month - 1, 1);
    final nextMonth = DateTime(now.year, now.month + 1, 1);
    late String accId;
    late String cat1Name;
    late String cat2Name;

    await tester.runAsync(() async {
      final c = env.controller;
      await c.createBook(
        name: '口径回归',
        currency: 'CNY',
        defaultAccountName: '钱包',
        initialBalanceMinorUnits: 1000000,
        autoSync: false,
      );
      accId = c.activeAccounts.first.id;
      final expCats = c.topCategoriesForTxType(CategoryTxType.expense);
      final catExp1 = expCats.first;
      final catExp2 = expCats.length > 1 ? expCats[1] : expCats.first;
      cat1Name = catExp1.name;
      cat2Name = catExp2.name;
      final catInc = c.topCategoriesForTxType(CategoryTxType.income).first;

      // 1) 上月支出 ¥50.00，本月 5 日到账跨月退款 ¥20.00：
      //    按 ADR-0002 扣减上月原单净额（50 -> 30），不得在本月二次扣减。
      final origLastMonth = await c.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 5000,
        categoryId: catExp1.id,
        occurredAtMs: DateTime(
          lastMonth.year,
          lastMonth.month,
          15,
          12,
        ).millisecondsSinceEpoch,
      );
      await c.createRefundTransaction(
        originalTxId: origLastMonth,
        amount: 2000,
        occurredAtMs: DateTime(
          thisMonth.year,
          thisMonth.month,
          5,
          12,
        ).millisecondsSinceEpoch,
      );

      // 2) 本月支出 ¥100 + 同月退款 ¥10 -> 净支出 ¥90.00（catExp1）。
      final e2 = await c.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 10000,
        categoryId: catExp1.id,
        occurredAtMs: DateTime(
          thisMonth.year,
          thisMonth.month,
          6,
          12,
        ).millisecondsSinceEpoch,
      );
      await c.createRefundTransaction(
        originalTxId: e2,
        amount: 1000,
        occurredAtMs: DateTime(
          thisMonth.year,
          thisMonth.month,
          7,
          12,
        ).millisecondsSinceEpoch,
      );

      // 3) 本月支出 ¥40 + 同月全额退款 ¥40 -> 净支出 ¥0.00（catExp1）。
      final e3 = await c.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 4000,
        categoryId: catExp1.id,
        occurredAtMs: DateTime(
          thisMonth.year,
          thisMonth.month,
          8,
          12,
        ).millisecondsSinceEpoch,
      );
      await c.createRefundTransaction(
        originalTxId: e3,
        amount: 4000,
        occurredAtMs: DateTime(
          thisMonth.year,
          thisMonth.month,
          9,
          12,
        ).millisecondsSinceEpoch,
      );

      // 4) 本月支出 ¥60 + 下月跨月部分退款 ¥15 -> 本月原单净支出 ¥45.00（catExp2）。
      final e4 = await c.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 6000,
        categoryId: catExp2.id,
        occurredAtMs: DateTime(
          thisMonth.year,
          thisMonth.month,
          11,
          12,
        ).millisecondsSinceEpoch,
      );
      await c.createRefundTransaction(
        originalTxId: e4,
        amount: 1500,
        occurredAtMs: DateTime(
          nextMonth.year,
          nextMonth.month,
          3,
          12,
        ).millisecondsSinceEpoch,
      );

      // 5) 本月支出 ¥30 + 下月跨月全额退款 ¥30 -> 本月原单净支出 ¥0.00（catExp2）。
      final e5 = await c.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 3000,
        categoryId: catExp2.id,
        occurredAtMs: DateTime(
          thisMonth.year,
          thisMonth.month,
          12,
          12,
        ).millisecondsSinceEpoch,
      );
      await c.createRefundTransaction(
        originalTxId: e5,
        amount: 3000,
        occurredAtMs: DateTime(
          nextMonth.year,
          nextMonth.month,
          4,
          12,
        ).millisecondsSinceEpoch,
      );

      // 本月收入 ¥200.00。
      await c.createTransaction(
        accountId: accId,
        txType: TxType.income,
        amount: 20000,
        categoryId: catInc.id,
        occurredAtMs: DateTime(
          thisMonth.year,
          thisMonth.month,
          10,
          12,
        ).millisecondsSinceEpoch,
      );
    });

    // 统计页本月：净支出 = 9000 + 0 + 4500 + 0 = 13500、收入 20000、结余 6500。
    await tester.pumpWidget(_app(StatsPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 250));

    final expenseTotal = tester
        .widget<MoneyText>(find.byKey(const Key('stats_expense_amount')))
        .minorUnits;
    expect(expenseTotal, 13500);
    expect(expenseTotal, greaterThanOrEqualTo(0));
    expect(
      tester
          .widget<MoneyText>(find.byKey(const Key('stats_income_amount')))
          .minorUnits,
      20000,
    );
    expect(
      tester
          .widget<MoneyText>(find.byKey(const Key('stats_balance_amount')))
          .minorUnits,
      6500,
    );

    // 环图中心总支出 == expenseTotal。
    final donutMoney = tester.widget<MoneyText>(
      find.descendant(
        of: find.byKey(const Key('stats_donut_chart')),
        matching: find.byType(MoneyText),
      ),
    );
    expect(donutMoney.minorUnits, expenseTotal);

    // 滚动到分类排行卡：sum(分类排行) == expenseTotal 恒成立。
    final rankingCard = find.byKey(const Key('stats_category_ranking_card'));
    await tester.scrollUntilVisible(
      rankingCard,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    final rankAmounts = tester
        .widgetList<MoneyText>(
          find.descendant(of: rankingCard, matching: find.byType(MoneyText)),
        )
        .map((m) => m.minorUnits)
        .toList();
    expect(rankAmounts, isNotEmpty);
    final rankSum = rankAmounts.fold<int>(0, (sum, amt) => sum + amt);
    expect(rankSum, expenseTotal);
    if (cat1Name != cat2Name) {
      expect(
        tester
            .widget<MoneyText>(
              find.descendant(
                of: find.byKey(Key('stats_rank_row_$cat1Name')),
                matching: find.byType(MoneyText),
              ),
            )
            .minorUnits,
        9000,
      );
      expect(
        tester
            .widget<MoneyText>(
              find.descendant(
                of: find.byKey(Key('stats_rank_row_$cat2Name')),
                matching: find.byType(MoneyText),
              ),
            )
            .minorUnits,
        4500,
      );
    }

    // 首页 Hero 卡同口径：本月结余 ¥65.00，与统计页严格一致。
    await tester.pumpWidget(_app(MainShellPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester
          .widget<MoneyText>(find.byKey(const Key('ledger_balance_amount')))
          .minorUnits,
      6500,
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('纯跨月退款到账月：退款月支出恒为 ¥0.00 永不为负，sum(分类排行) == expenseTotal == 0（ADR-0002）', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildController());
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    final now = DateTime.now();
    final thisMonth = DateTime(now.year, now.month, 1);
    final lastMonth = DateTime(now.year, now.month - 1, 1);

    await tester.runAsync(() async {
      final c = env.controller;
      await c.createBook(
        name: '纯跨月退款月',
        currency: 'CNY',
        defaultAccountName: '钱包',
        initialBalanceMinorUnits: 100000,
        autoSync: false,
      );
      final accId = c.activeAccounts.first.id;
      final catExp = c.topCategoriesForTxType(CategoryTxType.expense).first;

      // 上月支出 ¥50.00，本月全额跨月退款 ¥50.00，本月无任何支出。
      final orig = await c.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 5000,
        categoryId: catExp.id,
        occurredAtMs: DateTime(
          lastMonth.year,
          lastMonth.month,
          20,
          12,
        ).millisecondsSinceEpoch,
      );
      await c.createRefundTransaction(
        originalTxId: orig,
        amount: 5000,
        occurredAtMs: DateTime(
          thisMonth.year,
          thisMonth.month,
          5,
          12,
        ).millisecondsSinceEpoch,
      );
    });

    await tester.pumpWidget(_app(StatsPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 250));

    final expenseTotal = tester
        .widget<MoneyText>(find.byKey(const Key('stats_expense_amount')))
        .minorUnits;
    expect(expenseTotal, 0);
    expect(
      tester
          .widget<MoneyText>(find.byKey(const Key('stats_income_amount')))
          .minorUnits,
      0,
    );
    expect(
      tester
          .widget<MoneyText>(find.byKey(const Key('stats_balance_amount')))
          .minorUnits,
      0,
    );

    final rankingCard = find.byKey(const Key('stats_category_ranking_card'));
    await tester.scrollUntilVisible(
      rankingCard,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    final rankSum = tester
        .widgetList<MoneyText>(
          find.descendant(of: rankingCard, matching: find.byType(MoneyText)),
        )
        .fold<int>(0, (sum, m) => sum + m.minorUnits);
    expect(rankSum, expenseTotal);

    // 首页本月净支出与结余同样为 0，绝不为负。
    await tester.pumpWidget(_app(MainShellPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester
          .widget<MoneyText>(find.byKey(const Key('ledger_balance_amount')))
          .minorUnits,
      0,
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
