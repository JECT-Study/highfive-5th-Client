import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/network/auth_interceptor.dart';
import 'package:highfive/core/network/dio_client.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/core/storage/secure_store.dart';
import 'package:highfive/features/auth/data/repositories/session_repository.dart';
import 'package:highfive/features/auth/models/session.dart';

const _next = Session(accessToken: 'b-access', refreshToken: 'b-refresh');
const _rotated = {'accessToken': 'a-access-2', 'refreshToken': 'a-refresh-2'};

class _Gate {
  final entered = Completer<void>();
  final resume = Completer<void>();

  Future<void> wait() {
    entered.complete();
    return resume.future;
  }
}

class _PausedRefreshWriteStore extends SecureStore {
  _PausedRefreshWriteStore() : super(const FlutterSecureStorage());

  final refreshWrite = _Gate();

  @override
  Future<void> write(String key, String value) async {
    if (key == SecureStore.refreshTokenKey &&
        value == _rotated['refreshToken']) {
      await refreshWrite.wait();
    }
    await super.write(key, value);
  }
}

class _FailFirstDeleteStore extends SecureStore {
  _FailFirstDeleteStore() : super(const FlutterSecureStorage());

  bool _failNextDelete = true;

  @override
  Future<void> delete(String key) async {
    if (key == SecureStore.accessTokenKey && _failNextDelete) {
      _failNextDelete = false;
      throw StateError('delete failed');
    }
    await super.delete(key);
  }
}

class _Adapter implements HttpClientAdapter {
  _Adapter(this.respond);

  final FutureOr<ResponseBody> Function(RequestOptions) respond;
  final paths = <String>[];
  final credentials = <String?>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    paths.add(options.path);
    credentials.add(options.headers['Authorization'] as String?);
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _response(int status, Map<String, Object?> body) =>
    ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

class _Fixture {
  _Fixture(_Adapter adapter, {SecureStore? storage}) {
    final store = storage ?? SecureStore(const FlutterSecureStorage());
    FlutterSecureStorage.setMockInitialValues({
      SecureStore.accessTokenKey: 'a-access',
      SecureStore.refreshTokenKey: 'a-refresh',
    });
    sessions = SessionRepository(store);
    final plain = createDio(baseUrl: 'https://api.test')
      ..httpClientAdapter = adapter;
    dio = createDio(baseUrl: 'https://api.test', sessionStore: store)
      ..httpClientAdapter = adapter
      ..interceptors.add(
        AuthInterceptor(store: store, plainDio: plain, expiry: expiry),
      );
    final subscription = expiry.stream.listen(expired.add);
    addTearDown(subscription.cancel);
    addTearDown(() {
      dio.close();
      plain.close();
    });
  }

  final expiry = SessionExpiry();
  final expired = <String>[];
  late final SessionRepository sessions;
  late final Dio dio;

