/// F27 个人资料 PATCH 客户端接线测试。
///
/// 覆盖：
/// - `DioAuthBookApi.updateProfile`：PATCH `/api/v1/auth/me`、snake_case 请求体、
///   与 GET /me 同构的响应解析、错误走 `SyncApiException` 通道；
/// - `TreazureController.updateProfile`：成功后刷新会话缓存并持久化；
///   API 未实现 `ProfileUpdateApi` 时抛友好异常；
/// - 个人资料弹层：无改动禁用保存、有改动启用、成功关闭弹层并 Toast、
///   失败弹层内人性化报错且不关闭。
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:treazure/app/treazure_controller.dart';
import 'package:treazure/core/logging/structured_log.dart';
import 'package:treazure/data/local/app_database.dart';
import 'package:treazure/data/local/connection/connection_manager.dart';
import 'package:treazure/data/local/registry_database.dart';
import 'package:treazure/data/local/session_storage.dart';
import 'package:treazure/data/remote/dio_auth_book_api.dart';
import 'package:treazure/data/sync/sync_engine.dart';
import 'package:treazure/domain/sync/auth_models.dart';
import 'package:treazure/domain/sync/sync_api.dart';
import 'package:treazure/domain/sync/sync_models.dart';
import 'package:treazure/ui/pages/profile_mine_page.dart';
import 'package:treazure/ui/theme/treazure_theme.dart';
import 'package:treazure/ui/widgets/tactile_components.dart';

// ---------------------------------------------------------------------------
// DioAuthBookApi.updateProfile：HTTP 契约
// ---------------------------------------------------------------------------

class _CaptureAdapter implements HttpClientAdapter {
  _CaptureAdapter(this._responder);

