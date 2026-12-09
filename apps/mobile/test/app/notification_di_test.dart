import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/di.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/core/di/locator.dart';
import 'package:highfive/core/push/push_service.dart';
import 'package:highfive/features/notifications/data/repositories/notification_preferences_repository.dart';
import 'package:highfive/features/notifications/data/repositories/notification_repository.dart';
import 'package:highfive/features/notifications/data/repositories/push_token_repository.dart';
import 'package:highfive/features/notifications/models/app_notification.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

AppEnv _env(Flavor flavor, {required bool mock}) => AppEnv(
  flavor: flavor,
  apiBaseUrl: 'http://localhost',
  kakaoNativeAppKey: 'test',
  googleIosClientId: 'test',
  googleServerClientId: 'test',
  notificationMockEnabled: mock,
);

void main() {
  setUp(() {
    final previous = SharedPreferencesAsyncPlatform.instance;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
  });
  tearDown(() => getIt.reset());

  test('dev MOCK_NOTIFICATIONS만 서버 없이 예시 알림으로 시작한다', () async {
    setupDi(_env(Flavor.dev, mock: true));

    final repository = getIt<NotificationRepository>();
    final page = await repository.fetchNotifications(page: 1);

    expect(repository, isA<DevNotificationRepository>());
    expect({
      for (final item in page.items) item.category,
    }, NotificationCategory.values.toSet()..remove(NotificationCategory.other));
  });

  for (final (flavor, mock) in [(Flavor.dev, false), (Flavor.prod, true)]) {
    test('${flavor.name} (목업 $mock)은 서버 알림 목록을 쓴다', () {
      setupDi(_env(flavor, mock: mock));

      expect(
        getIt<NotificationRepository>(),
        isA<RemoteNotificationRepository>(),
      );
    });
  }

  test('로그인 세션마다 새 알림 목록을 만든다', () {
    setupDi(_env(Flavor.dev, mock: false));

    expect(
      identical(
        getIt<NotificationRepository>(),
        getIt<NotificationRepository>(),
      ),
      isFalse,
    );
  });

  for (final (platform, mock, expected) in [
    (TargetPlatform.iOS, false, isA<RemotePushTokenRepository>()),
    (TargetPlatform.android, false, isA<RemotePushTokenRepository>()),
    (TargetPlatform.iOS, true, isA<PendingPushTokenRepository>()),
    (TargetPlatform.macOS, false, isA<PendingPushTokenRepository>()),
  ]) {
    test('${platform.name} (목업 $mock)의 토큰 저장소', () {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      setupDi(_env(Flavor.dev, mock: mock));

      expect(getIt<PushTokenRepository>(), expected);
    });
  }

  test('dev 예시 모드만 알림 설정을 기기에 저장한다', () async {
    setupDi(_env(Flavor.dev, mock: true));
    expect(
      getIt<NotificationPreferencesRepository>(),
      isA<LocalNotificationPreferencesRepository>(),
    );
    await getIt.reset();

    setupDi(_env(Flavor.dev, mock: false));
    expect(
      getIt<NotificationPreferencesRepository>(),
      isA<RemoteNotificationPreferencesRepository>(),
    );
  });

  test('Firebase를 시작하지 못하면 푸시 없는 구현을 쓴다', () {
    setupDi(_env(Flavor.prod, mock: false));

    expect(getIt<PushService>(), isA<UnavailablePushService>());
  });
}
