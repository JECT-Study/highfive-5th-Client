import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/app.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/app/providers.dart';
import 'package:highfive/app/push_session_binding.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/core/di/locator.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/core/push/push_service.dart';
import 'package:highfive/core/storage/secure_store.dart';
import 'package:highfive/features/auth/data/repositories/session_repository.dart';
import 'package:highfive/features/auth/models/session.dart';
import 'package:highfive/features/auth/presentation/providers/session_providers.dart';
import 'package:highfive/features/auth/presentation/view_models/session_view_model.dart';
import 'package:highfive/features/chat/data/repositories/chat_room_alert_store.dart';
import 'package:highfive/features/chat/presentation/providers/chat_room_alerts.dart';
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

/// 푸시 대역. 권한·토큰·받은 푸시·처음 연 푸시를 테스트가 정한다.
/// [tokenResponse]가 있으면 토큰을 돌려주는 시점도 테스트가 정한다.
class _FakePushService implements PushService {
  _FakePushService({this.permitted = true, this.initial});

  bool permitted;
  PushMessage? initial;
  Completer<String?>? tokenResponse;
  var tokenCount = 0;
  final opened = StreamController<PushMessage>.broadcast(sync: true);
  final foreground = StreamController<PushMessage>.broadcast(sync: true);
  final refreshes = StreamController<String>.broadcast(sync: true);
  var deleted = 0;

  @override
  Future<bool> requestPermission() async => permitted;

  @override
  Future<bool> isPermitted() async => permitted;

  @override
  Future<bool> canRequestPermission() async => false;

  @override
  Future<String?> token() {
    tokenCount++;
    return tokenResponse?.future ?? Future.value('token-$tokenCount');
  }

  @override
  Stream<String> get tokenRefreshes => refreshes.stream;

  @override
  Future<void> deleteToken() async => deleted++;

  @override
  Stream<PushMessage> get foregroundMessages => foreground.stream;

  @override
  Stream<PushMessage> get openedMessages => opened.stream;

  @override
  Future<PushMessage?> initialMessage() async {
    final message = initial;
    initial = null;
    return message;
  }
}

class _RecordingTokens implements PushTokenRepository {
  final registered = <String>[];
  var unregistered = 0;

  /// 있으면 등록 요청이 끝나는 시점을 테스트가 정한다.
  Completer<void>? registerResponse;

  @override
  Future<void> register(String token) async {
    registered.add(token);
    await registerResponse?.future;
  }

  @override
  Future<void> unregister() async => unregistered++;
}

class _Preferences implements NotificationPreferencesRepository {
  _Preferences({bool pushEnabled = true})
    : stored = NotificationPreferences(pushEnabled: pushEnabled);

  NotificationPreferences stored;

  @override
  Future<NotificationPreferences> load() async => stored;

  @override
  Future<void> save(NotificationPreferences preferences) async =>
      stored = preferences;

  @override
  Future<bool> wasPermissionAsked() async => true;

  @override
  Future<void> markPermissionAsked() async {}
}

