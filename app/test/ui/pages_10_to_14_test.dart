import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:treazure/app/treazure_controller.dart';
import 'package:treazure/core/logging/structured_log.dart';
import 'package:treazure/data/local/app_database.dart';
import 'package:treazure/data/local/connection/connection_manager.dart';
import 'package:treazure/data/local/registry_database.dart';
import 'package:treazure/data/local/session_storage.dart';
import 'package:treazure/data/sync/sync_engine.dart';
import 'package:treazure/domain/sync/auth_models.dart';
import 'package:treazure/domain/sync/sync_api.dart';
import 'package:treazure/domain/sync/sync_models.dart';
import 'package:treazure/ui/pages/account_editor_page.dart';
import 'package:treazure/ui/pages/book_members_page.dart';
import 'package:treazure/ui/pages/books_management_page.dart';
import 'package:treazure/ui/pages/categories_page.dart';
import 'package:treazure/ui/pages/sync_center_page.dart';
import 'package:treazure/ui/theme/treazure_theme.dart';

class _NoopSyncApi implements SyncApi {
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
  Future<List<RemoteBook>> listBooks() async => const [];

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
  }) => throw UnimplementedError();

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
  }) => throw UnimplementedError();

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

class _InMemDbManager extends LocalDatabaseManager {
  final Map<String, AppDatabase> _books = {};
  final Map<String, RegistryDatabase> _regs = {};

  @override
  Future<AppDatabase> openBook(
    String userId,
    String bookId, {
    bool readOnly = false,
  }) async {
    return _books.putIfAbsent(
      '$userId/$bookId',
      () => AppDatabase(NativeDatabase.memory()),
    );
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
    final db = _books.remove('$userId/$bookId');
    await db?.close();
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

Future<({TreazureController controller, _InMemDbManager manager, Directory dir})>
_createTestController(WidgetTester tester) async {
  final dir = Directory.systemTemp.createTempSync('treazure_p10_14_');
  final storage = InMemorySessionStorage();
  final tokenStore = PersistentSyncTokenStore(storage);
  final manager = _InMemDbManager();
  final log = LocalStructuredLog(Directory('${dir.path}/logs'));
  final engine = SyncEngine(
    api: _NoopSyncApi(),
    databases: LocalDatabaseProvider(manager),
    openRegistry: manager.openRegistry,
    log: log,
    deviceId: 'dev-p10-14',
  );
  final controller = TreazureController(
    sessionStorage: storage,
    tokenStore: tokenStore,
    dbManager: manager,
    syncApi: _NoopSyncApi(),
    authBookApi: _NoopAuthApi(),
    syncEngine: engine,
    log: log,
    bookFileProvider: (u, b) async => File('${dir.path}/$u-$b.sqlite'),
    previewFileProvider: (u, b) async =>
        File('${dir.path}/$u-$b-preview.sqlite'),
  );
  await tester.runAsync(() async {
    await controller.initialize(autoSync: false);
    if (controller.books.isEmpty) {
      await controller.createBook(
        name: '小黑手账',
        currency: 'CNY',
        defaultAccountName: '微信钱包',
        initialBalanceMinorUnits: 200000,
        autoSync: false,
      );
    }
  });
  return (controller: controller, manager: manager, dir: dir);
}

Widget _wrapPage(Widget child) {
  return MaterialApp(
    theme: buildTreazureMaterialTheme(TreazureTheme.light),
    home: child,
  );
}

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  int maxRounds = 30,
}) async {
  for (var i = 0; i < maxRounds; i++) {
    await tester.pump(const Duration(milliseconds: 40));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 40));
    if (condition()) break;
  }
  await tester.pump(const Duration(milliseconds: 200));
}

