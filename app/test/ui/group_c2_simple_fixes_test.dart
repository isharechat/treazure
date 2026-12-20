/// Wave 2 · Group C-2 验收测试（F10 / F12 / F13 / F14）：
/// - F10：分类删除强二次确认（取消不删、确认才删）；
/// - F12：登录页认领离线账本默认不勾选；服务器地址严格校验非法 URL 不写入；
/// - F13：深色模式导出日志图标高对比（t.ink）；退出账号确认后返回上一页；
/// - F14：新建账本连点「创建并切换」不重复建本。
library;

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
import 'package:treazure/domain/ledger/ledger_rules.dart';
import 'package:treazure/domain/sync/auth_models.dart';
import 'package:treazure/domain/sync/sync_api.dart';
import 'package:treazure/domain/sync/sync_models.dart';
import 'package:treazure/ui/pages/auth_page.dart';
import 'package:treazure/ui/pages/books_management_page.dart';
import 'package:treazure/ui/pages/categories_page.dart';
import 'package:treazure/ui/pages/settings_page.dart';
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

class _FakeAuthBookApi implements AuthBookApi {
  @override
  Future<AuthSession> login({
    required String username,
    required String password,
  }) async => const AuthSession(
    userId: 'user-c2',
    username: 'xiaolin',
    displayName: '小林',
    accessToken: 'acc-1',
    refreshToken: 'ref-1',
  );

  @override
  Future<AuthSession> register({
    required String username,
    required String password,
    required String displayName,
  }) async => AuthSession(
    userId: 'user-c2',
    username: username,
    displayName: displayName,
    accessToken: 'acc-1',
    refreshToken: 'ref-1',
  );

  @override
  Future<void> logout(String? refreshToken) async {}

  @override
  Future<AcceptInviteResult> acceptInvite(String code) =>
      throw UnimplementedError();

  @override
  Future<void> acceptTransfer({
    required String bookId,
    required String requestId,
  }) async {}

  @override
  Future<void> cancelTransfer({
    required String bookId,
    required String requestId,
  }) async {}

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
  }) async {}

  @override
  Future<void> deleteBook(String bookId) async {}

  @override
  Future<void> leaveBook(String bookId) async {}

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

Future<
  ({TreazureController controller, _InMemDbManager manager, Directory dir})
