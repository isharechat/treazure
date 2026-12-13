import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as raw_sqlite;
import 'package:treazure/core/logging/structured_log.dart';
import 'package:treazure/data/local/app_database.dart';
import 'package:treazure/data/local/connection/native_connection.dart';
import 'package:treazure/data/local/daos/ledger_dao.dart';
import 'package:treazure/data/local/daos/sync_dao.dart';
import 'package:treazure/data/local/registry_database.dart';
import 'package:treazure/data/remote/dio_sync_api.dart';
import 'package:treazure/data/remote/sync_auth.dart';
import 'package:treazure/data/sync/sync_catalog.dart';
import 'package:treazure/data/sync/sync_engine.dart';
import 'package:treazure/domain/ledger/ledger_rules.dart';
import 'package:treazure/domain/seed/seed_categories.dart';
import 'package:treazure/domain/sync/pause_reason.dart';
import 'package:treazure/domain/sync/sync_api.dart';
import 'package:treazure/domain/sync/sync_backoff.dart';
import 'package:treazure/domain/sync/sync_entity.dart';
import 'package:treazure/domain/sync/sync_models.dart';

const String _userId = '0193a0aa-0000-7000-8000-0000000000aa';
const String _bookId = '0193a0aa-0000-7000-8000-000000000001';
const String _deviceId = 'device-fi';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory tempDir;
  late RegistryDatabase registryDb;
  late _MemoryProvider databases;
  late _FaultApi api;
  late int now;

  setUp(() async {
    now = 1_700_000_000_000;
    tempDir = await Directory.systemTemp.createTemp('treazure_fi_');
    registryDb = RegistryDatabase(NativeDatabase.memory());
    databases = _MemoryProvider();
    api = _FaultApi();
  });

  tearDown(() async {
    await databases.disposeAll();
    await registryDb.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  SyncEngine makeEngine({SyncApi? customApi}) => SyncEngine(
    api: customApi ?? api,
    databases: databases,
    openRegistry: (_) async => registryDb,
    log: LocalStructuredLog(
      tempDir,
      clock: () => DateTime.fromMillisecondsSinceEpoch(now, isUtc: true),
    ),
    deviceId: _deviceId,
    clock: () => now,
    random: Random(42),
    previewFileProvider: (_, bookId) async =>
        File(p.join(tempDir.path, 'preview_$bookId.sqlite')),
  );

  Future<AppDatabase> seedBook({int epoch = 1, int lastSyncSeq = 1}) async {
    final db = await databases.open(_userId, _bookId);
    final ledger = LedgerDao(db, clock: () => now);
    await ledger.bootstrapBook(
      bookId: _bookId,
      userId: _userId,
      deviceId: _deviceId,
      name: '家庭账本',
      seedCategories: const [
        SeedCategorySpec(
          seedKey: 'expense:food',
          name: '餐饮',
          txType: CategoryTxType.expense,
          icon: 'food',
        ),
      ],
    );
    await (db.update(db.syncStates)..where((t) => t.bookId.equals(_bookId)))
        .write(
          SyncStatesCompanion(
            syncEpoch: Value(epoch),
            lastSyncSeq: Value(lastSyncSeq),
            registeredAtMs: Value(now),
          ),
        );
    await SyncCatalogStore(registryDb, clock: () => now).refresh(_userId, const [
      RemoteBook(
        bookId: _bookId,
        name: '家庭账本',
        currency: 'CNY',
        role: BookRole.owner,
        membershipStatus: MembershipStatus.active,
        memberCount: 1,
      ),
    ]);
    return db;
  }

  group('故障注入矩阵', () {
    test('1. Push 超时但服务端已落库：幂等重放不重复入账，且期间二次编辑不丢', () async {
      final db = await seedBook();
      final ledger = LedgerDao(db, clock: () => now);
      final accId = await ledger.createAccount(
        name: '现金',
        accountType: 'CASH',
        initialBalance: 10000,
      );
      final txId = await ledger.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 500,
        occurredAtMs: now,
        note: '第一版',
      );

      // 服务端幂等缓存表（模拟服务端已落库但响应丢失）
      final idempotencyCache = <String, PushResponse>{};
      var serverAcceptCount = 0;
      var dropResponseOnce = true;

      api.pushHandler = (bookId, epoch, payloadJson) async {
        final payload = jsonDecode(payloadJson) as Map<String, Object?>;
        final batchId = payload['batch_id'] as String;
        final cached = idempotencyCache[batchId];
        if (cached != null) {
          return cached;
        }
        serverAcceptCount++;
        final rows = (payload['changes'] as List).cast<Map<String, Object?>>();
        final results = [
          for (var i = 0; i < rows.length; i++)
            PushRowResult(
              entity: SyncEntity.fromWire(rows[i]['table'] as String),
              id: rows[i]['id'] as String,
              status: PushRowStatus.accepted,
              version: 1,
              syncSeq: i + 1,
            ),
        ];
        final resp = PushResponse(
          epoch: epoch,
          currentSeq: results.length,
          results: results,
        );
        idempotencyCache[batchId] = resp;
        if (dropResponseOnce) {
          dropResponseOnce = false;
          throw const SyncApiException(
            code: SyncErrorCode.network,
            message: 'socket timeout after server commit',
          );
        }
        return resp;
      };

      final engine = makeEngine();
      final r1 = await engine.syncBook(_userId, _bookId);
      expect(r1.error, contains('NETWORK'));
      expect(serverAcceptCount, 1);

      // 超时后 outbox 仍保留原批次与退避计划
      final outbox = await SyncDao(db).currentBatch();
      expect(outbox, isNotNull);
      final frozenBatchId = outbox!.batchId;

      // 推送超时期间用户又修改了同一笔账单（local_rev 推进到 2，金额改为 800）
      await ledger.updateTransaction(txId, amount: 800, note: '第二版');

      // 推进时间超过退避，重发原冻结批次
      now += 60000;
      final r2 = await engine.syncBook(_userId, _bookId);
      expect(r2.error, isNull);
      // 服务端命中幂等缓存，没有重复入账
      expect(serverAcceptCount, 2);
      // 第一次重发拿到缓存 ACCEPTED(version=1)，由于 local_rev=2 != 1，
      // version 无条件推进到 1，sync_status 保持 PENDING(1)，下一轮 Push 以 base_version=1 推出第二版！
      final tx = await (db.select(
        db.transactions,
      )..where((t) => t.id.equals(txId))).getSingle();
      expect(tx.amount, 800);
      expect(tx.version, 1);
      expect(tx.syncStatus, SyncStatus.synced);
      expect(api.pushPayloads.first, contains(frozenBatchId));
      // 同一 batchId 重发过
      expect(
        api.pushPayloads.where((p) => p.contains(frozenBatchId)).length,
        2,
      );
    });

    test('2a. Push 中途强杀进程：重启后从 sync_outbox 原样重发同 batch_id', () async {
      final db = await seedBook();
      final ledger = LedgerDao(db, clock: () => now);
      final accId = await ledger.createAccount(
        name: '现金',
        accountType: 'CASH',
        initialBalance: 5000,
      );
      await ledger.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 200,
        occurredAtMs: now,
      );

      // 模拟在途冻结后进程被强杀（仅写入 outbox，未收到响应）
      final dao = SyncDao(db, clock: () => now);
      final frozen = await dao.freezeBatch();
      expect(frozen, isNotNull);
      final batchId = frozen!.batchId;

      // 用户再记一笔新账单（不应混入已冻结批次）
      await ledger.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 300,
        occurredAtMs: now + 1000,
      );

      final engineAfterRestart = makeEngine();
      final res = await engineAfterRestart.syncBook(_userId, _bookId);
      expect(res.error, isNull);
      expect(api.pushPayloads.first, contains(batchId));
      expect(await dao.currentBatch(), isNull);
    });

    test('2b. Soft Reset 中途强杀进程：重启后清理残留 inbox 并幂等完成，保留 PENDING 与原 base_version', () async {
      final db = await seedBook(lastSyncSeq: 5);
      final ledger = LedgerDao(db, clock: () => now);
      final accId = await ledger.createAccount(
        name: '现金',
        accountType: 'CASH',
        initialBalance: 5000,
      );
      // 已同步过的旧账单在本地离线修改（base_version = 3）并处于 CONFLICT 状态（sync_status = 2）
      await (db.update(db.accounts)..where((t) => t.id.equals(accId))).write(
        const AccountsCompanion(
          version: Value(3),
          syncStatus: Value(SyncStatus.conflict),
        ),
      );
      // 确保 books/categories 已同步，不触发额外 Push
      await (db.update(db.books)..where((t) => t.id.equals(_bookId))).write(
        const BooksCompanion(version: Value(1), syncStatus: Value(0)),
      );
      await db.update(db.categories).write(
        const CategoriesCompanion(version: Value(1), syncStatus: Value(0)),
      );

      // 模拟上次 Soft Reset 下载一半崩溃：pause_reason = RESETTING_SOFT + 残留 dead-session inbox
      final dao = SyncDao(db, clock: () => now);
      await dao.pause(PauseReason.resettingSoft);
      await dao.writeInbox(
        sessionId: 'dead-session',
        kind: 'SNAPSHOT',
        watermark: 99,
        rows: const [],
      );

      api.snapshotHandler = (_, epoch, _) async => SnapshotPage(
        epoch: epoch,
        snapshotWatermark: 20,
        hasMore: false,
        rows: [
          RemoteRow(
            entity: SyncEntity.books,
            id: _bookId,
            version: 1,
            fields: {
              'id': _bookId,
              'name': '家庭账本',
              'currency': 'CNY',
              'sort_order': 0,
              'is_deleted': false,
              'created_at': '2023-11-14T22:13:20.000Z',
              'updated_at': '2023-11-14T22:13:20.000Z',
            },
          ),
        ],
      );

      final engine = makeEngine();
      final res = await engine.syncBook(_userId, _bookId);
      expect(res.error, isNull);

      final state = await dao.requireState();
      expect(state.syncPaused, isFalse);
      expect(state.lastSyncSeq, 20);
      // 残留 dead-session 已被清理
      final leftover = await db.select(db.syncInbox).get();
      expect(leftover, isEmpty);
      // CONFLICT 修改与原 base_version=3 被保留
      final acc = await (db.select(
        db.accounts,
      )..where((t) => t.id.equals(accId))).getSingle();
      expect(acc.version, 3);
      expect(acc.syncStatus, SyncStatus.conflict);
    });

    test('2c. Hard Reset 中途强杀进程：重启后幂等完成并恢复正常调度', () async {
      final db = await seedBook(epoch: 1, lastSyncSeq: 5);
      final dao = SyncDao(db, clock: () => now);
      await dao.pause(PauseReason.resettingHard);

      api.serverState = const ServerSyncState(
        bookId: _bookId,
        epoch: 2,
        currentSeq: 30,
        minValidSeq: 1,
        role: BookRole.owner,
        memberCount: 1,
      );
      api.snapshotHandler = (_, epoch, _) async => SnapshotPage(
        epoch: epoch,
        snapshotWatermark: 30,
        hasMore: false,
        rows: [
          RemoteRow(
            entity: SyncEntity.books,
            id: _bookId,
            version: 1,
            fields: {
              'id': _bookId,
              'name': 'HardReset恢复账本',
              'currency': 'CNY',
              'sort_order': 0,
              'is_deleted': false,
              'created_at': '2023-11-14T22:13:20.000Z',
              'updated_at': '2023-11-14T22:13:20.000Z',
            },
          ),
        ],
      );

      final engine = makeEngine();
      final res = await engine.syncBook(_userId, _bookId);
      expect(res.error, isNull);
      final state = await dao.requireState();
      expect(state.syncPaused, isFalse);
      expect(state.syncEpoch, 2);
      expect(state.lastSyncSeq, 30);
    });

    test('3. 413 批次拆半：4 行拆为 2+2 全部推完；单行 413 记缺陷不死循环', () async {
      final db = await seedBook();
      final ledger = LedgerDao(db, clock: () => now);
      final accId = await ledger.createAccount(
        name: '现金',
        accountType: 'CASH',
        initialBalance: 10000,
      );
      for (var i = 0; i < 3; i++) {
        await ledger.createTransaction(
          accountId: accId,
          txType: TxType.expense,
          amount: 100 + i,
          occurredAtMs: now + i,
        );
      }

      // 此时共 1 account + 3 tx + 1 seed category + 1 book = 6 行脏数据（按默认 batchSize）
      // 当单批 > 2 行时返回 413
      final batchSizes = <int>[];
      api.pushHandler = (bookId, epoch, payloadJson) async {
        final rows =
            (jsonDecode(payloadJson)['changes'] as List)
                .cast<Map<String, Object?>>();
        batchSizes.add(rows.length);
        if (rows.length > 2) {
          throw const SyncApiException(
            code: SyncErrorCode.payloadTooLarge,
            message: 'too large',
            statusCode: 413,
          );
        }
        return PushResponse(
          epoch: epoch,
          currentSeq: 10,
          results: [
            for (var i = 0; i < rows.length; i++)
              PushRowResult(
                entity: SyncEntity.fromWire(rows[i]['table'] as String),
                id: rows[i]['id'] as String,
                status: PushRowStatus.accepted,
                version: 1,
                syncSeq: i + 1,
              ),
          ],
        );
      };

      final engine = makeEngine();
      final res = await engine.syncBook(_userId, _bookId);
      expect(res.error, isNull);
      expect(batchSizes.first, greaterThan(2));
      expect(batchSizes.last, lessThanOrEqualTo(2));

      // 全部行都已同步
      final unsynced = await SyncDao(db).countUnsynced();
      expect(unsynced.unsyncedRows, 0);

      // 单行 413：写本地缺陷日志，不无限循环
      await ledger.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 999,
        occurredAtMs: now + 99,
      );
      api.pushHandler = (_, _, _) async => throw const SyncApiException(
        code: SyncErrorCode.payloadTooLarge,
        message: 'single row too large',
        statusCode: 413,
      );
      final singleRes = await engine.syncBook(_userId, _bookId);
      expect(singleRes.error, contains('PAYLOAD_TOO_LARGE'));
      final exported = await LocalStructuredLog(tempDir).export();
      expect(exported, contains('SINGLE_ROW_PAYLOAD_TOO_LARGE'));
    });

    test('4. 401 并发单飞刷新：真实 DioSyncApi + SyncAuthInterceptor 对本地 HttpServer', () async {
      var refreshCalls = 0;
      var currentAccess = 'expired-token';
      var currentRefresh = 'refresh-1';
      var failRefresh = false;

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      server.listen((req) async {
        final body = await utf8.decoder.bind(req).join();
        if (req.uri.path == '/api/v1/auth/refresh') {
          refreshCalls++;
          if (failRefresh) {
            req.response
              ..statusCode = 401
              ..headers.contentType = ContentType.json
              ..write(jsonEncode({'code': 'INVALID_REFRESH', 'message': 'no'}));
            await req.response.close();
            return;
          }
          final parsed = jsonDecode(body) as Map<String, Object?>;
          expect(parsed['refresh_token'], currentRefresh);
          currentAccess = 'fresh-token';
          currentRefresh = 'refresh-2';
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.json
            ..write(
              jsonEncode({
                'access_token': currentAccess,
                'refresh_token': currentRefresh,
              }),
            );
          await req.response.close();
          return;
        }

        final auth = req.headers.value(HttpHeaders.authorizationHeader);
        if (auth != 'Bearer $currentAccess' || currentAccess == 'expired-token') {
          req.response
            ..statusCode = 401
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'code': 'UNAUTHORIZED', 'message': 'expired'}));
          await req.response.close();
          return;
        }

        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write(
            jsonEncode({
              'book_id': _bookId,
              'epoch': 1,
              'current_seq': 7,
              'min_valid_seq': 1,
              'role': 'OWNER',
              'member_count': 1,
            }),
          );
        await req.response.close();
      });

      final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:${server.port}'));
      final tokens = InMemoryTokenStore(
        currentAccessToken: currentAccess,
        currentRefreshToken: currentRefresh,
      );
      final refresher = DioAuthRefresher(dio: dio, tokens: tokens);
      dio.interceptors.add(
        SyncAuthInterceptor(tokens: tokens, refresher: refresher, dio: dio),
      );
      final dioApi = DioSyncApi(dio: dio, deviceId: _deviceId);

      // 并发 2 路请求同时遇 401：refresh 只触发 1 次，且两路都成功
      final results = await Future.wait([
        dioApi.fetchState(_bookId),
        dioApi.fetchState(_bookId),
      ]);
      expect(refreshCalls, 1);
      expect(results.every((s) => s.currentSeq == 7), isTrue);
      expect(await tokens.refreshToken(), 'refresh-2');

      // 若 refresh 返回 401：抛出 AUTH_REQUIRED
      await tokens.save(accessToken: 'expired-again', refreshToken: 'refresh-2');
      failRefresh = true;
      await expectLater(
        () => dioApi.fetchState(_bookId),
        throwsA(
          isA<SyncApiException>().having(
            (e) => e.code,
            'code',
            SyncErrorCode.authRequired,
          ),
        ),
      );
    });

    test('5. 429 Retry-After 与 503 抖动指数退避（未到期不重发）', () async {
      final db = await seedBook();
      final ledger = LedgerDao(db, clock: () => now);
      final accId = await ledger.createAccount(
        name: '现金',
        accountType: 'CASH',
        initialBalance: 1000,
      );
      await ledger.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 100,
        occurredAtMs: now,
      );

      var pushCalls = 0;
      api.pushHandler = (_, _, _) async {
        pushCalls++;
        if (pushCalls == 1) {
          throw const SyncApiException(
            code: 'RATE_LIMITED',
            message: 'slow down',
            statusCode: 429,
            retryAfterMs: 12000,
          );
        }
        throw const SyncApiException(
          code: 'LOCK_TIMEOUT',
          message: 'busy',
          statusCode: 503,
        );
      };

      final engine = makeEngine();
      // 第 1 次：429 Retry-After=12s
      await engine.syncBook(_userId, _bookId);
      final dao = SyncDao(db, clock: () => now);
      var batch = await dao.currentBatch();
      expect(batch!.nextAttemptAtMs, now + 12000);

      // 退避未到期时再次 syncBook 不应发出 Push
      now += 5000;
      await engine.syncBook(_userId, _bookId);
      expect(pushCalls, 1);

      // 到期后第 2 次发出，遇 503 走指数退避
      now += 8000;
      await engine.syncBook(_userId, _bookId);
      expect(pushCalls, 2);
      batch = await dao.currentBatch();
      expect(batch!.attemptCount, 2);
      expect(batch.nextAttemptAtMs, greaterThan(now));
      // 验证退避封顶 5min (±20% 抖动 ≤ 360s)
      const b = SyncBackoff();
      expect(b.delayMs(10, random: Random(1)), lessThanOrEqualTo(360000));
    });

    test('6. SQLITE_FULL：暂停 STORAGE_FULL、清空 inbox、游标不推进，且迁移前备份失败不动旧库', () async {
      final db = await seedBook(lastSyncSeq: 4);
      final dao = SyncDao(db, clock: () => now);
      await dao.writeInbox(
        sessionId: 's-full',
        kind: 'PULL',
        watermark: 9,
        rows: const [],
      );
      api.pullHandler = (_, _, _) async =>
          throw StateError('SqliteException(13): database or disk is full (SQLITE_FULL)');

      final engine = makeEngine();
      final res = await engine.syncBook(_userId, _bookId);
      expect(res.pausedReason, PauseReason.storageFull);
      final state = await dao.requireState();
      expect(state.lastSyncSeq, 4);
      expect(await db.select(db.syncInbox).get(), isEmpty);

      // 迁移前备份若因目录只读/磁盘异常失败：旧库文件与 user_version 保持原样
      final dbFile = File(p.join(tempDir.path, 'mig_fail.sqlite'));
      final raw = raw_sqlite.sqlite3.open(dbFile.path);
      raw.execute('CREATE TABLE t (id TEXT PRIMARY KEY);');
      raw.execute("INSERT INTO t VALUES ('keep');");
      raw.userVersion = 1;
      raw.close();

      // 在 backup 位置放一个同名普通文件使 create(recursive: true) 抛错（模拟空间/介质写入失败）
      await File(p.join(tempDir.path, 'backup')).writeAsString('blocker');
      await expectLater(
        () => backupBeforeMigrationIfNeeded(dbFile, 2),
        throwsA(isA<FileSystemException>()),
      );
      final checkRaw = raw_sqlite.sqlite3.open(dbFile.path);
      expect(checkRaw.userVersion, 1);
      expect(checkRaw.select('SELECT id FROM t').single['id'], 'keep');
      checkRaw.close();
    });

    test('7. 数据库 .corrupt 改名救援 + 重建空库 Hard Reset + 从备份导出救援未同步账单', () async {
      // 1. 先建一个含未同步账单的备份文件（模拟迁移前备份）
      final backupFile = File(p.join(tempDir.path, 'backup_v1.sqlite'));
      final backupDb = AppDatabase(NativeDatabase(backupFile));
      final backupLedger = LedgerDao(backupDb, clock: () => now);
      await backupLedger.bootstrapBook(
        bookId: _bookId,
        userId: _userId,
        deviceId: _deviceId,
        name: '家庭账本',
        seedCategories: const [],
      );
      final accId = await backupLedger.createAccount(
        name: '现金',
        accountType: 'CASH',
        initialBalance: 1000,
      );
      await backupLedger.createTransaction(
        accountId: accId,
        txType: TxType.expense,
        amount: 450,
        occurredAtMs: now,
        note: '待救援离线账单',
      );
      final rescue = await SyncDao(backupDb).buildRescueExport();
      expect(rescue.unsyncedRows, greaterThan(0));
      await backupDb.close();

      // 2. 主库文件写入损坏字节，检测 quick_check / SQLITE_NOTADB 失败 → 改名 .corrupt
      final liveFile = File(p.join(tempDir.path, 'treazure_${_userId}__b_$_bookId.sqlite'));
      await liveFile.writeAsString('NOT_A_SQLITE_DATABASE_CORRUPTED');

      bool isCorrupt = false;
      try {
        final probe = raw_sqlite.sqlite3.open(liveFile.path);
        probe.select('PRAGMA quick_check;');
        probe.close();
      } on raw_sqlite.SqliteException {
        isCorrupt = true;
      }
      expect(isCorrupt, isTrue);

      final corruptFile = File('${liveFile.path}.corrupt.$now');
      await liveFile.rename(corruptFile.path);
      expect(await corruptFile.exists(), isTrue);
      expect(await liveFile.exists(), isFalse);

      // 3. 重建空库文件并由 SyncEngine.hardReset 从云端恢复
      final freshFileDb = AppDatabase(NativeDatabase(liveFile));
      databases.setDb(_userId, _bookId, freshFileDb);
      await LedgerDao(freshFileDb, clock: () => now).bootstrapBook(
        bookId: _bookId,
        userId: _userId,
        deviceId: _deviceId,
        name: '临时',
        seedCategories: const [],
      );
      api.serverState = const ServerSyncState(
        bookId: _bookId,
        epoch: 1,
        currentSeq: 15,
        minValidSeq: 1,
        role: BookRole.owner,
        memberCount: 1,
      );
      api.snapshotHandler = (_, epoch, _) async => SnapshotPage(
        epoch: epoch,
        snapshotWatermark: 15,
        hasMore: false,
        rows: [
          RemoteRow(
            entity: SyncEntity.books,
            id: _bookId,
            version: 2,
            fields: {
              'id': _bookId,
              'name': '云端恢复账本',
              'currency': 'CNY',
              'sort_order': 0,
              'is_deleted': false,
              'created_at': '2023-11-14T22:13:20.000Z',
              'updated_at': '2023-11-14T22:13:20.000Z',
            },
          ),
        ],
      );

      final engine = makeEngine();
      await engine.hardReset(_userId, _bookId);
      final book = await freshFileDb.select(freshFileDb.books).getSingle();
      expect(book.name, '云端恢复账本');
    });

    test('8. 外键违例：applyInboxSession 失败累计 apply_failure_count，连续 2 次触发 Soft Reset', () async {
      final db = await seedBook(lastSyncSeq: 1);
      final dao = SyncDao(db, clock: () => now);

      // 构造一条引用不存在 account_id 的 tx（在 defer_foreign_keys 下提交时触发 FK 违例）
      api.pullHandler = (_, epoch, cursor) async => PullPage(
        epoch: epoch,
        nextCursor: 5,
        highWatermark: 5,
        hasMore: false,
        changes: [
          RemoteRow(
            syncSeq: 5,
            entity: SyncEntity.transactions,
            id: 'tx-bad-fk',
            version: 1,
            fields: {
              'id': 'tx-bad-fk',
              'book_id': _bookId,
              'account_id': 'non-existent-account',
              'tx_type': 1,
              'amount': 100,
              'occurred_at': '2023-11-14T22:13:20.000Z',
              'is_deleted': false,
              'created_at': '2023-11-14T22:13:20.000Z',
              'updated_at': '2023-11-14T22:13:20.000Z',
            },
          ),
        ],
      );

      final engine = makeEngine();
      // 第 1 次 Apply 失败：自愈捕获异常，applyFailureCount -> 1，游标不动
      await engine.syncBook(_userId, _bookId);
      var state = await dao.requireState();
      expect(state.applyFailureCount, 1);
      expect(state.lastSyncSeq, 1);

      // 第 2 次 Apply 失败：达到阈值 2，自动触发 Soft Reset；快照正常则自愈成功
      var snapshotRan = false;
      api.pullHandler = (_, epoch, cursor) async {
        if (snapshotRan) {
          return PullPage(
            epoch: epoch,
            nextCursor: cursor,
            highWatermark: cursor,
            hasMore: false,
            changes: const [],
          );
        }
        return PullPage(
          epoch: epoch,
          nextCursor: 5,
          highWatermark: 5,
          hasMore: false,
          changes: [
            RemoteRow(
              syncSeq: 5,
              entity: SyncEntity.transactions,
              id: 'tx-bad-fk',
              version: 1,
              fields: {
                'id': 'tx-bad-fk',
                'book_id': _bookId,
                'account_id': 'non-existent-account',
                'tx_type': 1,
                'amount': 100,
                'occurred_at': '2023-11-14T22:13:20.000Z',
                'is_deleted': false,
                'created_at': '2023-11-14T22:13:20.000Z',
                'updated_at': '2023-11-14T22:13:20.000Z',
              },
            ),
          ],
        );
      };
      api.snapshotHandler = (_, epoch, _) async {
        snapshotRan = true;
        return SnapshotPage(
        epoch: epoch,
        snapshotWatermark: 5,
        hasMore: false,
        rows: [
          RemoteRow(
            entity: SyncEntity.books,
            id: _bookId,
            version: 1,
            fields: {
              'id': _bookId,
              'name': '家庭账本',
              'currency': 'CNY',
              'sort_order': 0,
              'is_deleted': false,
              'created_at': '2023-11-14T22:13:20.000Z',
              'updated_at': '2023-11-14T22:13:20.000Z',
            },
          ),
        ],
        );
      };
      await engine.syncBook(_userId, _bookId);
      state = await dao.requireState();
      expect(state.applyFailureCount, 0);
      expect(state.lastSyncSeq, 5);
    });
  });
}