void main() {
  testWidgets('10 多账本管理：展示当前账本 Hero 并支持真实新建与账本隔离', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final env = await _createTestController(tester);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });
    });

    await tester.pumpWidget(
      _wrapPage(BooksManagementPage(controller: env.controller)),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('多账本管理'), findsOneWidget);
    expect(find.text('小黑手账'), findsWidgets);
    expect(find.byKey(const Key('books_create_button')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('books_create_button')));
    await tester.tap(find.byKey(const Key('books_create_button')));
    // 新建账本已改为贴底抽屉：先建首帧再推进入场动画，避免抽屉停在屏幕外。
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.enterText(
      find.byKey(const Key('create_book_name_field')),
      '旅行日记',
    );
    await tester.pump();
    await tester.ensureVisible(
      find.byKey(const Key('create_book_confirm_button')),
    );
    await tester.tap(find.byKey(const Key('create_book_confirm_button')));
    await _pumpUntil(
      tester,
      () => env.controller.books.length == 2 && !env.controller.busy,
    );

    expect(env.controller.books.length, 2);
    expect(env.controller.currentBook?.name, '旅行日记');
  });

  testWidgets('11 成员与共享：游客态不默认放行所有者邀请操作', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final env = await _createTestController(tester);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });
    });

    await tester.pumpWidget(
      _wrapPage(BookMembersPage(controller: env.controller)),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('成员与共享'), findsOneWidget);
    expect(find.text('一次性邀请码'), findsOneWidget);
    expect(find.text('登录后即可生成共享邀请码'), findsOneWidget);
    expect(find.text('成员权限'), findsOneWidget);
  });

  testWidgets('12 编辑账户与余额校准：整数期初余额实时计算并持久化', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final env = await _createTestController(tester);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });
    });

    await tester.pumpWidget(
      _wrapPage(AccountEditorPage(controller: env.controller)),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('新建账户'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('account_name_field')),
      '招行储蓄卡',
    );
    await tester.ensureVisible(
      find.byKey(const Key('account_initial_balance_field')),
    );
    await tester.enterText(
      find.byKey(const Key('account_initial_balance_field')),
      '1234.56',
    );
    await tester.pump(const Duration(milliseconds: 200));

    await tester.ensureVisible(find.byKey(const Key('account_save_button')));
    await tester.tap(find.byKey(const Key('account_save_button')));
    await _pumpUntil(
      tester,
      () => env.controller.activeAccounts.any((a) => a.name == '招行储蓄卡'),
    );

    final created = env.controller.activeAccounts
        .where((a) => a.name == '招行储蓄卡')
        .firstOrNull;
    expect(created, isNotNull);
    expect(created!.initialBalance, 123456);
  });

  testWidgets('13 二级分类管理：支持分段计数、搜索与真实新增分类', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final env = await _createTestController(tester);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });
    });

    await tester.pumpWidget(
      _wrapPage(CategoriesPage(controller: env.controller)),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('二级分类管理'), findsOneWidget);
    expect(find.byKey(const Key('categories_add_button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('categories_add_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.enterText(
      find.byKey(const Key('category_name_field')),
      '宠物开销',
    );
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('category_save_button')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('category_save_button')));
    await _pumpUntil(
      tester,
      () => env.controller.activeCategories.any((c) => c.name == '宠物开销'),
    );

    expect(
      env.controller.activeCategories.any((c) => c.name == '宠物开销'),
      isTrue,
    );
  });

  testWidgets('14 空间同步：零技术术语三列指标且游客态隐藏重置与快照操作', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final env = await _createTestController(tester);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });
    });

    await tester.pumpWidget(
      _wrapPage(SyncCenterPage(controller: env.controller)),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('空间同步'), findsOneWidget);
    expect(find.text('待上传'), findsOneWidget);
    expect(find.text('待确认冲突'), findsOneWidget);
    expect(find.text('无法同步'), findsOneWidget);
    expect(find.byKey(const Key('sync_center_conflicts_tile')), findsOneWidget);
    expect(find.byKey(const Key('sync_center_rejected_tile')), findsOneWidget);
    expect(find.byKey(const Key('sync_center_reset_card')), findsNothing);
    expect(find.byKey(const Key('sync_center_snapshots_tile')), findsNothing);
  });
}
