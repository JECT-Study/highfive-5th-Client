import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/app.dart';
import 'package:highfive/app/chat_composition.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/app/providers.dart';
import 'package:highfive/app/push_banner.dart';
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
import 'package:highfive/features/bands/data/repositories/fake_band_profile_repository.dart';
import 'package:highfive/features/bands/presentation/providers/band_profile_providers.dart';
import 'package:highfive/features/chat/data/repositories/remote_chat_repository.dart';
import 'package:highfive/features/chat/data/services/chat_service.dart';
import 'package:highfive/features/chat/presentation/views/concert_chat_room_view.dart';
import 'package:highfive/features/home/presentation/providers/home_providers.dart';
import 'package:highfive/features/home/presentation/views/home_view.dart';
import 'package:highfive/features/notifications/data/repositories/notification_repository.dart';
import 'package:highfive/features/notifications/data/repositories/push_token_repository.dart';
import 'package:highfive/features/notifications/models/app_notification.dart';
import 'package:highfive/features/notifications/models/notification_failure.dart';
import 'package:highfive/features/notifications/presentation/providers/notification_providers.dart';
import 'package:highfive/features/notifications/presentation/views/notification_list_view.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_management_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/recruitments/presentation/providers/recruit_post_providers.dart';
import 'package:highfive/shared/widgets/message/message_bubble.dart';
import 'package:highfive/shared/widgets/message/message_input_bar.dart';

import '../features/chat/data/chat_api_stub.dart';
import '../features/notifications/fake_notification_preferences_repository.dart';
import '../features/notifications/fake_notification_repository.dart';
import '../features/recruitments/fake_recruit_post_list_repository.dart';

/// 푸시 대역. 권한·토큰·받은 푸시·처음 연 푸시를 테스트가 정한다.
/// [tokenResponse]가 있으면 토큰을 돌려주는 시점도 테스트가 정한다.
class _FakePushService implements PushService {
  _FakePushService({this.permitted = true, this.initial});

  bool permitted;
  PushMessage? initial;
  Completer<String?>? tokenResponse;

  /// 있으면 토큰을 받지 못하고 이 오류가 난다.
  Object? tokenError;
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
    if (tokenError case final error?) return Future.error(error);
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

  /// 있으면 등록 요청이 이 오류로 실패한다.
  Object? registerError;

  @override
  Future<void> register(String token) async {
    registered.add(token);
    await registerResponse?.future;
    if (registerError case final error?) throw error;
  }

  @override
  Future<void> unregister() async => unregistered++;
}

typedef _Preferences = FakeNotificationPreferencesRepository;

