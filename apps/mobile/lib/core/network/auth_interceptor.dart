import 'package:dio/dio.dart';

import '../storage/secure_store.dart';
import 'session_expiry.dart';

/// 요청에 액세스 토큰을 붙이고, 만료(`AUTH_002`)면 한 번 재발급한 뒤 원래 요청을 다시 보낸다.
///
/// - 같은 세대의 재발급을 공유한다. 한 화면의 요청 취소로 다른 화면의 토큰 갱신이 중단되지 않는다.
/// - 재발급이 `AUTH_004`(만료·이미 쓴 토큰·탈퇴)·`AUTH_008`(다른 기기 로그인)·`AUTH_010`(이용 제한)이거나
///   요청이 `AUTH_001`·`AUTH_003`·`AUTH_010`이면 [SessionExpiry]로 알린다.
///   `AUTH_010`은 응답의 `data`(제한 사유·기간·문의 이메일)를 함께 넘긴다.
///   토큰 삭제와 로그인 화면 이동·안내는 세션 ViewModel과 로그인 화면이 한다.
/// - 재발급이 네트워크 등으로 실패하면 로그아웃하지 않고 원래 오류를 돌려준다.
/// - 재발급·재시도는 이 인터셉터가 없는 [_plainDio]로 보낸다 (재발급 오류가 재귀적으로 재발급을 일으키지 않게 한다).
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required this._store,
    required this._plainDio,
    required this._expiry,
  });

  final SecureStore _store;
  final Dio _plainDio;
  final SessionExpiry _expiry;
  final _refreshes = <int, Future<String?>>{};

  static const refreshPath = '/api/v1/auth/refresh';

  static const sessionGenerationKey = 'auth.sessionGeneration';

  DioException? _interruption(RequestOptions options) {
    if (options.cancelToken?.cancelError case final cancelled?) {
      return cancelled;
    }
    if (options.extra[sessionGenerationKey] == _store.sessionGeneration) {
      return null;
    }
    return DioException.requestCancelled(
      requestOptions: options,
      reason: '세션이 바뀌었습니다.',
    );
  }

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    // 공통 Dio는 이미 호출 시점에 세대를 넣었다. 직접 구성한 Dio도 이후 응답을 추적한다.
    options.extra.putIfAbsent(
      sessionGenerationKey,
      () => _store.sessionGeneration,
    );
    if (_interruption(options) case final cancelled?) {
      return handler.reject(cancelled);
    }
    final accessToken = await _store.withSessionStorage(
      () => _store.read(SecureStore.accessTokenKey),
    );
    if (_interruption(options) case final cancelled?) {
      return handler.reject(cancelled);
    }
    if (accessToken == null) {
      options.headers.remove('Authorization');
    } else {
      options.headers['Authorization'] = 'Bearer $accessToken';
    }
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    if (_interruption(response.requestOptions) case final cancelled?) {
      return handler.reject(cancelled);
    }
    handler.next(response);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    if (_interruption(options) case final cancelled?) {
      return handler.next(cancelled);
    }
    final sentToken = _bearerOf(options);
    if (sentToken == null) return handler.next(err);
    final code = _codeOf(err.response);
    switch (code) {
      case 'AUTH_001' || 'AUTH_003' || 'AUTH_010':
        _expiry.notify(code!, data: _dataOf(err.response));
        return handler.next(err);
      case 'AUTH_002':
        break;
      default:
        return handler.next(err);
    }

    final accessToken = await _tokenForRetry(options, sentToken);
    if (_interruption(options) case final cancelled?) {
      return handler.next(cancelled);
    }
    if (accessToken == null) return handler.next(err);

    options.headers['Authorization'] = 'Bearer $accessToken';
    try {
      final response = await _plainDio.fetch<Object?>(options);
      if (_interruption(options) case final cancelled?) {
        return handler.next(cancelled);
      }
      handler.resolve(response);
    } on DioException catch (retryError) {
      handler.next(_interruption(options) ?? retryError);
    }
  }

  Future<String?> _tokenForRetry(
    RequestOptions options,
    String sentToken,
  ) async {
    final tokens = await _store.withSessionStorage(() async {
      final access = await _store.read(SecureStore.accessTokenKey);
      // 같은 세대에서 토큰이 바뀌었다면 먼저 완료된 재발급 결과를 사용한다.
      final refresh = access == sentToken && _interruption(options) == null
          ? await _store.read(SecureStore.refreshTokenKey)
          : null;
      return (access: access, refresh: refresh);
    });
    if (_interruption(options) != null) return null;
    if (tokens.access != sentToken) return tokens.access;
    final refreshToken = tokens.refresh;
    if (refreshToken == null) {
      _expiry.notify('AUTH_004');
      return null;
    }
    final generation = _store.sessionGeneration;
    return _refreshes.putIfAbsent(
      generation,
      () => _refresh(generation, refreshToken).whenComplete(() {
        _refreshes.remove(generation);
      }),
    );
  }

  /// 서버가 refresh token을 한 번만 받으므로, 송신한 뒤에는 화면 요청이 취소돼도 회전을 마친다.
  Future<String?> _refresh(int generation, String refreshToken) async {
    try {
      final response = await _plainDio.post<Object?>(
        refreshPath,
        data: {'refreshToken': refreshToken},
      );
      if (generation != _store.sessionGeneration) return null;
      if (response.data
          case {
            'data': {
              'accessToken': final String accessToken,
              'refreshToken': final String rotatedRefreshToken,
            },
          }
          when accessToken.trim().isNotEmpty &&
              rotatedRefreshToken.trim().isNotEmpty) {
        return await _store.withSessionStorage(() async {
          if (generation != _store.sessionGeneration) return null;
          // 새 세션의 저장·삭제도 이 큐를 사용하므로 두 쓰기 사이에 끼어들 수 없다.
          await _store.write(SecureStore.refreshTokenKey, rotatedRefreshToken);
          await _store.write(SecureStore.accessTokenKey, accessToken);
          return accessToken;
        });
      }
    } on DioException catch (error) {
      final code = _codeOf(error.response);
      if (generation == _store.sessionGeneration &&
          (code == 'AUTH_004' || code == 'AUTH_008' || code == 'AUTH_010')) {
        _expiry.notify(code!, data: _dataOf(error.response));
      }
    }
    return null;
  }

  static String? _codeOf(Response<Object?>? response) =>
      switch (response?.data) {
        {'code': final String code} => code,
        _ => null,
      };

  static Object? _dataOf(Response<Object?>? response) =>
      switch (response?.data) {
        {'data': final Object? data} => data,
        _ => null,
      };

  static String? _bearerOf(RequestOptions options) =>
      switch (options.headers['Authorization']) {
        final String header when header.startsWith('Bearer ') =>
          header.substring(7),
        _ => null,
      };
}
