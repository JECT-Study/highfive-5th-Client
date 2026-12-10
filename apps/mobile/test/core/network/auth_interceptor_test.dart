import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/network/auth_interceptor.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/core/storage/secure_store.dart';

/// 인증 저장소의 비동기 경계에서 정확히 취소할 수 있게 한다.
class _PausedStore extends SecureStore {
  _PausedStore(this.key, {this.pauseWrite = false})
    : super(const FlutterSecureStorage());

  final String key;
  final bool pauseWrite;
  final entered = Completer<void>();
  final resume = Completer<void>();
  final values = <String, String>{
    SecureStore.accessTokenKey: 'old-access',
    SecureStore.refreshTokenKey: 'old-refresh',
  };
  final writes = <String>[];

  Future<void> _pause(String currentKey) async {
    if (currentKey != key) return;
    if (!entered.isCompleted) entered.complete();
    await resume.future;
  }

  @override
  Future<String?> read(String key) async {
    if (!pauseWrite) await _pause(key);
    return values[key];
  }

  @override
  Future<void> write(String key, String value) async {
    writes.add(key);
    if (pauseWrite) await _pause(key);
    values[key] = value;
  }
}

/// Dio 자체의 조기 취소와 별개로 인증 인터셉터의 늦은 콜백을 관찰한다.
class _ErrorResult extends ErrorInterceptorHandler {
  DioException? error;
  Response<dynamic>? response;

  @override
  void next(DioException err) => error = err;

  @override
  void resolve(Response<dynamic> value) => response = value;
}

class _RequestResult extends RequestInterceptorHandler {
  DioException? error;
  RequestOptions? options;

  @override
  void next(RequestOptions value) => options = value;

  @override
  void reject(DioException err, [bool callFollowingErrorInterceptor = false]) =>
      error = err;
}

DioException _authError(CancelToken token, {String code = 'AUTH_002'}) {
  final options = RequestOptions(
    path: '/me',
    cancelToken: token,
    headers: {'Authorization': 'Bearer old-access'},
    extra: {AuthInterceptor.sessionGenerationKey: 0},
  );
  return DioException.badResponse(
    statusCode: 401,
    requestOptions: options,
    response: Response<Object?>(
      requestOptions: options,
      statusCode: 401,
      data: {'code': code},
    ),
  );
}

/// 재발급 API가 어떻게 답할지.
enum _Refresh { ok, expired, otherDevice, restricted, offline }

/// 이용 제한(`AUTH_010`) 응답의 `data`.
const _restriction = {
  'reason': '욕설',
  'restrictedUntil': '2099-12-10T23:59:59',
  'contactEmail': 'ops@example.com',
};

/// 네트워크 대신 서버처럼 답한다.
/// - `GET /me`: `new-access`면 200, 아니면 [meError] 코드로 401 (`AUTH_010`은 제한 정보와 403).
/// - `POST /api/v1/auth/refresh`: [refresh]대로 답하고 호출 수를 센다.
class _FakeServer implements HttpClientAdapter {
  _FakeServer({this.refresh = _Refresh.ok, this.meError = 'AUTH_002'});

  final _Refresh refresh;
  final String meError;
  int refreshCalls = 0;
  final meTokens = <String?>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.path == AuthInterceptor.refreshPath) {
      refreshCalls++;
      return switch (refresh) {
        _Refresh.ok => _json(200, {
          'code': 'COMMON_000',
          'data': {'accessToken': 'new-access', 'refreshToken': 'new-refresh'},
        }),
        _Refresh.expired => _json(401, {'code': 'AUTH_004'}),
        _Refresh.otherDevice => _json(401, {'code': 'AUTH_008'}),
        _Refresh.restricted => _json(403, {
          'code': 'AUTH_010',
          'data': _restriction,
        }),
        _Refresh.offline => throw DioException.connectionError(
          requestOptions: options,
          reason: 'offline',
        ),
      };
    }
    final token = options.headers['Authorization'] as String?;
    meTokens.add(token);
    return token == 'Bearer new-access'
        ? _json(200, {'code': 'COMMON_000', 'data': 'me'})
        : meError == 'AUTH_010'
        ? _json(403, {'code': meError, 'data': _restriction})
        : _json(401, {'code': meError});
  }

  static ResponseBody _json(int status, Map<String, Object?> body) =>
      ResponseBody.fromString(
        jsonEncode(body),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  void close({bool force = false}) {}
}