/// 푸시를 연결한 앱을 띄운다. [signedIn]이면 저장된 토큰으로 로그인된 상태다.
/// [notifications]가 없으면 실제 등록처럼 세션마다 새 알림 목록을 만든다.
Future<ProviderContainer> _open(
  WidgetTester tester, {
  required _FakePushService push,
  _RecordingTokens? tokens,
  _Preferences? preferences,
  NotificationRepository? notifications,
  bool signedIn = true,
  String accessToken = 'test-token',
  ChatRoomAlertStore? roomAlerts,
}) async {
  FlutterSecureStorage.setMockInitialValues({
    if (signedIn) SecureStore.accessTokenKey: accessToken,
  });
  if (notifications == null) {
    getIt.registerFactory<NotificationRepository>(
      SessionNotificationRepository.new,
    );
    addTearDown(getIt.reset);
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (roomAlerts != null)
          chatRoomAlertStoreProvider.overrideWithValue(roomAlerts),
        pushAvailableProvider.overrideWithValue(true),
        pushServiceProvider.overrideWithValue(push),
        pushTokenRepositoryProvider.overrideWithValue(
          tokens ?? _RecordingTokens(),
        ),
        notificationPreferencesRepositoryProvider.overrideWithValue(
          preferences ?? _Preferences(),
        ),
        if (notifications != null)
          sessionNotificationRepositoryProvider.overrideWithValue(
            notifications,
          ),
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

String _path(ProviderContainer container) =>
    container.read(routerProvider).state.uri.path;

const _inquiry = PushMessage(
  body: '오프비트가 공고에 문의했어요.',
  data: {'type': 'inquiry', 'notificationId': 'n-1'},
);

Finder _row(String id) => find.byKey(ValueKey('notifications_row_$id'));

void main() {
  group('토큰', () {
    testWidgets('로그인하면 토큰을 등록하고, 로그아웃하면 해제·삭제한다', (tester) async {
      final push = _FakePushService();
      final tokens = _RecordingTokens();
      final container = await _open(tester, push: push, tokens: tokens);

      expect(tokens.registered, ['token-1']);

      await container.read(sessionProvider.notifier).signOut();
      await tester.pumpAndSettle();

      expect(tokens.unregistered, 1);
      expect(push.deleted, 1);
    });

    testWidgets('로그아웃 뒤에 늦게 온 토큰은 이전 계정으로 등록하지 않는다', (tester) async {
      final push = _FakePushService()..tokenResponse = Completer();
      final tokens = _RecordingTokens();
      final container = await _open(tester, push: push, tokens: tokens);

      await container.read(sessionProvider.notifier).signOut();
      await tester.pumpAndSettle();
      push.tokenResponse!.complete('late-token');
      await tester.pumpAndSettle();

      expect(tokens.registered, isEmpty);
    });

    testWidgets('토큰을 보내는 도중 로그아웃해도 해제·삭제한다', (tester) async {
      final push = _FakePushService();
      final tokens = _RecordingTokens()..registerResponse = Completer();
      final container = await _open(tester, push: push, tokens: tokens);
      expect(tokens.registered, ['token-1']);

      await container.read(sessionProvider.notifier).signOut();
      await tester.pumpAndSettle();
      tokens.registerResponse!.complete();
      await tester.pumpAndSettle();

      expect(tokens.unregistered, 1);
      expect(push.deleted, 1);
    });

    for (final (pushEnabled, permitted) in [(false, true), (true, false)]) {
      testWidgets('설정 $pushEnabled · OS $permitted이면 토큰을 받지도 등록하지도 않는다', (
        tester,
      ) async {
        final push = _FakePushService(permitted: permitted);
        final tokens = _RecordingTokens();
        final container = await _open(
          tester,
          push: push,
          tokens: tokens,
          preferences: _Preferences(pushEnabled: pushEnabled),
        );

        expect(push.tokenCount, 0);
        expect(tokens.registered, isEmpty);

        // 보낸 토큰이 없으니 로그아웃해도 해제할 것이 없다.
        await container.read(sessionProvider.notifier).signOut();
        await tester.pumpAndSettle();
        expect(tokens.unregistered, 0);
        expect(push.deleted, 0);
      });
    }

    testWidgets('토큰이 바뀌면 다시 등록한다', (tester) async {
      final push = _FakePushService();
      final tokens = _RecordingTokens();
      await _open(tester, push: push, tokens: tokens);

      push.refreshes.add('token-new');
      await tester.pumpAndSettle();

      expect(tokens.registered, ['token-1', 'token-new']);
    });

    testWidgets('로그인 중 설정에서 푸시를 켜면 등록하고, 끄면 해제·삭제한다', (tester) async {
      final push = _FakePushService();
      final tokens = _RecordingTokens();
      final preferences = _Preferences(pushEnabled: false);
      final container = await _open(
        tester,
        push: push,
        tokens: tokens,
        preferences: preferences,
      );
      expect(tokens.registered, isEmpty);
      final revision = container.read(pushPreferenceRevisionProvider.notifier);

      preferences.stored = preferences.stored.copyWith(pushEnabled: true);
      revision.bump();
      await tester.pumpAndSettle();
      expect(tokens.registered, ['token-1']);

      preferences.stored = preferences.stored.copyWith(pushEnabled: false);
      revision.bump();
      await tester.pumpAndSettle();
      expect(tokens.unregistered, 1);
      expect(push.deleted, 1);
      expect(tokens.registered, ['token-1']);
    });
  });

  group('푸시 열기', () {
    testWidgets('음소거한 방에서 받은 앱 내 채팅 알림만 거르고 다른 알림과 직접 연 푸시는 유지한다', (
      tester,
    ) async {
      final push = _FakePushService();
      final notifications = SessionNotificationRepository();
      // 사용자 ID 7인 합성 세션.
      const jwt = 'x.eyJ0eXBlIjoiQUNDRVNTIiwic3ViIjoiNyJ9.x';
      await _open(
        tester,
        push: push,
        notifications: notifications,
        accessToken: jwt,
        roomAlerts: ChatRoomAlertStore(const FlutterSecureStorage(), 'test'),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(PushSessionBinding)),
      );
      await container.read(chatRoomAlertsProvider.future);
      await container.read(chatRoomAlertsProvider.notifier).setMuted({
        '42',
      }, true);
      PushMessage event(String type, String id, [String? roomId]) =>
          PushMessage(
            data: {'type': type, 'notificationId': id, 'roomId': ?roomId},
          );

      push.foreground.add(event('chatMessage', 'hidden', '42'));
      push.foreground.add(event('inquiry', 'other', '43'));
      push.foreground.add(event('ticketCanceled', 'ticket', '42'));
      push.foreground.add(event('inquiry', 'unknown'));
      await tester.pumpAndSettle();
      expect(
        (await notifications.fetchNotifications()).map((item) => item.id),
        unorderedEquals(['other', 'ticket', 'unknown']),
      );
      push.opened.add(event('chatMessage', 'opened', '42'));
      await tester.pumpAndSettle();
      expect(_row('opened'), findsOneWidget);
    });
    testWidgets('푸시를 누르면 알림 화면이 열리고 그 알림이 목록에 있다', (tester) async {
      final push = _FakePushService();
      final container = await _open(
        tester,
        push: push,
        notifications: SessionNotificationRepository(),
      );

      push.opened.add(_inquiry);
      await tester.pumpAndSettle();

      expect(_path(container), AppRoutes.notifications);
      expect(find.byType(NotificationListView), findsOneWidget);
      expect(_row('n-1'), findsOneWidget);
    });

    testWidgets('꺼진 앱을 연 푸시도 알림 화면을 연다', (tester) async {
      final container = await _open(
        tester,
        push: _FakePushService(initial: _inquiry),
        notifications: SessionNotificationRepository(),
      );

      expect(_path(container), AppRoutes.notifications);
      expect(_row('n-1'), findsOneWidget);
    });

    testWidgets('로그인 전에 누른 푸시는 로그인이 끝난 뒤 연다', (tester) async {
      final push = _FakePushService();
      final container = await _open(
        tester,
        push: push,
        signedIn: false,
        notifications: SessionNotificationRepository(),
      );
      push.opened.add(_inquiry);
      await tester.pumpAndSettle();
      expect(_path(container), AppRoutes.login);

      await container
          .read(sessionProvider.notifier)
          .signIn(const Session(accessToken: 'new-token'));
      await tester.pumpAndSettle();

      expect(_path(container), AppRoutes.notifications);
      expect(_row('n-1'), findsOneWidget);
    });

    testWidgets('알림 화면을 보는 중에 푸시가 오면 고른 칩은 그대로 두고 목록에 더한다', (tester) async {
      final push = _FakePushService();
      final container = await _open(
        tester,
        push: push,
        notifications: SessionNotificationRepository(),
      );
      // 칩이 보이도록 먼저 알림 하나를 받아 둔다.
      push.foreground.add(
        const PushMessage(
          body: '새 공지',
          data: {'type': 'notice', 'notificationId': 'n-0'},
        ),
      );
      container.read(routerProvider).push(AppRoutes.notifications);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('notifications_chip_inquiry')),
      );
      await tester.pumpAndSettle();

      push.foreground.add(_inquiry);
      push.foreground.add(
        const PushMessage(
          body: '티켓 환불 요청',
          data: {'type': 'ticketCanceled', 'notificationId': 'n-2'},
        ),
      );
      await tester.pumpAndSettle();

      expect(_row('n-1'), findsOneWidget);
      expect(_row('n-2'), findsNothing, reason: '문의 칩을 고른 상태다');
      expect(_row('n-0'), findsNothing, reason: '문의 칩을 고른 상태다');
    });

    testWidgets('푸시로 연 알림 화면에서 시스템 뒤로 가기를 하면 홈으로 돌아간다', (tester) async {
      final push = _FakePushService();
      final container = await _open(
        tester,
        push: push,
        notifications: SessionNotificationRepository(),
      );
      push.opened.add(const PushMessage(body: '새 공지'));
      await tester.pumpAndSettle();
      expect(find.byType(NotificationListView), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(_path(container), AppRoutes.home);
    });
  });

  testWidgets('계정을 바꾸면 이전 계정의 알림이 보이지 않는다', (tester) async {
    final push = _FakePushService();
    final container = await _open(tester, push: push);
    push.foreground.add(_inquiry);
    await tester.pumpAndSettle();
    container.read(routerProvider).push(AppRoutes.notifications);
    await tester.pumpAndSettle();
    expect(_row('n-1'), findsOneWidget);

    final session = container.read(sessionProvider.notifier);
    await session.signOut();
    await tester.pumpAndSettle();
    await session.signIn(const Session(accessToken: 'other-account'));
    await tester.pumpAndSettle();
    container.read(routerProvider).push(AppRoutes.notifications);
    await tester.pumpAndSettle();

    expect(find.byKey(NotificationListView.emptyKey), findsOneWidget);
    expect(_row('n-1'), findsNothing);
  });
}