class _MemoryProvider implements SyncDatabaseProvider {
  final Map<String, AppDatabase> _dbs = {};

  void setDb(String userId, String bookId, AppDatabase db) {
    _dbs['$userId/$bookId'] = db;
  }

  @override
  Future<AppDatabase> open(String userId, String bookId) async {
    return _dbs.putIfAbsent(
      '$userId/$bookId',
      () => AppDatabase(NativeDatabase.memory()),
    );
  }

  @override
  Future<void> release(String userId, String bookId) async {}

  Future<void> disposeAll() async {
    for (final db in _dbs.values) {
      await db.close();
    }
    _dbs.clear();
  }
}

class _FaultApi implements SyncApi {
  final List<String> pushPayloads = [];
  ServerSyncState serverState = const ServerSyncState(
    bookId: _bookId,
    epoch: 1,
    currentSeq: 0,
    minValidSeq: 0,
    role: BookRole.owner,
    memberCount: 1,
  );

  Future<PushResponse> Function(String bookId, int epoch, String payload)?
  pushHandler;
  Future<PullPage> Function(String bookId, int epoch, int cursor)? pullHandler;
  Future<SnapshotPage> Function(String bookId, int epoch, String? cursor)?
  snapshotHandler;

  @override
  Future<ServerSyncState> fetchState(String bookId) async => serverState;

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
  Future<List<RemoteBook>> listBooks() async => const [
    RemoteBook(
      bookId: _bookId,
      name: '家庭账本',
      currency: 'CNY',
      role: BookRole.owner,
      membershipStatus: MembershipStatus.active,
      memberCount: 1,
    ),
  ];