/// 앱과 같은 구성: 인터셉터가 붙은 Dio + 재발급·재시도용 Dio (같은 가짜 서버).
({Dio dio, SecureStore store, List<String> expired}) _setUp(
  _FakeServer server, {
  Map<String, String> stored = const {
    SecureStore.accessTokenKey: 'old-access',
    SecureStore.refreshTokenKey: 'old-refresh',
  },
}) {
  FlutterSecureStorage.setMockInitialValues(Map.of(stored));
  final store = SecureStore(const FlutterSecureStorage());
  final expiry = SessionExpiry();
  final expired = <String>[];
  final subscription = expiry.stream.listen(expired.add);
  addTearDown(subscription.cancel);

  Dio newDio() =>
      Dio(BaseOptions(baseUrl: 'https://api.test'))..httpClientAdapter = server;
  final dio = newDio()
    ..interceptors.add(
      AuthInterceptor(store: store, plainDio: newDio(), expiry: expiry),
    );
  return (dio: dio, store: store, expired: expired);
}

/// [_setUp]과 같은 구성에서 세션 종료 코드와 함께 넘긴 `data`까지 기록한다.
({Dio dio, List<SessionEnd> ends}) _setUpEnds(_FakeServer server) {
  FlutterSecureStorage.setMockInitialValues({
    SecureStore.accessTokenKey: 'old-access',
    SecureStore.refreshTokenKey: 'old-refresh',
  });
  final store = SecureStore(const FlutterSecureStorage());
  final expiry = SessionExpiry();
  final ends = <SessionEnd>[];
  final subscription = expiry.ends.listen(ends.add);
  addTearDown(subscription.cancel);
  Dio newDio() =>
      Dio(BaseOptions(baseUrl: 'https://api.test'))..httpClientAdapter = server;
  final dio = newDio()
    ..interceptors.add(
      AuthInterceptor(store: store, plainDio: newDio(), expiry: expiry),
    );
  return (dio: dio, ends: ends);
}