/// 푸시를 연결한 앱을 띄운다. [signedIn]이면 저장된 토큰으로 로그인된 상태다.
/// [notifications]가 없으면 실제 등록처럼 세션마다 [sessions]의 다음 서버 대역(없으면 빈 목록)을 만든다.
Future<ProviderContainer> _open(
  WidgetTester tester, {
  required _FakePushService push,
  _RecordingTokens? tokens,
  _Preferences? preferences,
  RemoteChatRepository? chat,
  NotificationRepository? notifications,
  List<NotificationRepository>? sessions,
  bool signedIn = true,
}) async {
  FlutterSecureStorage.setMockInitialValues({
    if (signedIn) SecureStore.accessTokenKey: 'test-token',
  });
  if (notifications == null) {
    final queue = [...?sessions];
    getIt.registerFactory<NotificationRepository>(
      () => queue.isEmpty ? FakeNotificationRepository() : queue.removeAt(0),
    );
    addTearDown(getIt.reset);
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        pushAvailableProvider.overrideWithValue(true),
        pushServiceProvider.overrideWithValue(push),
        if (chat != null) ...[
          chatRepositoryFactoryProvider.overrideWithValue(() => chat),
          bandProfileRepositoryProvider.overrideWithValue(
            FakeBandProfileRepository(),
          ),
        ],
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
        // 앱으로 돌아오면 홈 모집 섹션도 다시 읽는다.
        homeRecruitPostRepositoryProvider.overrideWithValue(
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

const _inquiry = PushMessage(body: '오프비트가 공고에 문의했어요.');

/// 앱을 백그라운드로 보냈다가 다시 연다 (OS가 보내는 순서대로).
void _leaveAndReturn(WidgetTester tester) {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
}

Finder _row(int id) => find.byKey(ValueKey('notifications_row_$id'));

RemoteChatRepository _chat(ChatApiStub api, {bool concert = false}) {
  api
    ..reply('GET /api/v1/chat-rooms', {'content': [], 'hasNext': false})
    ..reply('GET /api/v1/chat-rooms/3', {
      ...chatDetailJson(myBandIds: [3]),
      if (concert) ...{
        'type': 'CONCERT',
        'targetBand': null,
        'inquirerBand': null,
        'recruitPostId': null,
        'inquiryStatus': null,
        'participantBands': [
          {'bandId': 3, 'name': '팀 A'},
          {'bandId': 2, 'name': '팀 B'},
        ],
      },
    })
    ..reply('GET /api/v1/chat-rooms/3/messages', chatPageJson([]))
    ..reply('PATCH /api/v1/chat-rooms/3/read', null);
  final chat = RemoteChatRepository(
    service: ChatService(chatTestDio(api)),
    myBands: chatTestMemberships(api),
    socket: FakeChatSocket(),
    readAccessToken: () async => 'test-token',
    expiry: SessionExpiry(),
  );
  addTearDown(chat.dispose);
  return chat;
}

PushMessage _chatPush(String id, {String? title = '공연 제목'}) => PushMessage(
  title: title,
  body: '대화 내용',
  data: {'type': 'CHAT_MESSAGE', 'targetType': 'CHAT_ROOM', 'targetId': id},
);

void main() {
  group('토큰', () {
    testWidgets('로그인하면 토큰을 등록하고, 로그아웃하면 서버 삭제 없이 기기 토큰만 버린다', (tester) async {
      final push = _FakePushService();
      final tokens = _RecordingTokens();
      final container = await _open(tester, push: push, tokens: tokens);

      expect(tokens.registered, ['token-1']);

      await container.read(sessionProvider.notifier).signOut();
      await tester.pumpAndSettle();

      expect(tokens.unregistered, 0, reason: '로그아웃하면 서버가 지운다');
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

    testWidgets('토큰을 보내는 도중 로그아웃해도 기기 토큰을 버린다', (tester) async {
      final push = _FakePushService();
      final tokens = _RecordingTokens()..registerResponse = Completer();
      final container = await _open(tester, push: push, tokens: tokens);
      expect(tokens.registered, ['token-1']);

      await container.read(sessionProvider.notifier).signOut();
      await tester.pumpAndSettle();
      tokens.registerResponse!.complete();
      await tester.pumpAndSettle();

      expect(push.deleted, 1);
    });

    testWidgets('OS 알림 권한이 없으면 토큰을 받지 않고 서버 토큰을 지운다', (tester) async {
      final push = _FakePushService(permitted: false);
      final tokens = _RecordingTokens();
      final container = await _open(tester, push: push, tokens: tokens);

      expect(push.tokenCount, 0);
      expect(tokens.registered, isEmpty);
      expect(tokens.unregistered, 1);

      // 보낸 토큰이 없으니 로그아웃해도 버릴 것이 없다.
      await container.read(sessionProvider.notifier).signOut();
      await tester.pumpAndSettle();
      expect(push.deleted, 0);
    });

    testWidgets('토큰이 바뀌면 다시 등록한다', (tester) async {
      final push = _FakePushService();
      final tokens = _RecordingTokens();
      await _open(tester, push: push, tokens: tokens);

      push.refreshes.add('token-new');
      await tester.pumpAndSettle();

      expect(tokens.registered, ['token-1', 'token-new']);
    });

    testWidgets('등록이 실패해도 앱은 그대로고, 토큰이 바뀌면 다시 보낸다', (tester) async {
      final push = _FakePushService();
      final tokens = _RecordingTokens()
        ..registerError = const NotificationFailure(
          NotificationFailureReason.network,
        );
      final container = await _open(tester, push: push, tokens: tokens);
      expect(_path(container), AppRoutes.home);

      tokens.registerError = null;
      push.refreshes.add('token-new');
      await tester.pumpAndSettle();

      expect(tokens.registered, ['token-1', 'token-new']);
    });

    testWidgets('기기 토큰을 받지 못하면 등록하지 않고 앱은 그대로다', (tester) async {
      final push = _FakePushService()..tokenError = StateError('APNs 없음');
      final tokens = _RecordingTokens();
      final container = await _open(tester, push: push, tokens: tokens);

      expect(tokens.registered, isEmpty);
      expect(_path(container), AppRoutes.home);
    });

    testWidgets('허용 팝업·설정으로 권한이 바뀌었다고 알리면 그 권한대로 등록하거나 지운다', (tester) async {
      final push = _FakePushService(permitted: false);
      final tokens = _RecordingTokens();
      final container = await _open(tester, push: push, tokens: tokens);
      expect(tokens.unregistered, 1);
      final revision = container.read(pushPreferenceRevisionProvider.notifier);

      push.permitted = true;
      revision.bump();
      await tester.pumpAndSettle();
      expect(tokens.registered, ['token-1']);

      push.permitted = false;
      revision.bump();
      await tester.pumpAndSettle();
      expect(tokens.unregistered, 2);
      expect(tokens.registered, ['token-1']);
    });

    testWidgets('앱으로 돌아오면 알림을 다시 읽고, OS 권한이 바뀌었을 때만 토큰을 다시 맞춘다', (
      tester,
    ) async {
      final push = _FakePushService();
      final tokens = _RecordingTokens();
      final container = await _open(tester, push: push, tokens: tokens);
      expect(tokens.registered, ['token-1']);

      _leaveAndReturn(tester);
      await tester.pumpAndSettle();
      expect(container.read(notificationRevisionProvider), 1);
      expect(tokens.registered, ['token-1'], reason: '권한이 그대로다');

      // OS 설정에서 알림을 끄고 돌아왔다.
      push.permitted = false;
      _leaveAndReturn(tester);
      await tester.pumpAndSettle();
      expect(tokens.unregistered, 1);

      // 다시 켜고 돌아왔다.
      push.permitted = true;
      _leaveAndReturn(tester);
      await tester.pumpAndSettle();
      expect(tokens.registered, ['token-1', 'token-2']);
    });

    testWidgets('계정을 바꾸면 새 계정으로 다시 등록한다', (tester) async {
      final push = _FakePushService();
      final tokens = _RecordingTokens();
      final container = await _open(tester, push: push, tokens: tokens);
      final session = container.read(sessionProvider.notifier);

      await session.signOut();
      await tester.pumpAndSettle();
      await session.signIn(const Session(accessToken: 'other-account'));
      await tester.pumpAndSettle();

      expect(tokens.registered, ['token-1', 'token-2']);
      expect(tokens.unregistered, 0);
    });
  });

  group('푸시 열기', () {
    testWidgets('푸시를 누르면 알림 화면이 열리고 서버 목록을 보인다', (tester) async {
      final push = _FakePushService();
      final container = await _open(
        tester,
        push: push,
        notifications: FakeNotificationRepository([testNotification(1)]),
      );

      push.opened.add(_inquiry);
      await tester.pumpAndSettle();

      expect(_path(container), AppRoutes.notifications);
      expect(find.byType(NotificationListView), findsOneWidget);
      expect(_row(1), findsOneWidget);
    });

    PushMessage serverPush({String? targetType, String? targetId}) =>
        PushMessage(
          title: '겨울 합동공연 새 공지가 올라왔어요',
          data: {
            'type': 'NOTICE_POSTED',
            'notificationId': '101',
            'targetType': ?targetType,
            'targetId': ?targetId,
          },
        );

    testWidgets('서버 푸시를 누르면 그 알림을 읽음으로 바꾸고 대상 화면을 연다', (tester) async {
      final push = _FakePushService();
      final notifications = FakeNotificationRepository([testNotification(101)]);
      final container = await _open(
        tester,
        push: push,
        notifications: notifications,
      );

      push.opened.add(serverPush(targetType: 'CONCERT', targetId: '12'));
      await tester.pump();

      expect(_path(container), AppRoutes.showOf('12'));
      expect(notifications.markReadIds, [101]);
    });

    testWidgets('대상이 없는 푸시를 누르면 읽음으로 바꾸고 알림 화면을 연다', (tester) async {
      final push = _FakePushService();
      final notifications = FakeNotificationRepository([testNotification(101)]);
      final container = await _open(
        tester,
        push: push,
        notifications: notifications,
      );

      push.opened.add(serverPush());
      await tester.pumpAndSettle();

      expect(_path(container), AppRoutes.notifications);
      expect(notifications.markReadIds, [101]);
      expect(_row(101), findsOneWidget);
    });

    testWidgets('티켓 신청 푸시를 누르면 읽음으로 바꾸고 그 신청의 공연을 찾는 화면을 연다', (tester) async {
      final push = _FakePushService();
      final notifications = FakeNotificationRepository([testNotification(101)]);
      final container = await _open(
        tester,
        push: push,
        notifications: notifications,
      );

      push.opened.add(
        serverPush(targetType: 'TICKET_APPLICATION', targetId: '7'),
      );
      await tester.pump();

      expect(_path(container), AppRoutes.ticketBookingOf('7'));
      expect(notifications.markReadIds, [101]);
    });

    testWidgets('읽음 처리가 실패해도 대상 화면은 연다', (tester) async {
      final push = _FakePushService();
      final notifications = FakeNotificationRepository()
        ..markReadError = const NotificationFailure(
          NotificationFailureReason.network,
        );
      final container = await _open(
        tester,
        push: push,
        notifications: notifications,
      );

      push.opened.add(serverPush(targetType: 'CONCERT', targetId: '12'));
      await tester.pump();

      expect(_path(container), AppRoutes.showOf('12'));
    });

    testWidgets('새 메시지 푸시를 누르면 알림 ID 없이도 해당 방을 연다', (tester) async {
      final push = _FakePushService();
      final notifications = FakeNotificationRepository();
      final container = await _open(
        tester,
        push: push,
        chat: _chat(ChatApiStub()),
        notifications: notifications,
      );
      push.opened.add(_chatPush('3'));
      await tester.pumpAndSettle();
      expect(_path(container), AppRoutes.chatRoomOf('3'));
      expect(find.byType(MessageInputBar), findsOneWidget);
      expect(find.byType(PushBanner), findsNothing);
      expect(notifications.markReadIds, isEmpty);
    });

    testWidgets('채팅을 열지 않은 세션은 푸시나 앱 복귀로 채팅 저장소를 만들지 않는다', (tester) async {
      final push = _FakePushService();
      final container = await _open(tester, push: push);
      expect(container.exists(chatRemoteRepositoryProvider), isFalse);
      push.foreground.add(
        const PushMessage(data: {'targetType': 'CHAT_ROOM', 'targetId': '3'}),
      );
      await tester.pumpAndSettle();
      _leaveAndReturn(tester);
      await tester.pumpAndSettle();
      expect(container.exists(chatRemoteRepositoryProvider), isFalse);
    });

    for (final resume in [false, true]) {
      testWidgets(
        '소켓 연결 전 열린 문의방은 ${resume ? '앱 복귀' : '해당 방의 푸시'}로 첫 메시지를 복구한다',
        (tester) async {
          const get = 'GET /api/v1/chat-rooms/3/messages';
          final api = ChatApiStub();
          final push = _FakePushService();
          final container = await _open(tester, push: push, chat: _chat(api));
          container.read(routerProvider).go(AppRoutes.chatRoomOf('3'));
          await tester.pumpAndSettle();
          expect(find.byType(MessageInputBar), findsOneWidget);
          expect(find.byType(MessageBubble), findsNothing);
          expect(api.requestsTo(get), hasLength(1));

          push.foreground.add(
            const PushMessage(
              data: {'targetType': 'CHAT_ROOM', 'targetId': '4'},
            ),
          );
          await tester.pumpAndSettle();
          expect(api.requestsTo(get), hasLength(1));
          api.reply(get, chatPageJson([10]));
          if (resume) {
            _leaveAndReturn(tester);
          } else {
            push.foreground.add(_chatPush('3', title: '상대 밴드'));
          }
          await tester.pumpAndSettle();
          expect(find.byType(PushBanner), findsNothing);
          expect(api.requestsTo(get), hasLength(2));
          expect(find.byType(MessageBubble), findsOneWidget);
          expect(
            tester.widget<MessageBubble>(find.byType(MessageBubble)).message,
            chatMessageJson(10)['content'],
          );
          expect(api.requests.where((r) => r.method == 'POST'), isEmpty);
          push.foreground.add(
            const PushMessage(
              data: {'targetType': 'CHAT_ROOM', 'targetId': '3'},
            ),
          );
          await tester.pumpAndSettle();
          expect(api.requestsTo(get), hasLength(2));
          expect(find.byType(MessageBubble), findsOneWidget);
        },
      );
    }

    testWidgets('다른 화면 위에 연 공연방의 새 메시지는 작성 중인 입력창을 가리지 않는다', (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      tester.view.viewPadding = const FakeViewPadding(bottom: 34);
      addTearDown(tester.view.reset);
      final push = _FakePushService();
      final container = await _open(
        tester,
        push: push,
        chat: _chat(ChatApiStub(), concert: true),
      );
      final router = container.read(routerProvider);
      unawaited(router.push<void>(AppRoutes.chatRoomOf('3')));
      await tester.pumpAndSettle();
      expect(find.byType(ConcertChatRoomView), findsOneWidget);
      final field = find.descendant(
        of: find.byType(MessageInputBar),
        matching: find.byType(TextField),
      );
      const draft = '보내기 전 내용';
      await tester.enterText(field, draft);
      tester.view.viewInsets = const FakeViewPadding(bottom: 310);
      await tester.pump();
      final revision = container.read(notificationRevisionProvider);
      for (final title in ['공연 제목', null]) {
        push.foreground.add(_chatPush('3', title: title));
        await tester.pumpAndSettle();
        expect(find.byType(PushBanner), findsNothing);
        expect(field.hitTestable(), findsOneWidget);
        expect(tester.widget<TextField>(field).controller!.text, draft);
      }
      expect(container.read(notificationRevisionProvider), revision + 2);
      push.foreground.add(_chatPush('30'));
      await tester.pumpAndSettle();
      final banner = find.byType(PushBanner);
      expect(banner, findsOneWidget);
      expect(
        tester.getBottomLeft(banner).dy,
        lessThan(tester.getTopLeft(field).dy),
      );
      expect(tester.widget<TextField>(field).controller!.text, draft);
      expect(field.hitTestable(), findsOneWidget);
      expect(_path(container), AppRoutes.chatRoomOf('3'));
    });

    testWidgets('좁은 화면에서 키보드가 올라와도 다른 방 알림은 입력창 위쪽에 보인다', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final push = _FakePushService();
      final container = await _open(
        tester,
        push: push,
        chat: _chat(ChatApiStub(), concert: true),
      );
      container.read(routerProvider).go(AppRoutes.chatRoomOf('3'));
      await tester.pumpAndSettle();
      final field = find.descendant(
        of: find.byType(MessageInputBar),
        matching: find.byType(TextField),
      );
      await tester.enterText(field, '작성 중');
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.pumpAndSettle();
      final incoming = _chatPush('4', title: '봄맞이 정기 합동공연 리허설 문의');
      push.foreground.add(incoming);
      await tester.pumpAndSettle();
      final banner = find.byType(PushBanner);
      expect(tester.getTopLeft(banner).dy, greaterThanOrEqualTo(0));
      expect(
        tester.getBottomLeft(banner).dy,
        lessThan(tester.getTopLeft(field).dy),
      );
      expect(tester.widget<PushBanner>(banner).title, incoming.title);
      expect(field.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('공연방 참여자 패널을 보는 동안에도 같은 방의 제목을 다시 띄우지 않는다', (tester) async {
      final push = _FakePushService();
      final container = await _open(
        tester,
        push: push,
        chat: _chat(ChatApiStub(), concert: true),
      );
      final router = container.read(routerProvider);
      router.go(AppRoutes.chatRoomOf('3'));
      await tester.pumpAndSettle();
      unawaited(router.push<void>(AppRoutes.chatMembersOf('3')));
      await tester.pumpAndSettle();
      expect(_path(container), AppRoutes.chatMembersOf('3'));
      push.foreground.add(_chatPush('3'));
      await tester.pumpAndSettle();
      expect(find.byType(PushBanner), findsNothing);
      router.pop();
      await tester.pumpAndSettle();
      expect(find.byType(PushBanner), findsNothing);
    });

    testWidgets('알림이 열리는 도중 또는 대기 중에 방에 들어가면 오래된 채팅 안내를 남기지 않는다', (
      tester,
    ) async {
      final push = _FakePushService();
      final container = await _open(
        tester,
        push: push,
        chat: _chat(ChatApiStub()),
      );
      final router = container.read(routerProvider);
      push.foreground.add(_chatPush('3'));
      await tester.pump();
      push.foreground.add(_chatPush('3'));
      unawaited(router.push<void>(AppRoutes.chatRoomOf('3')));
      await tester.pumpAndSettle();
      expect(find.byType(PushBanner), findsNothing);
      expect(tester.takeException(), isNull);
      router.pop();
      await tester.pumpAndSettle();
      push.foreground.add(_chatPush('3'));
      await tester.pumpAndSettle();
      expect(find.byType(PushBanner), findsOneWidget);
    });

    testWidgets('다른 방의 새 안내를 이전 방에 들어갈 때 같이 닫지 않는다', (tester) async {
      final push = _FakePushService();
      final container = await _open(
        tester,
        push: push,
        chat: _chat(ChatApiStub()),
      );
      push.foreground.add(_chatPush('3', title: '먼저 온 안내'));
      await tester.pumpAndSettle();
      final other = _chatPush('33', title: '다음 안내');
      push.foreground.add(other);
      await tester.pumpAndSettle();
      unawaited(
        container.read(routerProvider).push<void>(AppRoutes.chatRoomOf('3')),
      );
      await tester.pumpAndSettle();
      final banner = find.byType(PushBanner);
      expect(tester.widget<PushBanner>(banner).title, other.title);
      expect(find.byType(TextField).hitTestable(), findsOneWidget);
    });

    testWidgets('먼저 뜬 채팅 푸시도 해당 방에 들어가면 닫히고 다른 안내는 남는다', (tester) async {
      final push = _FakePushService();
      final container = await _open(
        tester,
        push: push,
        chat: _chat(ChatApiStub()),
      );
      push.foreground.add(_chatPush('3'));
      await tester.pumpAndSettle();
      expect(find.byType(PushBanner), findsOneWidget);
      final router = container.read(routerProvider);
      unawaited(router.push<void>(AppRoutes.chatRoomOf('3')));
      await tester.pumpAndSettle();
      expect(find.byType(PushBanner), findsNothing);
      push.foreground.add(serverPush(targetType: 'CHAT_ROOM', targetId: '3'));
      await tester.pumpAndSettle();
      expect(find.byType(PushBanner), findsOneWidget);
    });

    testWidgets('채팅 제목이 보일 때 로그아웃하면 이전 계정의 안내를 닫는다', (tester) async {
      final push = _FakePushService();
      final container = await _open(tester, push: push);
      push.foreground.add(_chatPush('3'));
      await tester.pumpAndSettle();
      expect(find.byType(PushBanner), findsOneWidget);
      await container.read(sessionProvider.notifier).signOut();
      await tester.pumpAndSettle();
      expect(find.byType(PushBanner), findsNothing);
    });

    testWidgets('앱을 켜 둔 동안 받은 푸시는 화면 위에 제목과 내용을 보이고 잠시 뒤 사라진다', (tester) async {
      final push = _FakePushService();
      await _open(tester, push: push);

      final message = _chatPush('3');
      push.foreground.add(message);
      await tester.pumpAndSettle();

      final banner = find.byType(PushBanner);
      for (final text in [message.title!, message.body!]) {
        expect(
          find.descendant(of: banner, matching: find.text(text)),
          findsOneWidget,
        );
      }
      expect(
        tester.getBottomLeft(banner).dy,
        lessThan(tester.view.physicalSize.height / 3),
      );

      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(banner, findsNothing);
    });

    testWidgets('배너를 누르면 푸시를 누른 것처럼 그 방을 열고 배너를 닫는다', (tester) async {
      final push = _FakePushService();
      final container = await _open(
        tester,
        push: push,
        chat: _chat(ChatApiStub()),
      );
      push.foreground.add(_chatPush('3'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(PushBanner));
      await tester.pumpAndSettle();
      expect(_path(container), AppRoutes.chatRoomOf('3'));
      expect(find.byType(PushBanner), findsNothing);
    });

    testWidgets('배너를 위로 밀면 이동하지 않고 닫는다', (tester) async {
      final push = _FakePushService();
      final container = await _open(tester, push: push);
      push.foreground.add(_chatPush('3'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(PushBanner), const Offset(0, -60));
      await tester.pumpAndSettle();
      expect(find.byType(PushBanner), findsNothing);
      expect(_path(container), AppRoutes.home);
    });

    testWidgets('배너를 밀어 닫는 중에 온 새 푸시는 이어지는 드래그로 닫히지 않는다', (tester) async {
      final push = _FakePushService();
      await _open(tester, push: push);
      push.foreground.add(_chatPush('3'));
      await tester.pumpAndSettle();
      final banner = find.byType(PushBanner);
      final drag = await tester.startGesture(tester.getCenter(banner));
      await drag.moveBy(const Offset(0, -30));
      await drag.moveBy(const Offset(0, -10));
      await tester.pump();

      const next = PushMessage(title: '다음 푸시', body: '새 내용', data: {});
      push.foreground.add(next);
      await tester.pump();
      await tester.pump();
      await drag.moveBy(const Offset(0, -10));
      await drag.up();
      await tester.pumpAndSettle();

      expect(tester.widget<PushBanner>(banner).title, next.title);
    });

    testWidgets('제목·본문이 없는 푸시는 배너 없이 다시 읽기만 한다', (tester) async {
      final push = _FakePushService();
      final container = await _open(
        tester,
        push: push,
        notifications: FakeNotificationRepository(),
      );

      push.foreground.add(const PushMessage());
      await tester.pump();

      expect(find.byType(PushBanner), findsNothing);
      expect(container.read(notificationRevisionProvider), 1);
    });

    testWidgets('꺼진 앱을 연 푸시도 알림 화면을 연다', (tester) async {
      final container = await _open(
        tester,
        push: _FakePushService(initial: _inquiry),
        notifications: FakeNotificationRepository([testNotification(1)]),
      );

      expect(_path(container), AppRoutes.notifications);
      expect(_row(1), findsOneWidget);
    });

    testWidgets('로그인 전에 누른 푸시는 로그인이 끝난 뒤 연다', (tester) async {
      final push = _FakePushService();
      final container = await _open(
        tester,
        push: push,
        signedIn: false,
        notifications: FakeNotificationRepository([testNotification(1)]),
      );
      push.opened.add(_inquiry);
      await tester.pumpAndSettle();
      expect(_path(container), AppRoutes.login);

      await container
          .read(sessionProvider.notifier)
          .signIn(const Session(accessToken: 'new-token'));
      await tester.pumpAndSettle();

      expect(_path(container), AppRoutes.notifications);
      expect(_row(1), findsOneWidget);
    });

    testWidgets('알림 화면을 보는 중에 푸시가 오면 고른 칩은 두고 서버 목록을 다시 읽는다', (tester) async {
      final push = _FakePushService();
      final notifications = FakeNotificationRepository([testNotification(1)]);
      final container = await _open(
        tester,
        push: push,
        notifications: notifications,
      );
      container.read(routerProvider).push(AppRoutes.notifications);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('notifications_chip_inquiry')),
      );
      await tester.pumpAndSettle();

      notifications.items.insertAll(0, [
        testNotification(2),
        testNotification(3, category: NotificationCategory.ticket),
      ]);
      push.foreground.add(_inquiry);
      await tester.pumpAndSettle();

      expect(_row(2), findsOneWidget);
      expect(_row(3), findsNothing, reason: '문의 칩을 고른 상태다');
      expect(notifications.fetchedPages, [1, 1]);
    });

    testWidgets('로그아웃 상태에서 받은 푸시는 목록을 읽지 않는다', (tester) async {
      final push = _FakePushService();
      final notifications = FakeNotificationRepository();
      final container = await _open(
        tester,
        push: push,
        signedIn: false,
        notifications: notifications,
      );

      push.foreground.add(_inquiry);
      await tester.pumpAndSettle();

      expect(container.read(notificationRevisionProvider), 0);
    });

    testWidgets('푸시로 연 알림 화면에서 시스템 뒤로 가기를 하면 홈으로 돌아간다', (tester) async {
      final push = _FakePushService();
      final container = await _open(
        tester,
        push: push,
        notifications: FakeNotificationRepository(),
      );
      push.opened.add(const PushMessage(body: '새 공지'));
      await tester.pumpAndSettle();
      expect(find.byType(NotificationListView), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(_path(container), AppRoutes.home);
    });

    // 꺼진 앱은 첫 화면을 만들기 전에 푸시를 받는다. 홈 위에 쌓아야 뒤로 가기가 앱을 닫지 않는다.
    for (final (name, data, path) in [
      ('알림 화면', <String, String>{}, AppRoutes.notifications),
      ('대상 화면', {'targetType': 'CONCERT', 'targetId': '12'}, '/shows/12'),
    ]) {
      testWidgets('꺼진 앱을 연 푸시는 $name을 홈 위에 열고, 시스템 뒤로 가기로 홈에 돌아간다', (
        tester,
      ) async {
        final container = await _open(
          tester,
          push: _FakePushService(
            initial: PushMessage(body: '새 공지', data: data),
          ),
          notifications: FakeNotificationRepository(),
        );
        final router = container.read(routerProvider);
        expect(_path(container), path);
        expect(router.canPop(), isTrue);

        expect(await tester.binding.handlePopRoute(), isTrue);
        await tester.pumpAndSettle();

        expect(_path(container), AppRoutes.home);
      });
    }

    testWidgets('로그인 전에 누른 푸시도 홈 위에 열어 뒤로 가기로 홈에 돌아간다', (tester) async {
      final push = _FakePushService();
      final container = await _open(
        tester,
        push: push,
        signedIn: false,
        notifications: FakeNotificationRepository(),
      );
      push.opened.add(_inquiry);
      await tester.pumpAndSettle();

      await container
          .read(sessionProvider.notifier)
          .signIn(const Session(accessToken: 'new-token'));
      await tester.pumpAndSettle();
      expect(_path(container), AppRoutes.notifications);

      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();

      expect(_path(container), AppRoutes.home);
    });
  });

  testWidgets('홈 종 점은 안 읽은 알림이 있을 때 보이고, 모두 읽고 돌아오면 사라진다', (tester) async {
    final push = _FakePushService();
    final container = await _open(
      tester,
      push: push,
      notifications: FakeNotificationRepository([testNotification(1)]),
    );
    expect(find.byKey(HomeView.unreadDotKey), findsOneWidget);

    await tester.tap(find.byKey(HomeView.notificationsKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(NotificationListView.markAllReadKey));
    await tester.pumpAndSettle();
    container.read(routerProvider).pop();
    await tester.pumpAndSettle();

    expect(_path(container), AppRoutes.home);
    expect(find.byKey(HomeView.unreadDotKey), findsNothing);
  });

  testWidgets('계정을 바꾸면 이전 계정의 알림이 보이지 않는다', (tester) async {
    final push = _FakePushService();
    final container = await _open(
      tester,
      push: push,
      sessions: [
        FakeNotificationRepository([testNotification(1)]),
        FakeNotificationRepository(),
      ],
    );
    container.read(routerProvider).push(AppRoutes.notifications);
    await tester.pumpAndSettle();
    expect(_row(1), findsOneWidget);

    final session = container.read(sessionProvider.notifier);
    await session.signOut();
    await tester.pumpAndSettle();
    await session.signIn(const Session(accessToken: 'other-account'));
    await tester.pumpAndSettle();
    container.read(routerProvider).push(AppRoutes.notifications);
    await tester.pumpAndSettle();

    expect(find.byKey(NotificationListView.emptyKey), findsOneWidget);
    expect(_row(1), findsNothing);
  });
}
