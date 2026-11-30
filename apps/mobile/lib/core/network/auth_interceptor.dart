import 'package:dio/dio.dart';

import '../storage/secure_store.dart';
import 'session_expiry.dart';

/// 요청에 액세스 토큰을 붙이고, 만료(`AUTH_002`)면 한 번 재발급한 뒤 원래 요청을 다시 보낸다.
///
/// - [QueuedInterceptor]라 여러 요청이 동시에 `AUTH_002`를 받아도 재발급은 한 번만 나간다.
///   뒤 요청은 저장된 토큰이 이미 바뀐 것을 보고 재발급 없이 새 토큰으로 다시 보낸다.
/// - 재발급이 `AUTH_004`(만료·이미 쓴 토큰·다른 기기 로그인)이거나 요청이 `AUTH_001`·`AUTH_003`이면
///   [SessionExpiry]로 알린다. 토큰 삭제와 로그인 화면 이동은 세션 ViewModel이 한다.
/// - 재발급이 네트워크 등으로 실패하면 로그아웃하지 않고 원래 오류를 돌려준다.
/// - 재발급·재시도는 이 인터셉터가 없는 [_plainDio]로 보낸다 (같은 Dio로 보내면 큐가 막힌다).
class AuthInterceptor extends QueuedInterceptor {
  AuthInterceptor({
    required this._store,
    required this._plainDio,
    required this._expiry,
  });

  final SecureStore _store;
  final Dio _plainDio;
  final SessionExpiry _expiry;

  static const refreshPath = '/api/v1/auth/refresh';

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.cancelToken?.cancelError case final cancellation?) {
      return handler.reject(cancellation);
    }
    final accessToken = await _store.read(SecureStore.accessTokenKey);
    if (options.cancelToken?.cancelError case final cancellation?) {
      return handler.reject(cancellation);
    }
    if (accessToken != null) {
      options.headers['Authorization'] = 'Bearer $accessToken';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final cancelToken = err.requestOptions.cancelToken;
    if (cancelToken?.cancelError case final cancellation?) {
      return handler.next(cancellation);
    }
    switch (_codeOf(err.response)) {
      case 'AUTH_001' || 'AUTH_003':
        _expiry.notify(_codeOf(err.response)!);
        return handler.next(err);
      case 'AUTH_002':
        break;
      default:
        return handler.next(err);
    }

    final sentToken = _bearerOf(err.requestOptions);
    var accessToken = await _store.read(SecureStore.accessTokenKey);
    if (cancelToken?.cancelError case final cancellation?) {
      return handler.next(cancellation);
    }
    // 앞 요청이 이미 재발급했으면 저장된 토큰이 보낸 토큰과 다르다. 그 토큰으로 다시 보낸다.
    if (accessToken == null || accessToken == sentToken) {
      accessToken = await _refresh(cancelToken);
      if (cancelToken?.cancelError case final cancellation?) {
        return handler.next(cancellation);
      }
      if (accessToken == null) return handler.next(err);
    }

    final options = err.requestOptions;
    options.headers['Authorization'] = 'Bearer $accessToken';
    try {
      final response = await _plainDio.fetch<Object?>(options);
      if (cancelToken?.cancelError case final cancellation?) {
        return handler.next(cancellation);
      }
      handler.resolve(response);
    } on DioException catch (retryError) {
      handler.next(cancelToken?.cancelError ?? retryError);
    }
  }

  /// 새 액세스 토큰. 재발급하지 못하면 null.
  Future<String?> _refresh(CancelToken? cancelToken) async {
    if (cancelToken?.isCancelled ?? false) return null;
    final refreshToken = await _store.read(SecureStore.refreshTokenKey);
    if (cancelToken?.isCancelled ?? false) return null;
    if (refreshToken == null) {
      _expiry.notify('AUTH_004');
      return null;
    }
    try {
      final response = await _plainDio.post<Map<String, dynamic>>(
        refreshPath,
        data: {'refreshToken': refreshToken},
        cancelToken: cancelToken,
      );
      if (cancelToken?.isCancelled ?? false) return null;
      final data = response.data!['data'] as Map<String, dynamic>;
      final accessToken = data['accessToken'] as String;
      // 재발급하면 리프레시 토큰도 바뀐다. 쓴 값은 다시 못 쓰므로 새 값으로 바꿔 둔다.
      await _store.write(
        SecureStore.refreshTokenKey,
        data['refreshToken'] as String,
      );
      if (cancelToken?.isCancelled ?? false) return null;
      await _store.write(SecureStore.accessTokenKey, accessToken);
      if (cancelToken?.isCancelled ?? false) return null;
      return accessToken;
    } on DioException catch (error) {
      if (cancelToken?.isCancelled ?? false) return null;
      if (_codeOf(error.response) == 'AUTH_004') _expiry.notify('AUTH_004');
      return null;
    }
  }

  static String? _codeOf(Response<Object?>? response) =>
      switch (response?.data) {
        {'code': final String code} => code,
        _ => null,
      };

  static String? _bearerOf(RequestOptions options) =>
      switch (options.headers['Authorization']) {
        final String header when header.startsWith('Bearer ') =>
          header.substring(7),
        _ => null,
      };
}
