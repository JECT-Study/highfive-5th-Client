import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/app.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/app/providers.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/core/push/push_service.dart';
import 'package:highfive/core/storage/secure_store.dart';
import 'package:highfive/features/auth/data/repositories/session_repository.dart';
import 'package:highfive/features/auth/presentation/providers/session_providers.dart';
import 'package:highfive/features/auth/presentation/view_models/session_view_model.dart';
import 'package:highfive/features/notifications/data/repositories/notification_preferences_repository.dart';
import 'package:highfive/features/notifications/data/repositories/notification_repository.dart';
import 'package:highfive/features/notifications/data/repositories/push_token_repository.dart';
import 'package:highfive/features/notifications/models/notification_preferences.dart';
import 'package:highfive/features/notifications/presentation/providers/notification_providers.dart';
import 'package:highfive/features/notifications/presentation/views/notification_list_view.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_management_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/recruitments/presentation/providers/recruit_post_providers.dart';

import '../features/recruitments/fake_recruit_post_list_repository.dart';

/// OS 권한은 허용, 토큰은 `token-1`. 받은 푸시·누른 푸시는 테스트가 흘려보낸다.
class _FakePushService implements PushService {
  final opened = StreamController<PushMessage>.broadcast(sync: true);
  final foreground = StreamController<PushMessage>.broadcast(sync: true);
  var deleted = 0;

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<bool> isPermitted() async => true;

  @override
  Future<String?> token() async => 'token-1';

  @override
  Stream<String> get tokenRefreshes => const Stream.empty();

  @override
  Future<void> deleteToken() async => deleted++;

  @override
  Stream<PushMessage> get foregroundMessages => foreground.stream;

  @override
  Stream<PushMessage> get openedMessages => opened.stream;

  @override
  Future<PushMessage?> initialMessage() async => null;
}

class _RecordingTokens implements PushTokenRepository {
  final registered = <String>[];
  var unregistered = 0;

  @override
  Future<void> register(String token) async => registered.add(token);

  @override
  Future<void> unregister() async => unregistered++;
}

class _Preferences implements NotificationPreferencesRepository {
  @override
  Future<NotificationPreferences> load() async =>
      const NotificationPreferences();

  @override
  Future<void> save(NotificationPreferences preferences) async {}

  @override
  Future<bool> wasPermissionAsked() async => true;

  @override
  Future<void> markPermissionAsked() async {}
}

/// 로그인된 상태(저장된 토큰 있음)로 푸시를 연결한 앱을 띄운다.
Future<ProviderContainer> _open(
  WidgetTester tester, {
  required _FakePushService push,
  required _RecordingTokens tokens,
  required NotificationRepository notifications,
}) async {
  FlutterSecureStorage.setMockInitialValues({
    SecureStore.accessTokenKey: 'test-token',
  });
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        pushAvailableProvider.overrideWithValue(true),
        pushServiceProvider.overrideWithValue(push),
        pushTokenRepositoryProvider.overrideWithValue(tokens),
        notificationPreferencesRepositoryProvider.overrideWithValue(
          _Preferences(),
        ),
        sessionNotificationRepositoryProvider.overrideWithValue(notifications),
        sessionConcertRepositoryProvider.overrideWith(
          (ref) => FakeConcertManagementRepository(
            FakeConcertRepository(),
            FakeConcertParticipantsRepository(),
          ),
        ),
        appEnvProvider.overrideWithValue(
          const AppEnv(
            flavor: Flavor.prod,
            apiBaseUrl: 'http://localhost',
            kakaoNativeAppKey: 'test',
            googleIosClientId: 'test',
            googleServerClientId: 'test',
          ),
        ),
        sessionExpiryProvider.overrideWithValue(SessionExpiry()),
        recruitPostListRepositoryProvider.overrideWithValue(
          FakeRecruitPostListRepository(),
        ),
        sessionRepositoryProvider.overrideWithValue(
          SessionRepository(SecureStore(const FlutterSecureStorage())),
        ),
      ],
      child: const HighfiveApp(),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(HighfiveApp)));
}

void main() {
  testWidgets('로그인하면 토큰을 등록하고, 로그아웃하면 해제·삭제한다', (tester) async {
    final push = _FakePushService();
    final tokens = _RecordingTokens();
    final container = await _open(
      tester,
      push: push,
      tokens: tokens,
      notifications: SessionNotificationRepository(),
    );

    expect(tokens.registered, ['token-1']);

    await container.read(sessionProvider.notifier).signOut();
    await tester.pumpAndSettle();

    expect(tokens.unregistered, 1);
    expect(push.deleted, 1);
  });

  testWidgets('푸시를 누르면 알림 화면이 열리고 그 알림이 목록에 있다', (tester) async {
    final push = _FakePushService();
    final notifications = SessionNotificationRepository();
    final container = await _open(
      tester,
      push: push,
      tokens: _RecordingTokens(),
      notifications: notifications,
    );

    push.opened.add(
      const PushMessage(
        body: '오프비트가 공고에 문의했어요.',
        data: {'type': 'inquiry', 'notificationId': 'n-1'},
      ),
    );
    await tester.pumpAndSettle();

    final router = container.read(routerProvider);
    expect(router.state.uri.path, AppRoutes.notifications);
    expect(find.byType(NotificationListView), findsOneWidget);
    expect(find.byKey(const ValueKey('notifications_row_n-1')), findsOneWidget);
  });

  testWidgets('푸시로 연 알림 화면에서 시스템 뒤로 가기를 하면 홈으로 돌아간다', (tester) async {
    final push = _FakePushService();
    final container = await _open(
      tester,
      push: push,
      tokens: _RecordingTokens(),
      notifications: SessionNotificationRepository(),
    );
    push.opened.add(const PushMessage(body: '새 공지'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationListView), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(container.read(routerProvider).state.uri.path, AppRoutes.home);
  });
}
