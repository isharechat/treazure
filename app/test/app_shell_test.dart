import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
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
import 'package:treazure/main.dart';
import 'package:drift/native.dart';

class _ShellNoopSyncApi implements SyncApi {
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

class _ShellNoopAuthApi implements AuthBookApi {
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

void main() {
  testWidgets('无账本外壳仍可通过 3 项底栏与顶栏访问个人中心和统计', (tester) async {
    final tempDir = Directory.systemTemp.createTempSync('treazure_shell_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    final storage = InMemorySessionStorage();
    final tokenStore = PersistentSyncTokenStore(storage);
    final manager = _InMemDbManager();
    final log = LocalStructuredLog(Directory('${tempDir.path}/logs'));
    final engine = SyncEngine(
      api: _ShellNoopSyncApi(),
      databases: LocalDatabaseProvider(manager),
      openRegistry: manager.openRegistry,
      log: log,
      deviceId: 'dev-shell',
    );
    final controller = TreazureController(
      sessionStorage: storage,
      tokenStore: tokenStore,
      dbManager: manager,
      syncApi: _ShellNoopSyncApi(),
      authBookApi: _ShellNoopAuthApi(),
      syncEngine: engine,
      log: log,
      bookFileProvider: (u, b) async => File('${tempDir.path}/$u-$b.sqlite'),
      previewFileProvider: (u, b) async =>
          File('${tempDir.path}/$u-$b-preview.sqlite'),
    );

    await tester.runAsync(() => controller.initialize(autoSync: false));
    await tester.pumpWidget(TreazureApp(controller: controller));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('账单'), findsOneWidget);
    expect(find.byKey(const Key('ledger_stats_button')), findsOneWidget);
    expect(find.byKey(const Key('nav_record_button')), findsOneWidget);
    expect(find.bySemanticsLabel('记一笔'), findsOneWidget);
    expect(find.text('资产'), findsOneWidget);
    expect(find.byKey(const Key('ledger_profile_button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('ledger_profile_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('mine_back_button')));
    await tester.pumpAndSettle();
    expect(find.text('还没有打开的账本'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ledger_stats_button')));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('还没有打开的账本'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() async {
      controller.dispose();
      await manager.closeAll();
    });
  });
}
