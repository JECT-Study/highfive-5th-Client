import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/core/storage/secure_store.dart';
import 'package:highfive/features/auth/data/repositories/auth_repository.dart';
import 'package:highfive/features/auth/data/repositories/session_repository.dart';
import 'package:highfive/features/auth/data/services/apple_auth_service.dart';
import 'package:highfive/features/auth/data/services/auth_service.dart';
import 'package:highfive/features/auth/data/services/google_auth_service.dart';
import 'package:highfive/features/auth/data/services/kakao_auth_service.dart';
import 'package:highfive/features/auth/models/session.dart';
import 'package:highfive/features/auth/models/session_notice.dart';
import 'package:highfive/features/auth/presentation/providers/auth_providers.dart';
import 'package:highfive/features/auth/presentation/providers/session_providers.dart';
import 'package:highfive/features/auth/presentation/view_models/session_notice_view_model.dart';
import 'package:highfive/features/auth/presentation/view_models/session_view_model.dart';

/// 서버 로그아웃 호출 수를 센다. [error]가 있으면 그 오류로 실패한다.
/// [response]를 주면 그 Future가 끝날 때까지 응답을 미룬다.
class _FakeAuthService extends AuthService {
  _FakeAuthService({this.error, this.response}) : super(Dio());

  final AppException? error;
  final Future<void>? response;
  int logoutCalls = 0;

  @override
  Future<void> logout() async {
    logoutCalls++;
    await response;
    if (error case final error?) throw error;
  }
}

class _DelayedRestore extends SessionRepository {
  _DelayedRestore() : super(SecureStore(const FlutterSecureStorage()));

  final readPrevious = Completer<void>();
  final resume = Completer<void>();

  @override
  Future<Session?> restore() async {
    final stored = await super.restore();
    if (!readPrevious.isCompleted) {
      readPrevious.complete();
      await resume.future;
    }
    return stored;
  }
}

class _FailingDeleteStore extends SecureStore {
  _FailingDeleteStore() : super(const FlutterSecureStorage());

  final error = StateError('fixture delete failure');

  @override
  Future<void> delete(String key) async => throw error;
}