  final ResponseBody Function(RequestOptions options) _responder;
  RequestOptions? lastOptions;
  String? lastBody;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastOptions = options;
    if (requestStream != null) {
      final chunks = <int>[];
      await for (final chunk in requestStream) {
        chunks.addAll(chunk);
      }
      lastBody = utf8.decode(chunks);
    }
    return _responder(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(Object? body, int status) {
  return ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

({DioAuthBookApi api, _CaptureAdapter adapter}) _buildApi(
  ResponseBody Function(RequestOptions options) responder,
) {
  final adapter = _CaptureAdapter(responder);
  final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:18080'));
  dio.httpClientAdapter = adapter;
  return (
    api: DioAuthBookApi(dio: dio, deviceId: 'dev-profile-update'),
    adapter: adapter,
  );
}

void main() {
  group('DioAuthBookApi.updateProfile', () {
    test('PATCH /api/v1/auth/me：snake_case 请求体、trim、响应与 GET /me 同构解析', () async {
      final env = _buildApi(
        (_) => _jsonResponse({
          'user_id': 'user-1',
          'username': 'xiaohei',
          'display_name': '新昵称',
          'avatar_key': 'cat',
        }, 200),
      );

      final profile = await env.api.updateProfile(
        displayName: '  新昵称  ',
        avatarKey: 'cat',
      );

      expect(env.adapter.lastOptions?.method.toUpperCase(), 'PATCH');
      expect(env.adapter.lastOptions?.uri.path, '/api/v1/auth/me');
      expect(
        jsonDecode(env.adapter.lastBody!),
        {'display_name': '新昵称', 'avatar_key': 'cat'},
      );
      expect(profile.userId, 'user-1');
      expect(profile.username, 'xiaohei');
      expect(profile.displayName, '新昵称');
      expect(profile.avatarKey, 'cat');
    });

    test('只发送提供的字段；avatarKey 单独提交时不带 display_name', () async {
      final env = _buildApi(
        (_) => _jsonResponse({
          'user_id': 'user-1',
          'username': 'xiaohei',
          'display_name': '罗小黑',
          'avatar_key': 'fox',
        }, 200),
      );

      final profile = await env.api.updateProfile(avatarKey: 'fox');

      expect(
        jsonDecode(env.adapter.lastBody!),
        {'avatar_key': 'fox'},
      );
      expect(profile.avatarKey, 'fox');
      expect(profile.displayName, '罗小黑');
    });

    test('400 VALIDATION_FAILED 走 SyncApiException 通道', () async {
      final env = _buildApi(
        (_) => _jsonResponse(
          {'code': 'VALIDATION_FAILED', 'message': 'displayName 长度 1–64'},
          400,
        ),
      );

      await expectLater(
        env.api.updateProfile(displayName: ''),
        throwsA(
          isA<SyncApiException>()
              .having((e) => e.code, 'code', 'VALIDATION_FAILED')
              .having((e) => e.message, 'message', 'displayName 长度 1–64')
              .having((e) => e.statusCode, 'statusCode', 400),
        ),
      );
    });

    test('401 UNAUTHORIZED 走 SyncApiException 通道', () async {
      final env = _buildApi(
        (_) => _jsonResponse({'code': 'UNAUTHORIZED', 'message': '未登录'}, 401),
      );

      await expectLater(
        env.api.updateProfile(displayName: '新昵称'),
        throwsA(
          isA<SyncApiException>()
              .having((e) => e.code, 'code', 'UNAUTHORIZED')
              .having((e) => e.statusCode, 'statusCode', 401),
        ),
      );
    });
  });

  group('TreazureController.updateProfile', () {
    test('API 未实现 ProfileUpdateApi 时抛 UNAVAILABLE SyncApiException', () async {
      final env = await _buildEnv(authBookApi: _PlainAuthApi());
      addTearDown(() async {
        env.controller.dispose();
        await env.manager.closeAll();
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });

      await expectLater(
        () => env.controller.updateProfile(displayName: '新昵称'),
        throwsA(
          isA<SyncApiException>()
              .having((e) => e.code, 'code', 'UNAVAILABLE'),
        ),
      );
    });
  });

  group('个人资料弹层（F27）', () {
    testWidgets('无改动禁用保存；改动后启用；成功刷新本地资料、持久化并关闭弹层', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 869);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final env = await tester.runAsync(() => _buildEnv());
      if (env == null) fail('init failed');
      addTearDown(() async {
        await tester.runAsync(() async {
          env.controller.dispose();
          await env.manager.closeAll();
        });
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });
      final authApi = env.authApi as _FakeProfileAuthApi;

      await tester.pumpWidget(
        _wrapApp(ProfileMinePage(controller: env.controller)),
      );
      await tester.pump();

      await tester.tap(find.byKey(const Key('mine_identity_header')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('mine_profile_sheet')), findsOneWidget);

      final nameField = find.byKey(
        const Key('mine_profile_display_name_field'),
      );
      TactileButton saveButton() => tester.widget(
        find.byKey(const Key('mine_profile_save_button')),
      );

      // 初始无改动：禁用
      expect(saveButton().onPressed, isNull);
      // trim 后与原昵称相同：仍禁用
      await tester.enterText(nameField, '  罗小黑  ');
      await tester.pump();
      expect(saveButton().onPressed, isNull);
      // 清空：禁用
      await tester.enterText(nameField, '   ');
      await tester.pump();
      expect(saveButton().onPressed, isNull);

      // 有改动：启用
      authApi.onUpdate = (displayName, avatarKey) => RemoteProfile(
        userId: 'user-1',
        username: 'xiaohei',
        displayName: displayName ?? '',
        avatarKey: avatarKey,
      );
      await tester.enterText(nameField, '  小黑  ');
      await tester.pump();
      expect(saveButton().onPressed, isNotNull);

      await tester.tap(find.byKey(const Key('mine_profile_save_button')));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('昵称已保存到云端'), findsOneWidget);
      await tester.pumpAndSettle();

      // 成功：关闭弹层、刷新本地 profile 状态
      expect(find.byKey(const Key('mine_profile_sheet')), findsNothing);
      expect(env.controller.currentDisplayName, '小黑');
      expect(env.controller.authSession?.displayName, '小黑');
      // Token 等其他凭据保持不变
      expect(env.controller.authSession?.accessToken, 'token-a');
      expect(env.controller.authSession?.refreshToken, 'token-r');
      expect(authApi.calls, hasLength(1));
      expect(authApi.calls.single.displayName, '小黑');
      expect(authApi.calls.single.avatarKey, isNull);
      // 会话缓存已持久化
      await tester.runAsync(() async {
        final snapshot = await env.tokenStore.snapshot();
        expect(snapshot.auth?.displayName, '小黑');
      });
      expect(tester.takeException(), isNull);
    });

    testWidgets('保存失败：弹层内人性化报错、不关闭、本地资料不变、可重试', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 869);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final env = await tester.runAsync(() => _buildEnv());
      if (env == null) fail('init failed');
      addTearDown(() async {
        await tester.runAsync(() async {
          env.controller.dispose();
          await env.manager.closeAll();
        });
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });
      final authApi = env.authApi as _FakeProfileAuthApi;

      await tester.pumpWidget(
        _wrapApp(ProfileMinePage(controller: env.controller)),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('mine_identity_header')));
      await tester.pumpAndSettle();

      final nameField = find.byKey(
        const Key('mine_profile_display_name_field'),
      );
      authApi.onUpdate = (_, _) => throw const SyncApiException(
        code: 'VALIDATION_FAILED',
        message: 'displayName 长度 1–64',
      );
      await tester.enterText(nameField, '新昵称');
      await tester.pump();
      await tester.tap(find.byKey(const Key('mine_profile_save_button')));
      await tester.pump();
      await tester.pumpAndSettle();

      // 失败：弹层保持打开，展示人性化错误，无成功 Toast
      expect(find.byKey(const Key('mine_profile_sheet')), findsOneWidget);
      expect(find.text('displayName 长度 1–64'), findsOneWidget);
      expect(find.text('昵称已保存到云端'), findsNothing);
      expect(env.controller.currentDisplayName, '罗小黑');
      expect(authApi.calls, hasLength(1));
      // 保存按钮恢复可用，可重试
      final saveButton = tester.widget<TactileButton>(
        find.byKey(const Key('mine_profile_save_button')),
      );
      expect(saveButton.onPressed, isNotNull);

      // 重试成功
      authApi.onUpdate = (displayName, avatarKey) => RemoteProfile(
        userId: 'user-1',
        username: 'xiaohei',
        displayName: displayName ?? '',
        avatarKey: avatarKey,
      );
      await tester.tap(find.byKey(const Key('mine_profile_save_button')));
      await tester.pump();
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('mine_profile_sheet')), findsNothing);
      expect(env.controller.currentDisplayName, '新昵称');
      expect(authApi.calls, hasLength(2));
      expect(tester.takeException(), isNull);
    });
  });
}