>
_buildEnv(WidgetTester tester) async {
  final dir = Directory.systemTemp.createTempSync('treazure_c2_');
  final storage = InMemorySessionStorage();
  final tokenStore = PersistentSyncTokenStore(storage);
  final manager = _InMemDbManager();
  final log = LocalStructuredLog(Directory('${dir.path}/logs'));
  final engine = SyncEngine(
    api: _NoopSyncApi(),
    databases: LocalDatabaseProvider(manager),
    openRegistry: manager.openRegistry,
    log: log,
    deviceId: 'dev-c2',
  );
  final controller = TreazureController(
    sessionStorage: storage,
    tokenStore: tokenStore,
    dbManager: manager,
    syncApi: _NoopSyncApi(),
    authBookApi: _FakeAuthBookApi(),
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
  addTearDown(() async {
    await tester.runAsync(() async {
      controller.dispose();
      await manager.closeAll();
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
  });
  return (controller: controller, manager: manager, dir: dir);
}

Widget _wrapApp(Widget child, {TreazureTheme theme = TreazureTheme.light}) {
  return MaterialApp(theme: buildTreazureMaterialTheme(theme), home: child);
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
  testWidgets('F10 分类删除：弹强确认框，取消不删除，确认才删除', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    final env = await _buildEnv(tester);
    final c = env.controller;
    final categoryName = c
        .topCategoriesForTxType(CategoryTxType.expense)
        .first
        .name;

    await tester.pumpWidget(_wrapApp(CategoriesPage(controller: c)));
    await tester.pump(const Duration(milliseconds: 200));

    // 打开第一个一级分类的编辑抽屉。
    await tester.tap(find.byTooltip('编辑一级分类').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const Key('category_delete_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('删除分类「$categoryName」？'), findsOneWidget);

    // 取消：分类保留。
    await tester.tap(find.text('先不操作'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      c.activeCategories.any((cat) => cat.name == categoryName),
      isTrue,
      reason: '取消后分类不应被删除',
    );

    // 再点删除并确认：分类被软删。
    await tester.tap(find.byKey(const Key('category_delete_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.text('确认删除分类'));
    await _pumpUntil(
      tester,
      () => !c.activeCategories.any((cat) => cat.name == categoryName),
    );
    expect(
      c.activeCategories.any((cat) => cat.name == categoryName),
      isFalse,
      reason: '确认后分类应被删除',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('F14 新建账本：连点「创建并切换」只创建一本', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    final env = await _buildEnv(tester);
    final c = env.controller;

    await tester.pumpWidget(_wrapApp(BooksManagementPage(controller: c)));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.ensureVisible(find.byKey(const Key('books_create_button')));
    await tester.tap(find.byKey(const Key('books_create_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.enterText(
      find.byKey(const Key('create_book_name_field')),
      '旅行日记',
    );
    await tester.pump();

    // 连点两次确认按钮：防重入锁应拦截第二次点击。
    final confirm = find.byKey(const Key('create_book_confirm_button'));
    await tester.tap(confirm);
    await tester.pump();
    await tester.tap(confirm, warnIfMissed: false);
    await _pumpUntil(tester, () => c.books.length == 2 && !c.busy);

    expect(c.books.length, 2, reason: '连点不应重复创建账本');
    expect(c.currentBook?.name, '旅行日记');
    expect(tester.takeException(), isNull);
  });

  testWidgets('F12 登录页：离线账本认领默认不勾选', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    final env = await _buildEnv(tester);

    await tester.pumpWidget(_wrapApp(AuthPage(controller: env.controller)));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pump();

    final claimTile = find.ancestor(
      of: find.textContaining('认领本机离线账本'),
      matching: find.byType(CheckboxListTile),
    );
    expect(claimTile, findsOneWidget);
    expect(
      tester.widget<CheckboxListTile>(claimTile).value,
      isFalse,
      reason: '认领必须默认不勾选，需用户显式选择',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('F12 服务器地址：非法 URL 保存报错且不写入', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    final env = await _buildEnv(tester);
    final originalUrl = env.controller.apiBaseUrl;

    await tester.pumpWidget(_wrapApp(AuthPage(controller: env.controller)));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.byKey(const Key('auth_server_config_toggle')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.enterText(
      find.byKey(const Key('auth_server_url_field')),
      'abc',
    );
    await tester.ensureVisible(find.text('保存地址'));
    await tester.pump();
    await tester.tap(find.text('保存地址'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('请输入有效的 http:// 或 https:// 地址'), findsOneWidget);
    expect(env.controller.apiBaseUrl, originalUrl);
    expect(tester.takeException(), isNull);
  });

  testWidgets('F13 深色模式：导出日志行图标使用 t.ink 高对比', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    final env = await _buildEnv(tester);

    await tester.pumpWidget(
      _wrapApp(
        SettingsPage(controller: env.controller),
        theme: TreazureTheme.dark,
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    final tile = find.byKey(const Key('settings_export_logs_tile'));
    expect(tile, findsOneWidget);
    final squareIcons = find
        .descendant(of: tile, matching: find.byType(Icon))
        .evaluate()
        .map((e) => (e.widget as Icon))
        .where((icon) => icon.size == 19)
        .toList();
    expect(squareIcons, hasLength(1));
    expect(squareIcons.single.color, TreazureTheme.dark.ink);
    expect(tester.takeException(), isNull);
  });

  testWidgets('F13 退出账号：确认后返回「我的」页（pop 闭环）', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    final env = await _buildEnv(tester);
    final c = env.controller;

    await tester.runAsync(() async {
      await c.loginAccount(
        username: 'xiaolin',
        password: 'password123',
        claimGuestBooks: false,
      );
    });
    expect(c.isGuest, isFalse);

    await tester.pumpWidget(
      _wrapApp(
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => SettingsPage(controller: c),
                  ),
                ),
                child: const Text('进入设置'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('进入设置'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(SettingsPage), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('settings_logout_button')));
    await tester.tap(find.byKey(const Key('settings_logout_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.text('确认退出'));
    await _pumpUntil(tester, () => c.isGuest);

    expect(c.isGuest, isTrue);
    expect(
      find.byType(SettingsPage),
      findsNothing,
      reason: '退出后应 pop 回「我的」页，不停留在失效的设置页',
    );
    expect(find.text('进入设置'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

void testerViewSize() {
  // 统一 390×869 主画板尺寸，避免不同用例互相污染。
}
