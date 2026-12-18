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
import 'package:treazure/ui/pages/ledger_home_page.dart';
import 'package:treazure/ui/pages/main_shell_page.dart';
import 'package:treazure/ui/pages/stats_page.dart';
import 'package:treazure/ui/theme/treazure_theme.dart';

class _PerfNoopSyncApi implements SyncApi {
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

class _PerfNoopAuthApi implements AuthBookApi {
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

class _PerfMemDbManager extends LocalDatabaseManager {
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
  ({TreazureController controller, _PerfMemDbManager manager, Directory dir})
>
_buildEnv() async {
  final dir = Directory.systemTemp.createTempSync('treazure_tab_perf_');
  final storage = InMemorySessionStorage();
  await storage.save(const SessionSnapshot(deviceId: 'dev-perf'));
  final tokenStore = PersistentSyncTokenStore(storage);
  final manager = _PerfMemDbManager();
  final log = LocalStructuredLog(Directory('${dir.path}/logs'));
  final syncApi = _PerfNoopSyncApi();
  final engine = SyncEngine(
    api: syncApi,
    databases: LocalDatabaseProvider(manager),
    openRegistry: manager.openRegistry,
    log: log,
    deviceId: 'dev-perf',
  );
  final controller = TreazureController(
    sessionStorage: storage,
    tokenStore: tokenStore,
    dbManager: manager,
    syncApi: syncApi,
    authBookApi: _PerfNoopAuthApi(),
    syncEngine: engine,
    log: log,
    bookFileProvider: (u, b) async => File('${dir.path}/$u-$b.sqlite'),
    previewFileProvider: (u, b) async =>
        File('${dir.path}/$u-$b-preview.sqlite'),
  );
  await controller.initialize(autoSync: false);
  return (controller: controller, manager: manager, dir: dir);
}

void main() {
  testWidgets('底部 Tab 选中反馈、懒加载保活、TickerMode 冻结与控制器记忆化缓存', (tester) async {
    final env = await tester.runAsync(() => _buildEnv());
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
        name: '极速手账',
        currency: 'CNY',
        defaultAccountName: '零钱通',
        initialBalanceMinorUnits: 80000,
        autoSync: false,
      );
      final acc = env.controller.activeAccounts.first;
      final cat = env.controller.activeCategories.first;
      final baseMs = DateTime.now().toUtc().millisecondsSinceEpoch;
      for (var i = 0; i < 40; i++) {
        await env.controller.createTransaction(
          accountId: acc.id,
          txType: TxType.expense,
          amount: 1000 + i * 50,
          categoryId: cat.id,
          occurredAtMs: baseMs - i * 3600000,
          note: '高频消费 #$i',
          metadataPatch: {
            'tags': ['高频', '缓存测试'],
          },
        );
      }
    });

    // 验证控制器记忆化缓存命中返回同一不可变引用（零重复 jsonDecode / map 重建）
    final firstViews = env.controller.buildTransactionViews();
    final secondViews = env.controller.buildTransactionViews();
    expect(identical(firstViews, secondViews), isTrue);
    final firstNets = env.controller.netAssetsByCurrency();
    final secondNets = env.controller.netAssetsByCurrency();
    expect(identical(firstNets, secondNets), isTrue);

    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const TreazureScrollBehavior(),
        theme: buildTreazureMaterialTheme(TreazureTheme.light),
        home: MainShellPage(controller: env.controller),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    // 初始仅懒加载 slot 0 (LedgerHomePage)
    expect(find.byType(LedgerHomePage), findsOneWidget);
    expect(find.byType(StatsPage, skipOffstage: false), findsNothing);
    // Check the displayed highlight, independently of the animation mechanism.
    void expectIndicator(String key) {
      final indicator = find.descendant(
        of: find.byKey(const Key('primary_navigation')),
        matching: find.byWidgetPredicate(
          (w) => w is Positioned && w.child is DecoratedBox && w.width != null,
        ),
      );
      expect(indicator, findsOneWidget);
      final slot = find.byKey(Key(key));
      expect(
        tester.getCenter(indicator).dx,
        closeTo(tester.getCenter(slot).dx, .01),
      );
      expect(
        tester.getSize(indicator).width,
        closeTo(tester.getSize(slot).width, .01),
      );
    }

    expectIndicator('nav_tab_0');

    Future<void> tapKey(String key) async {
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }

    // 三项等宽点击区；统计、个人中心是从真实入口打开的次级路由。
    final primaryWidth = tester
        .getSize(find.byKey(const Key('nav_tab_0')))
        .width;
    expect(
      tester.getSize(find.byKey(const Key('nav_tab_3'))).width,
      closeTo(primaryWidth, .01),
    );
    expect(
      tester.getSize(find.byKey(const Key('nav_record_button'))).width,
      closeTo(primaryWidth, .01),
    );
    expect(find.byKey(const Key('nav_tab_1')), findsNothing);
    expect(find.byKey(const Key('nav_tab_4')), findsNothing);
    // The first push covers the old button. Replay the second physical tap
    // at the same point without looking up a now-obscured widget.
    final statsCenter = tester.getCenter(
      find.byKey(const Key('ledger_stats_button')),
    );
    await tester.tapAt(statsCenter);
    await tester.tapAt(statsCenter);
    await tester.pumpAndSettle();
    expect(find.byType(StatsPage, skipOffstage: false), findsOneWidget);
    expect(find.byKey(const Key('primary_navigation')), findsNothing);
    await tapKey('stats_date_filter_button');
    await tapKey('stats_date_mode_year');
    await tapKey('stats_date_confirm_year');
    expect(find.text('每月收支趋势'), findsOneWidget);
    await tapKey('stats_back_button');
    expect(find.byType(StatsPage, skipOffstage: false), findsNothing);
    await tapKey('ledger_stats_button');
    expect(find.text('每月收支趋势'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(LedgerHomePage), findsOneWidget);
    await tapKey('nav_tab_3');
    expectIndicator('nav_tab_3');
    expect(
      tester
          .widget<Offstage>(
            find.byKey(
              const ValueKey<String>('shell_slot_0'),
              skipOffstage: false,
            ),
          )
          .offstage,
      isTrue,
    );
    expect(
      tester
          .widget<TickerMode>(
            find.byKey(
              const ValueKey<String>('tab_ticker_0'),
              skipOffstage: false,
            ),
          )
          .enabled,
      isFalse,
    );
    await tapKey('accounts_profile_button');
    expect(find.byKey(const Key('primary_navigation')), findsNothing);
    await tapKey('mine_back_button');
    expect(find.byKey(const Key('accounts_top_bar')), findsOneWidget);
    await tapKey('nav_tab_0');
    await tapKey('ledger_profile_button');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ledger_top_bar')), findsOneWidget);
    for (var i = 0; i < 20; i++) {
      await tester.tap(find.byKey(Key(i.isEven ? 'nav_tab_3' : 'nav_tab_0')));
      await tester.pump(const Duration(milliseconds: 40));
      expectIndicator(i.isEven ? 'nav_tab_3' : 'nav_tab_0');
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