// ---------------------------------------------------------------------------
// 测试环境
// ---------------------------------------------------------------------------

Widget _wrapApp(Widget home) {
  return MaterialApp(
    theme: buildTreazureMaterialTheme(TreazureTheme.light),
    home: home,
  );
}

class _MemDbManager extends LocalDatabaseManager {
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
  Future<void> closeBook(String userId, String bookId) async {}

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

/// 已登录、无账本的最小环境：资料弹层不依赖账本。
Future<
  ({
    TreazureController controller,
    _MemDbManager manager,
    AuthBookApi authApi,
    PersistentSyncTokenStore tokenStore,
    Directory dir,
  })
>
_buildEnv({AuthBookApi? authBookApi}) async {
  final dir = Directory.systemTemp.createTempSync('treazure_profile_update_');
  final storage = InMemorySessionStorage();
  await storage.save(
    const SessionSnapshot(
      deviceId: 'dev-profile-update',
      auth: AuthSession(
        userId: 'user-1',
        username: 'xiaohei',
        displayName: '罗小黑',
        accessToken: 'token-a',
        refreshToken: 'token-r',
      ),
    ),
  );
  final tokenStore = PersistentSyncTokenStore(storage);
  final manager = _MemDbManager();
  final log = LocalStructuredLog(Directory('${dir.path}/logs'));
  final syncApi = _UnusableSyncApi();
  final api = authBookApi ?? _FakeProfileAuthApi();
  final engine = SyncEngine(
    api: syncApi,
    databases: LocalDatabaseProvider(manager),
    openRegistry: manager.openRegistry,
    log: log,
    deviceId: 'dev-profile-update',
  );
  final controller = TreazureController(
    sessionStorage: storage,
    tokenStore: tokenStore,
    dbManager: manager,
    syncApi: syncApi,
    authBookApi: api,
    syncEngine: engine,
    log: log,
  );
  await controller.initialize(autoSync: false);
  return (
    controller: controller,
    manager: manager,
    authApi: api,
    tokenStore: tokenStore,
    dir: dir,
  );
}

/// 可配置资料更新结果的 AuthBookApi fake。
class _FakeProfileAuthApi implements AuthBookApi, ProfileUpdateApi {
  final List<({String? displayName, String? avatarKey})> calls = [];
  RemoteProfile Function(String? displayName, String? avatarKey)? onUpdate;

  @override
  Future<RemoteProfile> updateProfile({
    String? displayName,
    String? avatarKey,
  }) async {
    calls.add((displayName: displayName, avatarKey: avatarKey));
    final handler = onUpdate;
    if (handler == null) throw StateError('onUpdate 未设置');
    return handler(displayName, avatarKey);
  }

  @override
  Future<AuthSession> register({
    required String username,
    required String password,
    required String displayName,
  }) => throw UnimplementedError();

  @override
  Future<AuthSession> login({
    required String username,
    required String password,
  }) => throw UnimplementedError();

  @override
  Future<void> logout(String? refreshToken) => throw UnimplementedError();

  @override
  Future<void> deleteBook(String bookId) => throw UnimplementedError();

  @override
  Future<void> leaveBook(String bookId) => throw UnimplementedError();

  @override
  Future<void> removeMember({
    required String bookId,
    required String targetUserId,
  }) => throw UnimplementedError();

  @override
  Future<BookInviteInfo> createInvite(String bookId) =>
      throw UnimplementedError();

