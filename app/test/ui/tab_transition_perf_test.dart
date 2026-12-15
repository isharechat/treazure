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
  Future<ServerSyncState> fetchState(String bookId) => throw UnimplementedError();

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

Future<({TreazureController controller, _PerfMemDbManager manager, Directory dir})>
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
  testWidgets('底部 Tab GPU 合成切换动画、懒加载保活、TickerMode 冻结与控制器记忆化缓存', (
    tester,
  ) async {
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
    expect(find.byType(AnimatedPositioned), findsOneWidget);

    // 切到「统计」并切为「年」视图验证状态保活
    await tester.tap(find.byKey(const Key('nav_tab_1')));
    await tester.pump(const Duration(milliseconds: 80));
    // 动画过渡中存在交叉淡入淡出节点
    expect(find.byType(FadeTransition), findsWidgets);
    await tester.pump(const Duration(milliseconds: 180));
    expect(find.text('分类构成'), findsOneWidget);
    await tester.tap(find.text('年'));
    await tester.pump();
    expect(find.text('每月收支趋势'), findsOneWidget);

    // 切到「资产」再切回「统计」，确认页面实例与状态完整保活
    await tester.tap(find.byKey(const Key('nav_tab_3')));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.tap(find.byKey(const Key('nav_tab_1')));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pump();
    expect(find.text('每月收支趋势'), findsOneWidget);

    // 非激活页签均冻结 TickerMode，避免离屏动画空转（已挂载 3 个 slot 中仅 1 个激活、2 个冻结）
    final tickers = tester.widgetList<TickerMode>(
      find.byWidgetPredicate(
        (w) =>
            w is TickerMode &&
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('tab_ticker_'),
        skipOffstage: false,
      ),
    );
    expect(tickers.where((t) => t.enabled).length, 1);
    expect(tickers.where((t) => !t.enabled).length, 2);

    // 高频连续切换 20 次无崩溃、无溢出、无计时器泄漏
    const cycleKeys = [
      Key('nav_tab_0'),
      Key('nav_tab_1'),
      Key('nav_tab_3'),
      Key('nav_tab_4'),
    ];
    for (var i = 0; i < 20; i++) {
      await tester.tap(find.byKey(cycleKeys[i % cycleKeys.length]));
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
