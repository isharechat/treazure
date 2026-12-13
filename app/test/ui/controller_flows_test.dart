import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treazure/app/treazure_controller.dart';
import 'package:treazure/core/logging/structured_log.dart';
import 'package:treazure/data/local/app_database.dart';
import 'package:treazure/data/local/connection/connection_manager.dart';
import 'package:treazure/data/local/registry_database.dart';
import 'package:treazure/data/local/safe_database_opener.dart';
import 'package:treazure/data/local/session_storage.dart';
import 'package:treazure/data/sync/sync_engine.dart';
import 'package:treazure/domain/ledger/ledger_rules.dart';
import 'package:treazure/domain/sync/auth_models.dart';
import 'package:treazure/domain/sync/sync_api.dart';
import 'package:treazure/domain/sync/sync_entity.dart';
import 'package:treazure/domain/sync/sync_models.dart';

class _FileDbManager extends LocalDatabaseManager {
  _FileDbManager(this.rootDir);

  final Directory rootDir;
  final Map<String, AppDatabase> _books = {};
  final Map<String, RegistryDatabase> _regs = {};

  File bookFile(String userId, String bookId) =>
      File('${rootDir.path}/treazure_${userId}__b_$bookId.sqlite');

  @override
  Future<AppDatabase> openBook(
    String userId,
    String bookId, {
    bool readOnly = false,
  }) async {
    final key = '$userId/$bookId/${readOnly ? 'ro' : 'rw'}';
    final existing = _books[key];
    if (existing != null) return existing;
    final file = bookFile(userId, bookId);
    if (!await file.parent.exists()) await file.parent.create(recursive: true);
    final db = AppDatabase(NativeDatabase(file));
    _books[key] = db;
    return db;
  }

  @override
  Future<RegistryDatabase> openRegistry(String userId) async {
    return _regs.putIfAbsent(
      userId,
      () => RegistryDatabase(
        NativeDatabase(File('${rootDir.path}/treazure_${userId}_registry.sqlite')),
      ),
    );
  }

  @override
  Future<void> closeBook(String userId, String bookId) async {
    final keys = _books.keys
        .where((k) => k.startsWith('$userId/$bookId/'))
        .toList();
    for (final k in keys) {
      await _books.remove(k)?.close();
    }
  }