  @override
  Future<void> revokeInvite({
    required String bookId,
    required String inviteId,
  }) => throw UnimplementedError();

  @override
  Future<AcceptInviteResult> acceptInvite(String code) =>
      throw UnimplementedError();

  @override
  Future<TransferRequestInfo> createTransfer({
    required String bookId,
    required String toUserId,
  }) => throw UnimplementedError();

  @override
  Future<void> acceptTransfer({
    required String bookId,
    required String requestId,
  }) => throw UnimplementedError();

  @override
  Future<void> declineTransfer({
    required String bookId,
    required String requestId,
  }) => throw UnimplementedError();

  @override
  Future<void> cancelTransfer({
    required String bookId,
    required String requestId,
  }) => throw UnimplementedError();

  @override
  Future<RemoteSnapshot> createSnapshot({
    required String bookId,
    required int epoch,
  }) => throw UnimplementedError();

  @override
  Future<RemoteSnapshot> uploadSnapshot({
    required String bookId,
    required int epoch,
    required List<int> bytes,
    required String checksumSha256,
  }) => throw UnimplementedError();
}

/// 只实现 [AuthBookApi]、不实现 ProfileUpdateApi 的 fake（能力分派测试用）。
class _PlainAuthApi implements AuthBookApi {
  @override
  Future<AuthSession> register({
    required String username,
    required String password,
    required String displayName,
  }) => throw UnimplementedError();

  @override
  Future<AuthSession> login({
    required String username,
    required String password,
  }) => throw UnimplementedError();

  @override
  Future<void> logout(String? refreshToken) => throw UnimplementedError();

  @override
  Future<void> deleteBook(String bookId) => throw UnimplementedError();

  @override
  Future<void> leaveBook(String bookId) => throw UnimplementedError();

  @override
  Future<void> removeMember({
    required String bookId,
    required String targetUserId,
  }) => throw UnimplementedError();

  @override
  Future<BookInviteInfo> createInvite(String bookId) =>
      throw UnimplementedError();

  @override
  Future<void> revokeInvite({
    required String bookId,
    required String inviteId,
  }) => throw UnimplementedError();

  @override
  Future<AcceptInviteResult> acceptInvite(String code) =>
      throw UnimplementedError();

  @override
  Future<TransferRequestInfo> createTransfer({
    required String bookId,
    required String toUserId,
  }) => throw UnimplementedError();

  @override
  Future<void> acceptTransfer({
    required String bookId,
    required String requestId,
  }) => throw UnimplementedError();

  @override
  Future<void> declineTransfer({
    required String bookId,
    required String requestId,
  }) => throw UnimplementedError();

  @override
  Future<void> cancelTransfer({
    required String bookId,
    required String requestId,
  }) => throw UnimplementedError();

  @override
  Future<RemoteSnapshot> createSnapshot({
    required String bookId,
    required int epoch,
  }) => throw UnimplementedError();

  @override
  Future<RemoteSnapshot> uploadSnapshot({
    required String bookId,
    required int epoch,
    required List<int> bytes,
    required String checksumSha256,
  }) => throw UnimplementedError();
}

/// 最小环境不触发任何同步网络调用。
class _UnusableSyncApi implements SyncApi {
  @override
  Future<ServerSyncState> fetchState(String bookId) =>
      throw UnimplementedError();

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
  Future<List<RemoteBook>> listBooks() async => const [];

  @override
  Future<PushResponse> push({
    required String bookId,
    required int epoch,
    required String frozenPayloadJson,
  }) => throw UnimplementedError();

  @override
  Future<PullPage> pull({
    required String bookId,
    required int epoch,
    required int cursor,
    int limit = 500,
  }) => throw UnimplementedError();

  @override
  Future<SnapshotPage> snapshot({
    required String bookId,
    required int epoch,
    String? cursor,
    int limit = 1000,
  }) => throw UnimplementedError();

  @override
  Future<List<ServerConflict>> listConflicts({
    required String bookId,
    required int epoch,
    String? status,
    int? changedSinceMs,
  }) => throw UnimplementedError();

  @override
  Future<BookEventPage> listEvents({
    required String bookId,
    required int afterId,
    int limit = 100,
  }) => throw UnimplementedError();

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
  }) => throw UnimplementedError();

  @override
  Future<RestoreResult> restore({
    required String bookId,
    required String restoreRequestId,
    required String snapshotId,
    required int expectedEpoch,
  }) => throw UnimplementedError();

  @override
  Future<List<RemoteSnapshot>> listSnapshots({
    required String bookId,
    required int epoch,
  }) => throw UnimplementedError();

  @override
  Future<SnapshotDownload> downloadSnapshot({
    required String bookId,
    required int epoch,
    required String snapshotId,
  }) => throw UnimplementedError();
}