void main() {
  test('요청 토큰 읽기 중 취소되면 새로 읽은 인증 헤더를 적용하지 않는다', () async {
    final store = _PausedStore(SecureStore.accessTokenKey);
    final interceptor = AuthInterceptor(
      store: store,
      plainDio: Dio(),
      expiry: SessionExpiry(),
    );
    final token = CancelToken();
    final options = RequestOptions(path: '/me', cancelToken: token);
    final result = _RequestResult();
    final handling = interceptor.onRequest(options, result);
    await store.entered.future.timeout(const Duration(seconds: 5));

    token.cancel();
    store.values[SecureStore.accessTokenKey] = 'other-account-access';
    store.resume.complete();
    await handling;

    expect(result.error?.type, DioExceptionType.cancel);
    expect(result.options, isNull);
    expect(options.headers, isNot(contains('Authorization')));
  });

  test('새 계정 토큰 읽기 중 취소된 이전 요청은 새 계정으로 재시도하지 않는다', () async {
    final store = _PausedStore(SecureStore.accessTokenKey);
    final server = _FakeServer();
    final expired = <String>[];
    final expiry = SessionExpiry();
    final subscription = expiry.stream.listen(expired.add);
    addTearDown(subscription.cancel);
    final interceptor = AuthInterceptor(
      store: store,
      plainDio: Dio(BaseOptions(baseUrl: 'https://api.test'))
        ..httpClientAdapter = server,
      expiry: expiry,
    );
    final token = CancelToken();
    final error = _authError(token);
    final result = _ErrorResult();
    final handling = interceptor.onError(error, result);
    await store.entered.future.timeout(const Duration(seconds: 5));

    token.cancel();
    store.values[SecureStore.accessTokenKey] = 'other-account-access';
    store.resume.complete();
    await handling;

    expect(result.error?.type, DioExceptionType.cancel);
    expect(result.response, isNull);
    expect(error.requestOptions.headers['Authorization'], 'Bearer old-access');
    expect(server.meTokens, isEmpty);
    expect(server.refreshCalls, 0);
    expect(store.writes, isEmpty);
    expect(expired, isEmpty);
  });

  test('리프레시 토큰 읽기 중 취소되면 재발급과 만료 알림을 생략한다', () async {
    final store = _PausedStore(SecureStore.refreshTokenKey)
      ..values.remove(SecureStore.refreshTokenKey);
    final server = _FakeServer();
    final expired = <String>[];
    final expiry = SessionExpiry();
    final subscription = expiry.stream.listen(expired.add);
    addTearDown(subscription.cancel);
    final interceptor = AuthInterceptor(
      store: store,
      plainDio: Dio(BaseOptions(baseUrl: 'https://api.test'))
        ..httpClientAdapter = server,
      expiry: expiry,
    );
    final token = CancelToken();
    final result = _ErrorResult();
    final handling = interceptor.onError(_authError(token), result);
    await store.entered.future.timeout(const Duration(seconds: 5));

    token.cancel();
    store.resume.complete();
    await handling;

    expect(result.error?.type, DioExceptionType.cancel);
    expect(server.refreshCalls, 0);
    expect(store.writes, isEmpty);
    expect(expired, isEmpty);
  });

  test('같은 계정에서 요청이 취소돼도 이미 시작한 토큰 회전을 마치고 재시도만 막는다', () async {
    final store = _PausedStore(SecureStore.refreshTokenKey, pauseWrite: true);
    final server = _FakeServer();
    final interceptor = AuthInterceptor(
      store: store,
      plainDio: Dio(BaseOptions(baseUrl: 'https://api.test'))
        ..httpClientAdapter = server,
      expiry: SessionExpiry(),
    );
    final token = CancelToken();
    final result = _ErrorResult();
    final handling = interceptor.onError(_authError(token), result);
    await store.entered.future.timeout(const Duration(seconds: 5));

    token.cancel();
    store.resume.complete();
    await handling;

    expect(result.error?.type, DioExceptionType.cancel);
    expect(server.refreshCalls, 1);
    expect(server.meTokens, isEmpty);
    expect(store.writes, [
      SecureStore.refreshTokenKey,
      SecureStore.accessTokenKey,
    ]);
    expect(store.values[SecureStore.accessTokenKey], 'new-access');
    expect(store.values[SecureStore.refreshTokenKey], 'new-refresh');
  });

  for (final code in ['AUTH_001', 'AUTH_003']) {
    test('이미 취소된 요청의 $code는 세션 만료를 알리지 않는다', () async {
      final store = _PausedStore(SecureStore.accessTokenKey);
      final expiry = SessionExpiry();
      final expired = <String>[];
      final subscription = expiry.stream.listen(expired.add);
      addTearDown(subscription.cancel);
      final interceptor = AuthInterceptor(
        store: store,
        plainDio: Dio(),
        expiry: expiry,
      );
      final token = CancelToken()..cancel();
      final result = _ErrorResult();

      await interceptor.onError(_authError(token, code: code), result);

      expect(result.error?.type, DioExceptionType.cancel);
      expect(expired, isEmpty);
      expect(store.entered.isCompleted, isFalse);
    });
  }

  test('저장된 액세스 토큰을 Bearer 헤더로 붙인다', () async {
    final server = _FakeServer();
    final (:dio, store: _, expired: _) = _setUp(
      server,
      stored: {SecureStore.accessTokenKey: 'new-access'},
    );

    await dio.get<Object?>('/me');

    expect(server.meTokens, ['Bearer new-access']);
  });

  test('AUTH_002면 한 번 재발급하고 두 토큰을 저장한 뒤 새 토큰으로 다시 보낸다', () async {
    final server = _FakeServer();
    final (:dio, :store, :expired) = _setUp(server);

    final response = await dio.get<Map<String, dynamic>>('/me');

    expect(response.data?['data'], 'me');
    expect(server.refreshCalls, 1);
    expect(server.meTokens, ['Bearer old-access', 'Bearer new-access']);
    expect(await store.read(SecureStore.accessTokenKey), 'new-access');
    expect(await store.read(SecureStore.refreshTokenKey), 'new-refresh');
    expect(expired, isEmpty);
  });

  test('여러 요청이 동시에 AUTH_002를 받아도 재발급은 한 번이다', () async {
    final server = _FakeServer();
    final (:dio, store: _, :expired) = _setUp(server);

    final responses = await Future.wait([
      for (var i = 0; i < 3; i++) dio.get<Map<String, dynamic>>('/me'),
    ]);

    expect(responses.map((r) => r.data?['data']), ['me', 'me', 'me']);
    expect(server.refreshCalls, 1);
    expect(expired, isEmpty);
  });

  test('재발급이 AUTH_004면 세션 만료를 알리고 요청은 실패한다', () async {
    final server = _FakeServer(refresh: _Refresh.expired);
    final (:dio, store: _, :expired) = _setUp(server);

    await expectLater(dio.get<Object?>('/me'), throwsA(isA<DioException>()));

    expect(server.refreshCalls, 1);
    expect(expired, ['AUTH_004']);
  });

  test('재발급이 AUTH_008이면 다른 기기 로그인으로 세션이 끝났다고 알린다', () async {
    final server = _FakeServer(refresh: _Refresh.otherDevice);
    final (:dio, :ends) = _setUpEnds(server);

    await expectLater(dio.get<Object?>('/me'), throwsA(isA<DioException>()));

    expect(server.refreshCalls, 1);
    expect(ends.map((end) => end.code), ['AUTH_008']);
  });

  test('재발급이 AUTH_010이면 제한 정보와 함께 세션이 끝났다고 알린다', () async {
    final server = _FakeServer(refresh: _Refresh.restricted);
    final (:dio, :ends) = _setUpEnds(server);

    await expectLater(dio.get<Object?>('/me'), throwsA(isA<DioException>()));

    expect(ends, hasLength(1));
    expect(ends.single.code, 'AUTH_010');
    expect(ends.single.data, _restriction);
  });

  test('일반 요청이 AUTH_010이면 재발급하지 않고 제한 정보와 함께 알린다', () async {
    final server = _FakeServer(meError: 'AUTH_010');
    final (:dio, :ends) = _setUpEnds(server);

    await expectLater(dio.get<Object?>('/me'), throwsA(isA<DioException>()));

    expect(server.refreshCalls, 0);
    expect(ends.single.code, 'AUTH_010');
    expect(ends.single.data, _restriction);
  });

  test('저장된 리프레시 토큰이 없으면 재발급하지 않고 세션 만료를 알린다', () async {
    final server = _FakeServer();
    final (:dio, store: _, :expired) = _setUp(
      server,
      stored: {SecureStore.accessTokenKey: 'old-access'},
    );

    await expectLater(dio.get<Object?>('/me'), throwsA(isA<DioException>()));

    expect(server.refreshCalls, 0);
    expect(expired, ['AUTH_004']);
  });

  test('AUTH_001·AUTH_003이면 재발급하지 않고 바로 세션 만료를 알린다', () async {
    for (final code in ['AUTH_001', 'AUTH_003']) {
      final server = _FakeServer(meError: code);
      final (:dio, store: _, :expired) = _setUp(server);

      await expectLater(dio.get<Object?>('/me'), throwsA(isA<DioException>()));

      expect(server.refreshCalls, 0, reason: code);
      expect(expired, [code], reason: code);
    }
  });

  test('재발급이 네트워크 오류로 실패하면 로그아웃하지 않고 토큰도 그대로다', () async {
    final server = _FakeServer(refresh: _Refresh.offline);
    final (:dio, :store, :expired) = _setUp(server);

    await expectLater(dio.get<Object?>('/me'), throwsA(isA<DioException>()));

    expect(expired, isEmpty);
    expect(await store.read(SecureStore.refreshTokenKey), 'old-refresh');
  });

  test('토큰과 관계없는 오류는 재발급하지 않고 그대로 돌려준다', () async {
    final server = _FakeServer(meError: 'AUTH_006');
    final (:dio, store: _, :expired) = _setUp(server);

    await expectLater(
      dio.get<Object?>('/me'),
      throwsA(
        isA<DioException>().having(
          (e) => (e.response?.data as Map)['code'],
          'code',
          'AUTH_006',
        ),
      ),
    );
    expect(server.refreshCalls, 0);
    expect(expired, isEmpty);
  });
}