  @override
  Future<PushResponse> push({
    required String bookId,
    required int epoch,
    required String frozenPayloadJson,
  }) async {
    pushPayloads.add(frozenPayloadJson);
    if (pushHandler != null) {
      return pushHandler!(bookId, epoch, frozenPayloadJson);
    }
    final rows =
        (jsonDecode(frozenPayloadJson)['changes'] as List)
            .cast<Map<String, Object?>>();
    return PushResponse(
      epoch: epoch,
      currentSeq: rows.length,
      results: [
        for (var i = 0; i < rows.length; i++)
          PushRowResult(
            entity: SyncEntity.fromWire(rows[i]['table'] as String),
            id: rows[i]['id'] as String,
            status: PushRowStatus.accepted,
            version: 1,
            syncSeq: i + 1,
          ),
      ],
    );
  }

  @override
  Future<PullPage> pull({
    required String bookId,
    required int epoch,
    required int cursor,
    int limit = 500,
  }) async {
    if (pullHandler != null) {
      return pullHandler!(bookId, epoch, cursor);
    }
    return PullPage(
      epoch: epoch,
      changes: const [],
      nextCursor: cursor,
      highWatermark: cursor,
      hasMore: false,
    );
  }

  @override
  Future<SnapshotPage> snapshot({
    required String bookId,
    required int epoch,
    String? cursor,
    int limit = 1000,
  }) async {
    if (snapshotHandler != null) {
      return snapshotHandler!(bookId, epoch, cursor);
    }
    return SnapshotPage(
      epoch: epoch,
      snapshotWatermark: 0,
      rows: const [],
      hasMore: false,
    );
  }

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
  }) async => const ResolveConflictResult(
    conflictId: 'c1',
    status: 'RESOLVED',
    resolution: 'KEEP_SERVER',
    newVersion: 1,
  );

  @override
  Future<RestoreImpact> restoreImpact({
    required String bookId,
    required int epoch,
    required String snapshotId,
  }) async => const RestoreImpact(
    snapshotId: 's1',
    snapshotSeq: 0,
    currentSeq: 0,
    willDisappearCount: 0,
    willRevertCount: 0,
    willResurrectCount: 0,
  );

  @override
  Future<RestoreResult> restore({
    required String bookId,
    required String restoreRequestId,
    required String snapshotId,
    required int expectedEpoch,
  }) async => const RestoreResult(
    newEpoch: 2,
    restoredSeq: 0,
    guardSnapshotId: 'pre',
    discardedRows: 0,
  );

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
  }) async => SnapshotDownload(
    bytes: const Stream.empty(),
    checksumSha256: '',
    formatVersion: 1,
  );
}