ProviderContainer _container([
  Map<String, String> stored = const {},
  SessionExpiry? expiry,
  AuthService? authService,
  SessionRepository? sessions,
]) {
  FlutterSecureStorage.setMockInitialValues(Map.of(stored));
  final container = ProviderContainer(
    overrides: [
      sessionExpiryProvider.overrideWithValue(expiry ?? SessionExpiry()),
      authRepositoryProvider.overrideWithValue(
        AuthRepository(
          authService ?? _FakeAuthService(),
          KakaoAuthService(),
          GoogleAuthService(iosClientId: '', serverClientId: ''),
          AppleAuthService(),
        ),
      ),
      sessionRepositoryProvider.overrideWithValue(
        sessions ??
            SessionRepository(SecureStore(const FlutterSecureStorage())),
      ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('시작할 때 저장된 세션을 복원한다', () async {
    final container = _container({SecureStore.accessTokenKey: 'a'});

    expect(
      await container.read(sessionProvider.future),
      const Session(accessToken: 'a'),
    );
  });

  test('저장된 세션이 없으면 로그인 안 된 상태(null)다', () async {
    final container = _container();

    expect(await container.read(sessionProvider.future), isNull);
  });

  test('로그인하면 상태가 바뀌고 저장소에도 남는다', () async {
    final container = _container();
    await container.read(sessionProvider.future);
    const session = Session(accessToken: 'a', refreshToken: 'r');

    await container.read(sessionProvider.notifier).signIn(session);

    expect(container.read(sessionProvider).value, session);
    expect(await container.read(sessionRepositoryProvider).restore(), session);
  });

  test('계정 교체로 토큰을 저장하기 시작하면 세션은 대기 상태가 된다', () async {
    final container = _container({SecureStore.accessTokenKey: 'old'});
    await container.read(sessionProvider.future);
    const next = Session(accessToken: 'new');

    final signingIn = container.read(sessionProvider.notifier).signIn(next);
    expect(container.read(sessionProvider).isLoading, isTrue);
    await signingIn;

    expect(container.read(sessionProvider).value, next);
  });

  test('로그아웃하면 상태가 null이 되고 저장소에서도 지워진다', () async {
    final container = _container({SecureStore.accessTokenKey: 'a'});
    await container.read(sessionProvider.future);

    await container.read(sessionProvider.notifier).signOut();

    expect(container.read(sessionProvider).value, isNull);
    expect(await container.read(sessionRepositoryProvider).restore(), isNull);
  });

  test('서버가 세션을 끝냈다고 알리면 로그아웃하고 저장소에서도 지운다', () async {
    final expiry = SessionExpiry();
    final container = _container({
      SecureStore.accessTokenKey: 'a',
      SecureStore.refreshTokenKey: 'r',
    }, expiry);
    await container.read(sessionProvider.future);
    final signedOut = Completer<void>();
    container.listen(sessionProvider, (_, next) {
      if (next.hasValue && next.value == null && !signedOut.isCompleted) {
        signedOut.complete();
      }
    });

    expiry.notify('AUTH_004');
    await signedOut.future;

    expect(await container.read(sessionRepositoryProvider).restore(), isNull);
    expect(container.read(sessionNoticeProvider), isNull);
  });

  test('다른 기기 로그인·이용 제한으로 끝나면 로그아웃하고 로그인 화면 안내를 남긴다', () async {
    for (final (code, data) in [
      ('AUTH_008', null),
      ('AUTH_010', {'reason': '욕설', 'restrictedUntil': null}),
    ]) {
      final expiry = SessionExpiry();
      final container = _container({SecureStore.accessTokenKey: 'a'}, expiry);
      await container.read(sessionProvider.future);
      final signedOut = Completer<void>();
      container.listen(sessionProvider, (_, next) {
        if (next.hasValue && next.value == null && !signedOut.isCompleted) {
          signedOut.complete();
        }
      });

      expiry.notify(code, data: data);
      await signedOut.future;

      final notice = container.read(sessionNoticeProvider);
      if (code == 'AUTH_008') {
        expect(notice, isA<OtherDeviceLoginNotice>());
      } else {
        expect(
          notice,
          isA<AccountRestrictedNotice>().having(
            (n) => n.restriction.reason,
            'reason',
            '욕설',
          ),
        );
      }
    }
  });

  test('만료 시 저장소 삭제 실패는 세션 오류 상태로 알리고 직접 로그아웃은 오류를 돌려준다', () async {
    final expiry = SessionExpiry();
    final store = _FailingDeleteStore();
    final container = _container(
      {SecureStore.accessTokenKey: 'first'},
      expiry,
      null,
      SessionRepository(store),
    );
    await container.read(sessionProvider.future);
    final reported = Completer<Object>();
    container.listen(sessionProvider, (_, next) {
      if (next.hasError && !reported.isCompleted) reported.complete(next.error);
    });

    expiry.notify('AUTH_004');
    expect(await reported.future, same(store.error));
    await expectLater(
      container.read(sessionProvider.notifier).signOut(),
      throwsA(same(store.error)),
    );
  });

  test('로그아웃을 누르면 서버에 알리고 저장된 세션을 지운다', () async {
    final service = _FakeAuthService();
    final container = _container(
      {SecureStore.accessTokenKey: 'a', SecureStore.refreshTokenKey: 'r'},
      null,
      service,
    );
    await container.read(sessionProvider.future);

    await container.read(sessionProvider.notifier).logout();

    expect(service.logoutCalls, 1);
    expect(container.read(sessionProvider).value, isNull);
    expect(await container.read(sessionRepositoryProvider).restore(), isNull);
  });

  test('서버 로그아웃이 실패해도 저장된 세션은 지운다', () async {
    final service = _FakeAuthService(
      error: const ApiException(statusCode: 401, code: 'AUTH_001'),
    );
    final container = _container(
      {SecureStore.accessTokenKey: 'a'},
      null,
      service,
    );
    await container.read(sessionProvider.future);

    await container.read(sessionProvider.notifier).logout();

    expect(container.read(sessionProvider).value, isNull);
    expect(await container.read(sessionRepositoryProvider).restore(), isNull);
  });

  test('로그아웃 중에 다시 눌러도 서버에는 한 번만 보낸다', () async {
    final response = Completer<void>();
    final service = _FakeAuthService(response: response.future);
    final container = _container(
      {SecureStore.accessTokenKey: 'a'},
      null,
      service,
    );
    await container.read(sessionProvider.future);
    final notifier = container.read(sessionProvider.notifier);

    final first = notifier.logout();
    await notifier.logout();
    response.complete();
    await first;

    expect(service.logoutCalls, 1);
  });

  test('이전 계정의 로그아웃이 늦게 끝나도 새 계정의 상태와 저장소를 유지한다', () async {
    final response = Completer<void>();
    final service = _FakeAuthService(response: response.future);
    final container = _container(
      {SecureStore.accessTokenKey: 'first'},
      null,
      service,
    );
    await container.read(sessionProvider.future);
    final notifier = container.read(sessionProvider.notifier);

    final firstLogout = notifier.logout();
    const next = Session(accessToken: 'second');
    await notifier.signIn(next);
    response.complete();
    await firstLogout;

    expect(container.read(sessionProvider).value, next);
    expect(await container.read(sessionRepositoryProvider).restore(), next);
  });

  test('이전 계정의 로그아웃 처리 중에도 새 계정은 로그아웃할 수 있다', () async {
    final response = Completer<void>();
    final service = _FakeAuthService(response: response.future);
    final container = _container(
      {SecureStore.accessTokenKey: 'first'},
      null,
      service,
    );
    await container.read(sessionProvider.future);
    final notifier = container.read(sessionProvider.notifier);

    final firstLogout = notifier.logout();
    await notifier.signIn(const Session(accessToken: 'second'));
    final secondLogout = notifier.logout();
    response.complete();
    await Future.wait([firstLogout, secondLogout]);

    expect(service.logoutCalls, 2);
    expect(container.read(sessionProvider).value, isNull);
    expect(await container.read(sessionRepositoryProvider).restore(), isNull);
  });

  test('로그인이 겹치면 마지막 계정만 로그인 상태로 공개한다', () async {
    final container = _container();
    await container.read(sessionProvider.future);
    final activated = <Session?>[];
    container.listen(sessionProvider, (_, next) {
      if (!next.isLoading) activated.add(next.value);
    });
    final notifier = container.read(sessionProvider.notifier);
    const last = Session(accessToken: 'last');
    await Future.wait([
      notifier.signIn(const Session(accessToken: 'first')),
      notifier.signIn(last),
    ]);

    expect(activated, [last]);
    expect(await container.read(sessionRepositoryProvider).restore(), last);
  });

  test('로컬 로그아웃과 새 로그인이 겹치면 이전 로그아웃 완료를 게시하지 않는다', () async {
    final container = _container({SecureStore.accessTokenKey: 'first'});
    await container.read(sessionProvider.future);
    final activated = <Session?>[];
    container.listen(sessionProvider, (_, next) {
      if (!next.isLoading) activated.add(next.value);
    });
    final notifier = container.read(sessionProvider.notifier);
    const next = Session(accessToken: 'second');
    await Future.wait([notifier.signOut(), notifier.signIn(next)]);

    expect(activated, [next]);
    expect(await container.read(sessionRepositoryProvider).restore(), next);
  });

  test('시작 시 복원이 늦어도 그 사이에 로그인한 계정을 되돌리지 않는다', () async {
    final repository = _DelayedRestore();
    final container = _container(
      {SecureStore.accessTokenKey: 'first'},
      null,
      null,
      repository,
    );
    final notifier = container.read(sessionProvider.notifier);
    await repository.readPrevious.future;
    const next = Session(accessToken: 'second');
    await notifier.signIn(next);
    repository.resume.complete();
    await container.pump();

    expect(container.read(sessionProvider).value, next);
  });
}