  @override
  Future<void> closeAllForUser(String userId) async {
    final keys = _books.keys.where((k) => k.startsWith('$userId/')).toList();
    for (final k in keys) {
      await _books.remove(k)?.close();
    }
    await _regs.remove(userId)?.close();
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

class _FakeSyncApi implements SyncApi {
  int serverEpoch = 1;
  String? lastRestoreRequestId;
  final List<RemoteBook> remoteBooks = [];
  final List<RemoteRow> snapshotRows = [];

  @override
  Future<ServerSyncState> fetchState(String bookId) async => ServerSyncState(
    bookId: bookId,
    epoch: serverEpoch,
    currentSeq: 5,
    minValidSeq: 0,
    role: 'OWNER',
    memberCount: 1,
  );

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
    epoch: serverEpoch,
    currentSeq: 1,
    role: 'OWNER',
  );

  @override
  Future<List<RemoteBook>> listBooks() async => remoteBooks;

  @override
  Future<PushResponse> push({
    required String bookId,
    required int epoch,
    required String frozenPayloadJson,
  }) async => PushResponse(epoch: epoch, currentSeq: 2, results: const []);

  @override
  Future<PullPage> pull({
    required String bookId,
    required int epoch,
    required int cursor,
    int limit = 500,
  }) async => PullPage(
    epoch: epoch,
    changes: const [],
    nextCursor: cursor,
    highWatermark: cursor,
    hasMore: false,
  );

  @override
  Future<SnapshotPage> snapshot({
    required String bookId,
    required int epoch,
    String? cursor,
    int limit = 1000,
  }) async => SnapshotPage(
    epoch: epoch,
    snapshotWatermark: 5,
    rows: snapshotRows,
    hasMore: false,
  );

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
  Future<ResolveConflictResult> resolveConflict({
    required String bookId,
    required int epoch,
    required ResolveConflictRequest request,
  }) => throw UnimplementedError();

  @override
  Future<RestoreImpact> restoreImpact({
    required String bookId,
    required int epoch,
    required String snapshotId,
  }) async => RestoreImpact(
    snapshotId: snapshotId,
    snapshotSeq: 3,
    currentSeq: 5,
    willDisappearCount: 1,
    willRevertCount: 0,
    willResurrectCount: 0,
  );

  @override
  Future<RestoreResult> restore({
    required String bookId,
    required String restoreRequestId,
    required String snapshotId,
    required int expectedEpoch,
  }) async {
    lastRestoreRequestId = restoreRequestId;
    serverEpoch = expectedEpoch + 1;
    return RestoreResult(
      newEpoch: serverEpoch,
      restoredSeq: 3,
      guardSnapshotId: 'guard-1',
      discardedRows: 1,
    );
  }

  @override
  Future<List<RemoteSnapshot>> listSnapshots({
    required String bookId,
    required int epoch,
  }) async => const [];

  @override
  Future<SnapshotDownload> downloadSnapshot({
    required String bookId,
    required int epoch,
    required String snapshotId,
  }) => throw UnimplementedError();
}

class _FakeAuthBookApi implements AuthBookApi {
  @override
  Future<AuthSession> login({
    required String username,
    required String password,
  }) async => const AuthSession(
    userId: 'user-1',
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
    userId: 'user-1',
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

void main() {
  test('SQLITE_CORRUPT 启动自愈：.corrupt 改名救援 + 自动 Hard Reset 从云端恢复', () async {
    final dir = await Directory.systemTemp.createTemp('treazure_corrupt_');
    addTearDown(() => dir.delete(recursive: true));

    final manager = _FileDbManager(dir);
    final log = LocalStructuredLog(Directory('${dir.path}/logs'));
    final api = _FakeSyncApi();
    const bookId = 'book-corrupt-1';
    api.snapshotRows.addAll([
      const RemoteRow(
        entity: SyncEntity.books,
        id: bookId,
        version: 1,
        fields: {
          'name': '云端恢复的账本',
          'currency': 'CNY',
          'sort_order': 0,
          'is_deleted': false,
          'created_at': '2026-12-13T00:00:00Z',
          'updated_at': '2026-12-13T00:00:00Z',
        },
      ),
    ]);

    final engine = SyncEngine(
      api: api,
      databases: LocalDatabaseProvider(manager),
      openRegistry: manager.openRegistry,
      log: log,
      deviceId: 'dev-1',
    );

    // 写入损坏字节文件模拟磁盘损坏
    final corruptFile = manager.bookFile('user-1', bookId);
    await corruptFile.writeAsString('not-a-valid-sqlite-database');

    var probeCalls = 0;
    final opener = SafeDatabaseOpener(
      manager: manager,
      log: log,
      bookFileProvider: (u, b) async => manager.bookFile(u, b),
      healthProbe: (db) async {
        probeCalls++;
        if (probeCalls == 1) {
          throw StateError('SqliteException(11): SQLITE_CORRUPT');
        }
      },
      clock: () => 1734000000000,
    );

    final result = await opener.openBookSafely(
      userId: 'user-1',
      bookId: bookId,
      readOnly: false,
      deviceId: 'dev-1',
      role: BookRole.owner,
      epoch: 1,
      syncEngine: engine,
    );

    expect(result.rescueNotice, isNotNull);
    expect(result.rescueNotice!.recoveredFromCloud, isTrue);
    expect(File(result.rescueNotice!.rescueFilePath).existsSync(), isTrue);
    expect(
      result.rescueNotice!.rescueFilePath.contains('.corrupt.1734000000000.sqlite'),
      isTrue,
    );

    final books = await result.database.select(result.database.books).get();
    expect(books.single.name, '云端恢复的账本');

    final logsText = await log.export();
    expect(logsText, contains('SQLITE_CORRUPT_RESCUED'));
    await manager.closeAll();
  });

  test('游客离线建账后登录认领并持久化 confirmRestore 幂等请求 ID', () async {
    final dir = await Directory.systemTemp.createTemp('treazure_claim_');
    addTearDown(() => dir.delete(recursive: true));

    final manager = _FileDbManager(dir);
    final log = LocalStructuredLog(Directory('${dir.path}/logs'));
    final storage = InMemorySessionStorage();
    final tokenStore = PersistentSyncTokenStore(storage);
    final api = _FakeSyncApi();
    final authApi = _FakeAuthBookApi();
    final engine = SyncEngine(
      api: api,
      databases: LocalDatabaseProvider(manager),
      openRegistry: manager.openRegistry,
      log: log,
      deviceId: 'dev-claim',
      previewFileProvider: (u, b) async =>
          File('${dir.path}/${u}_$b-preview.sqlite'),
    );
    final controller = TreazureController(
      sessionStorage: storage,
      tokenStore: tokenStore,
      dbManager: manager,
      syncApi: api,
      authBookApi: authApi,
      syncEngine: engine,
      log: log,
      bookFileProvider: (u, b) async => manager.bookFile(u, b),
      previewFileProvider: (u, b) async =>
          File('${dir.path}/${u}_$b-preview.sqlite'),
    );

    await controller.initialize(autoSync: false);
    expect(controller.isGuest, isTrue);

    final bookId = await controller.createBook(
      name: '游客离线账本',
      currency: 'CNY',
      defaultAccountName: '现金',
      initialBalanceMinorUnits: 50000,
    );
    expect(controller.activeAccounts, hasLength(1));

    await controller.loginAccount(
      username: 'xiaolin',
      password: 'password123',
      claimGuestBooks: true,
    );

    expect(controller.isGuest, isFalse);
    expect(controller.books.any((b) => b.bookId == bookId), isTrue);
    expect(controller.currentBook?.name, '游客离线账本');

    // 验证跨进程幂等 restoreRequestId 预持久化与清理（模拟重启后重新加载 SessionStorage）
    await storage.save(
      (await storage.load()).copyWith(
        pendingRestores: {
          bookId: const PendingRestoreIntent(
            restoreRequestId: 'fixed-restore-req-id',
            snapshotId: 'snap-1',
            createdAtMs: 1000,
          ),
        },
      ),
    );
    final restartedTokenStore = PersistentSyncTokenStore(storage);
    final restartedController = TreazureController(
      sessionStorage: storage,
      tokenStore: restartedTokenStore,
      dbManager: manager,
      syncApi: api,
      authBookApi: authApi,
      syncEngine: engine,
      log: log,
      bookFileProvider: (u, b) async => manager.bookFile(u, b),
      previewFileProvider: (u, b) async =>
          File('${dir.path}/${u}_$b-preview.sqlite'),
    );
    await restartedController.initialize(autoSync: false);
    await restartedController.confirmRestore('snap-1');
    expect(api.lastRestoreRequestId, 'fixed-restore-req-id');
    expect(restartedController.pendingRestoreFor(bookId), isNull);

    restartedController.dispose();
    controller.dispose();
    await manager.closeAll();
  });
}
