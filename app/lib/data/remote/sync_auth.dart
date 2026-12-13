/// 访问令牌与单飞刷新（HTTP 层）。实现放在数据层，接口在 `domain/sync/sync_api.dart`。
library;

import 'package:dio/dio.dart';

import '../../domain/sync/pause_reason.dart';
import '../../domain/sync/sync_api.dart';

/// Access Token 注入 + **401 单飞刷新**。
///
/// 401 是瞬时状态：**不落库**。由本拦截器单飞执行一次 Refresh 并重放原请求
/// （Push 仍用原 `batch_id` 与冻结请求体）；只有刷新失败、必须重新登录时，
/// 才把错误换成账号级 `AUTH_REQUIRED` 交给上层。
class SyncAuthInterceptor extends Interceptor {
  SyncAuthInterceptor({
    required this.tokens,
    required this.refresher,
    required this.dio,
  });

  final SyncTokenStore tokens;
  final SyncAuthRefresher refresher;
  final Dio dio;

  static const String _retriedKey = 'treazure.sync.retried';
  static const String skipRefreshKey = 'treazure.sync.skipRefresh';

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.extra[skipRefreshKey] != true) {
      final token = await tokens.accessToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final response = err.response;
    final options = err.requestOptions;
    final isUnauthorized = response?.statusCode == 401;
    final alreadyRetried = options.extra[_retriedKey] == true;
    final skipRefresh = options.extra[skipRefreshKey] == true;

    if (!isUnauthorized || alreadyRetried || skipRefresh) {
      handler.next(err);
      return;
    }

    final refreshed = await refresher.refresh();
    if (!refreshed) {
      handler.reject(
        DioException(
          requestOptions: options,
          response: response,
          error: const SyncApiException(
            code: SyncErrorCode.authRequired,
            message: '登录已过期，请重新登录',
          ),
        ),
      );
      return;
    }

    final token = await tokens.accessToken();
    final retryOptions = options.copyWith(
      headers: {...options.headers, 'Authorization': 'Bearer $token'},
      extra: {...options.extra, _retriedKey: true},
    );
    try {
      final retried = await dio.fetch<dynamic>(retryOptions);
      handler.resolve(retried);
    } on DioException catch (e) {
      handler.next(e);
    }
  }
}

/// `POST /api/v1/auth/refresh`：Refresh Token 轮换。
///
/// **必须单飞**：同一 Refresh Token 并发使用第二次会被服务端判定为泄露，
/// 整条登录会话作废。
class DioAuthRefresher implements SyncAuthRefresher {
  DioAuthRefresher({required this.dio, required this.tokens});

  final Dio dio;
  final SyncTokenStore tokens;

  Future<bool>? _inFlight;

  @override
  Future<bool> refresh() {
    final inFlight = _inFlight;
    if (inFlight != null) return inFlight;
    final future = _doRefresh();
    _inFlight = future;
    return future.whenComplete(() {
      if (identical(_inFlight, future)) _inFlight = null;
    });
  }

  Future<bool> _doRefresh() async {
    final refreshToken = await tokens.refreshToken();
    if (refreshToken == null || refreshToken.isEmpty) return false;
    try {
      final response = await dio.post<dynamic>(
        '/api/v1/auth/refresh',
        data: <String, Object?>{'refresh_token': refreshToken},
        options: Options(extra: const {SyncAuthInterceptor.skipRefreshKey: true}),
      );
      final body = response.data;
      if (body is! Map) return false;
      final access = body['access_token'];
      final next = body['refresh_token'];
      if (access is! String || next is! String) return false;
      await tokens.save(accessToken: access, refreshToken: next);
      return true;
    } on DioException {
      return false;
    }
  }
}

/// 内存令牌存储（应用层可换成安全存储实现）。
class InMemoryTokenStore implements SyncTokenStore {
  InMemoryTokenStore({this.currentAccessToken, this.currentRefreshToken});

  String? currentAccessToken;
  String? currentRefreshToken;

  @override
  Future<String?> accessToken() async => currentAccessToken;

  @override
  Future<String?> refreshToken() async => currentRefreshToken;

  @override
  Future<void> save({
    required String accessToken,
    required String refreshToken,
  }) async {
    currentAccessToken = accessToken;
    currentRefreshToken = refreshToken;
  }

  @override
  Future<void> clear() async {
    currentAccessToken = null;
    currentRefreshToken = null;
  }
}