  // 호출 직후 오류 수신기를 등록해 교체 시점의 조기 취소도 관찰한다.
  Future<DioException?> request({CancelToken? cancelToken}) async {
    try {
      await dio.get<Object?>('/account', cancelToken: cancelToken);
      return null;
    } on DioException catch (error) {
      return error;
    }
  }
}

void main() {
  for (final code in [null, 'AUTH_001', 'AUTH_002', 'AUTH_003']) {
    test('A 계정의 늦은 ${code ?? '성공'} 응답은 B 세션에 전달되지 않는다', () async {
      final reply = _Gate();
      final adapter = _Adapter((options) async {
        if (options.headers['Authorization'] != 'Bearer a-access') {
          return _response(200, {});
        }
        await reply.wait();
        return code == null
            ? _response(200, {})
            : _response(401, {'code': code});
      });
      final fixture = _Fixture(adapter);
      final old = fixture.request();
      await reply.entered.future;
      // 같은 토큰 값으로 재로그인해도 요청 소유권은 이전 세션에 남는다.
      final next = code == 'AUTH_003'
          ? _next.copyWith(accessToken: 'a-access')
          : _next;
      await fixture.sessions.save(next);
      reply.resume.complete();

      final result = await old;

      expect(adapter.credentials, ['Bearer a-access']);
      expect(fixture.expired, isEmpty);
      expect(result?.type, DioExceptionType.cancel);
      expect(await fixture.sessions.restore(), next);
    });
  }

  for (final succeeds in [true, false]) {
    test(
      'A의 재발급 ${succeeds ? '성공' : '만료'} 응답이 계정 교체 뒤 도착해도 B의 세션을 보존한다',
      () async {
        final refresh = _Gate();
        final adapter = _Adapter((options) async {
          if (options.path == AuthInterceptor.refreshPath) {
            await refresh.wait();
            return succeeds
                ? _response(200, {'data': _rotated})
                : _response(401, {'code': 'AUTH_004'});
          }
          if (options.headers['Authorization'] == 'Bearer a-access') {
            return _response(401, {'code': 'AUTH_002'});
          }
          return _response(200, {});
        });
        final fixture = _Fixture(adapter);
        final old = fixture.request();
        await refresh.entered.future;
        await fixture.sessions.save(_next);
        refresh.resume.complete();

        final result = await old;

        expect(await fixture.sessions.restore(), _next);
        expect(fixture.expired, isEmpty);
        expect(adapter.paths, ['/account', AuthInterceptor.refreshPath]);
        expect(result?.type, DioExceptionType.cancel);
      },
    );
  }

  test('재시도 응답 전에 로그아웃하면 이전 계정의 성공 응답을 버린다', () async {
    final replay = _Gate();
    final adapter = _Adapter((options) async {
      if (options.path == AuthInterceptor.refreshPath) {
        return _response(200, {'data': _rotated});
      }
      if (options.headers['Authorization'] == 'Bearer a-access') {
        return _response(401, {'code': 'AUTH_002'});
      }
      await replay.wait();
      return _response(200, {});
    });
    final fixture = _Fixture(adapter);
    final old = fixture.request();
    await replay.entered.future;
    await fixture.sessions.clear();
    replay.resume.complete();

    expect((await old)?.type, DioExceptionType.cancel);
    expect(await fixture.sessions.restore(), isNull);
  });

  test('이미 시작한 A의 갱신 토큰 쓰기가 B의 저장과 겹쳐도 B의 토큰 쌍이 남는다', () async {
    final store = _PausedRefreshWriteStore();
    final adapter = _Adapter((options) {
      if (options.path == AuthInterceptor.refreshPath) {
        return _response(200, {'data': _rotated});
      }
      if (options.headers['Authorization'] == 'Bearer a-access') {
        return _response(401, {'code': 'AUTH_002'});
      }
      return _response(200, {});
    });
    final fixture = _Fixture(adapter, storage: store);
    final old = fixture.request();
    await store.refreshWrite.entered.future;
    final saving = fixture.sessions.save(_next);
    store.refreshWrite.resume.complete();

    final result = await old;
    await saving;

    expect(await fixture.sessions.restore(), _next);
    expect(adapter.paths, ['/account', AuthInterceptor.refreshPath]);
    expect(result?.type, DioExceptionType.cancel);
  });

  test('같은 세션의 첫 요청만 취소하면 두 번째 요청은 재발급한 토큰으로 한 번 재시도한다', () async {
    final refresh = _Gate();
    final secondArrived = Completer<void>();
    var originals = 0;
    var refreshCalls = 0;
    final adapter = _Adapter((options) async {
      if (options.path == AuthInterceptor.refreshPath) {
        if (++refreshCalls == 1) await refresh.wait();
        return _response(200, {'data': _rotated});
      }
      if (options.headers['Authorization'] == 'Bearer a-access') {
        if (++originals == 2) secondArrived.complete();
        return _response(401, {'code': 'AUTH_002'});
      }
      return _response(200, {});
    });
    final fixture = _Fixture(adapter);
    final token = CancelToken();
    final first = fixture.request(cancelToken: token);
    await refresh.entered.future;
    final second = fixture.request();
    await secondArrived.future;
    token.cancel();
    refresh.resume.complete();

    expect((await first)?.type, DioExceptionType.cancel);
    expect(await second, isNull);
    expect(refreshCalls, 1);
    expect(adapter.credentials, [
      'Bearer a-access',
      null,
      'Bearer a-access',
      'Bearer a-access-2',
    ]);
    expect(
      await fixture.sessions.restore(),
      const Session(accessToken: 'a-access-2', refreshToken: 'a-refresh-2'),
    );
  });

  for (final (name, data) in [
    ('data가 배열', <Object?>[]),
    ('accessToken이 빈 값', {..._rotated, 'accessToken': ''}),
    ('refreshToken이 빈 값', {..._rotated, 'refreshToken': ''}),
  ]) {
    test('재발급 응답이 잘못되면($name) 기존 토큰과 원래 오류를 보존한다', () async {
      final adapter = _Adapter((options) {
        if (options.path == AuthInterceptor.refreshPath) {
          return _response(200, {'data': data});
        }
        return _response(401, {'code': 'AUTH_002'});
      });
      final fixture = _Fixture(adapter);

      final result = await fixture.request();

      expect(result?.response?.statusCode, 401);
      expect(result?.response?.data, {'code': 'AUTH_002'});
      expect(adapter.paths, ['/account', AuthInterceptor.refreshPath]);
      expect(
        await fixture.sessions.restore(),
        const Session(accessToken: 'a-access', refreshToken: 'a-refresh'),
      );
      expect(fixture.expired, isEmpty);
    });
  }

  for (final signingIn in [true, false]) {
    test(
      '${signingIn ? '로그인' : '로그아웃'}의 첫 키 삭제가 실패하면 이전 자격 정보 없이 다시 로그인할 수 있다',
      () async {
        final adapter = _Adapter((_) => _response(200, {}));
        final fixture = _Fixture(adapter, storage: _FailFirstDeleteStore());

        await expectLater(
          signingIn ? fixture.sessions.save(_next) : fixture.sessions.clear(),
          throwsStateError,
        );
        expect(
          await const FlutterSecureStorage().read(
            key: SecureStore.accessTokenKey,
          ),
          'a-access',
        );
        expect(await fixture.request(), isNull);
        expect(adapter.credentials, [null]);
        expect(await fixture.sessions.restore(), isNull);

        await fixture.sessions.save(_next);
        expect(await fixture.sessions.restore(), _next);
        expect(await fixture.request(), isNull);
        expect(adapter.credentials, [null, 'Bearer b-access']);
      },
    );
  }

  test('Dio 인터셉터 큐에 들어가기 전에 생성된 A의 요청도 B 계정으로 송신하지 않는다', () async {
    final adapter = _Adapter((_) => _response(200, {}));
    final fixture = _Fixture(adapter);

    final old = fixture.request();
    await fixture.sessions.save(_next);

    expect((await old)?.type, DioExceptionType.cancel);
    expect(adapter.paths, isEmpty);
    expect(await fixture.request(), isNull);
    expect(adapter.credentials, ['Bearer b-access']);
  });
}
