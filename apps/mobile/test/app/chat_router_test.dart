import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/app.dart';
import 'package:highfive/app/chat_composition.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/app/providers.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/features/auth/models/session.dart';
import 'package:highfive/features/auth/presentation/view_models/session_view_model.dart';
import 'package:highfive/features/chat/data/repositories/chat_demo_fixture.dart';
import 'package:highfive/features/chat/models/inquiry_decision.dart';
import 'package:highfive/features/chat/presentation/views/chat_list_view.dart';
import 'package:highfive/features/chat/presentation/views/chat_room_view.dart';
import 'package:highfive/features/chat/models/chat_inbox_item.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/data/repositories/remote_chat_repository.dart';
import 'package:highfive/features/chat/data/services/chat_service.dart';
import 'package:highfive/features/chat/presentation/widgets/chat_status.dart';
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';
import 'package:highfive/features/auth/presentation/providers/session_providers.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/features/home/presentation/providers/home_providers.dart';
import 'package:highfive/features/my_page/presentation/views/settings_view.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_management_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_my_concerts_repository.dart';
import 'package:highfive/features/performances/presentation/providers/my_concerts_providers.dart';
import 'package:highfive/features/performances/presentation/views/concert_detail_view.dart';
import 'package:highfive/features/performances/models/host_band.dart';
import 'package:highfive/features/performances/data/repositories/host_band_repository.dart';
import 'package:highfive/features/performances/presentation/providers/concert_creation_providers.dart';
import 'package:highfive/features/performances/presentation/widgets/host_band_picker_sheet.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_post_repository.dart';
import 'package:highfive/features/recruitments/models/recruit_post_detail.dart';
import 'package:highfive/features/recruitments/presentation/providers/recruit_post_providers.dart';
import 'package:highfive/features/recruitments/presentation/views/recruit_post_detail_view.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';
import 'package:highfive/shared/widgets/app_bottom_nav_bar.dart';
import 'package:highfive/shared/widgets/app_tab_list.dart';
import 'package:highfive/shared/widgets/message/chat_top_bar.dart';
import 'package:highfive/shared/widgets/message/message_bubble.dart';
import 'package:highfive/shared/widgets/message/message_input_bar.dart';
import 'package:highfive/shared/widgets/message/post_link_bar.dart';

import '../features/chat/data/chat_api_stub.dart';
import '../features/recruitments/fake_recruit_post_list_repository.dart';
import '../helpers/recruit_post_detail_sample.dart';

class _Posts extends Fake implements RecruitPostRepository {
  _Posts({this.mine = false});
  final bool mine;

  @override
  Future<RecruitPostDetail> fetchDetail(int id) async =>
      recruitPostDetailSample(recruitPostId: id, mine: mine);
}

class _Session extends SessionViewModel {
  final logoutGate = Completer<void>();
  @override
  Future<Session?> build() async => const Session(accessToken: 'fake-test');
  @override
  Future<void> logout() => logoutGate.future;
}

void main() {
  final concertScope = sessionConcertRepositoryProvider.overrideWith(
    (ref) => FakeConcertManagementRepository(
      FakeConcertRepository(),
      FakeConcertParticipantsRepository(),
    ),
  );
  final homePosts = homeRecruitPostRepositoryProvider.overrideWith(
    (_) => FakeRecruitPostListRepository(),
  );
  Future<ProviderContainer> startRemote(
    WidgetTester tester,
    ChatApiStub api, {
    List<Override> overrides = const [],
  }) async {
    final expiry = SessionExpiry();
    final repository = RemoteChatRepository(
      service: ChatService(chatTestDio(api)),
      myBands: chatTestMemberships(api),
      socket: FakeChatSocket(),
      readAccessToken: () async => 'test-token',
      expiry: expiry,
    );
    addTearDown(repository.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          concertScope,
          appEnvProvider.overrideWithValue(
            const AppEnv(
              flavor: Flavor.prod,
              apiBaseUrl: '',
              kakaoNativeAppKey: '',
              googleIosClientId: '',
              googleServerClientId: '',
            ),
          ),
          sessionProvider.overrideWith(_Session.new),
          sessionExpiryProvider.overrideWithValue(expiry),
          homePosts,
          chatRepositoryFactoryProvider.overrideWithValue(() => repository),
          ...overrides,
        ],
        child: const HighfiveApp(),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(HighfiveApp)));
  }

  testWidgets('문의방에서 본 메시지만 읽음 처리하고 돌아오면 서버가 준 방별 배지를 표시한다', (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final api = ChatApiStub();
    const inbox = 'GET /api/v1/chat-rooms';
    const read = 'PATCH /api/v1/chat-rooms/3/read';
    Map<String, Object?> page(int firstCount) => {
      'content': [
        for (final (id, count) in [(3, firstCount), (4, 7)])
          {
            'chatRoomId': id,
            'type': 'INQUIRY',
            'direction': 'RECEIVED',
            'inquiryStatus': 'PENDING',
            'concertTitle': '공연',
            'counterpartBand': {'bandId': id, 'name': '문의 밴드 $id'},
            'lastActivityAt': '2026-11-29T14:00:00',
            'unreadCount': count,
          },
      ],
      'hasNext': false,
    };
    api
      ..reply(inbox, page(2))
      ..reply('GET /api/v1/chat-rooms/3', {
        ...chatDetailJson(),
        'myLastReadMessageId': 9,
      })
      ..reply('GET /api/v1/chat-rooms/3/messages', chatPageJson([11, 10]))
      ..reply(read, null);
    final container = await startRemote(tester, api);
    final router = container.read(routerProvider)..go(AppRoutes.chat);
    await tester.pumpAndSettle();
    Finder room(int id) => find.byKey(ValueKey('chat_inbox_room_$id'));
    Finder badge(int id, int n) =>
        find.descendant(of: room(id), matching: find.text('$n'));
    expect(badge(3, 2), findsOneWidget);
    expect(badge(4, 7), findsOneWidget);
    expect(api.requestsTo(read), isEmpty);

    // 새 메시지 하나가 들어온 서버의 다음 조회 결과. 로컬에서 0으로 지우면 안 된다.
    api.reply(inbox, page(1));
    await tester.tap(room(3));
    await tester.pumpAndSettle();
    expect(find.byType(ChatRoomView), findsOneWidget);
    expect(api.requestsTo(read).map((r) => r.data), [
      {'lastReadMessageId': 11},
    ]);
    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();
    expect(router.state.matchedLocation, AppRoutes.chat);
    expect(badge(3, 1), findsOneWidget);
    expect(badge(4, 7), findsOneWidget);
    expect(api.requestsTo('PATCH /api/v1/chat-rooms/4/read'), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('직접 연 문의방에서 연결된 공고를 보고 같은 방과 메시지함으로 돌아간다', (tester) async {
    const postId = 41;
    final api = ChatApiStub()
      ..reply('GET /api/v1/chat-rooms', {'content': [], 'hasNext': false})
      ..reply('GET /api/v1/chat-rooms/3', {
        ...chatDetailJson(),
        'recruitPostId': postId,
      })
      ..reply('GET /api/v1/chat-rooms/3/messages', chatPageJson([]));
    final container = await startRemote(
      tester,
      api,
      overrides: [recruitPostRepositoryProvider.overrideWithValue(_Posts())],
    );
    final router = container.read(routerProvider);
    final room = AppRoutes.chatRoomOf('3');
    router.go(room);
    await tester.pumpAndSettle();

    final details = tester
        .widget<PostLinkBar>(find.byType(PostLinkBar))
        .details;
    expect(details, ['10.12(월)', '서울 마포구', '홍대 놀이터']);
    await tester.tap(find.byType(PostLinkBar));
    await tester.pumpAndSettle();
    expect(router.state.matchedLocation, AppRoutes.recruitDetailOf('$postId'));
    expect(
      tester
          .widget<RecruitPostDetailView>(find.byType(RecruitPostDetailView))
          .recruitPostId,
      postId,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(router.state.matchedLocation, room);
    expect(tester.widget<ChatRoomView>(find.byType(ChatRoomView)).roomId, '3');
    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();
    expect(router.state.matchedLocation, AppRoutes.chat);
    expect(tester.takeException(), isNull);
  });

  for (final postId in [null, 0, -1]) {
    testWidgets('문의방의 공고 번호가 $postId 이면 공고 이동을 제공하지 않는다', (tester) async {
      final api = ChatApiStub()
        ..reply('GET /api/v1/chat-rooms', {'content': [], 'hasNext': false})
        ..reply('GET /api/v1/chat-rooms/3', {
          ...chatDetailJson(),
          'recruitPostId': postId,
        })
        ..reply('GET /api/v1/chat-rooms/3/messages', chatPageJson([]));
      final container = await startRemote(tester, api);
      final router = container.read(routerProvider)
        ..go(AppRoutes.chatRoomOf('3'));
      await tester.pumpAndSettle();
      final link = tester.widget<PostLinkBar>(find.byType(PostLinkBar));
      expect(link.showAction, isFalse);
      expect(link.onTap, isNull);
      expect(router.state.matchedLocation, AppRoutes.chatRoomOf('3'));
    });
  }

  testWidgets('새 공고 문의의 첫 전송 중 공고로 돌아갔다가 재입장해도 한 번만 보인다', (tester) async {
    const create = 'POST /api/v1/chat-rooms/inquiries';
    const history = 'GET /api/v1/chat-rooms/3/messages';
    const send = 'POST /api/v1/chat-rooms/3/messages';
    const content = '첫 공연 문의';
    final api = ChatApiStub()
      ..reply('GET /api/v1/chat-rooms', {'content': [], 'hasNext': false})
      ..reply(create, {'chatRoomId': 3, 'created': true}, status: 201)
      ..reply(create, {'chatRoomId': 3, 'created': false})
      ..reply('GET /api/v1/chat-rooms/3', chatDetailJson())
      ..reply(history, chatPageJson([]))
      ..reply('PATCH /api/v1/chat-rooms/3/read', null);
    final pending = api.hold(send);
    final container = await startRemote(
      tester,
      api,
      overrides: [
        recruitPostRepositoryProvider.overrideWithValue(_Posts()),
        hostBandRepositoryProvider.overrideWithValue(
          const FakeHostBandRepository(
            bands: [HostBand.authenticated(id: 2, name: '대표 밴드')],
          ),
        ),
      ],
    );
    final router = container.read(routerProvider);
    final post = AppRoutes.recruitDetailOf('11');
    router.go(post);
    await tester.pumpAndSettle();
    Future<void> inquire() async {
      await tester.tap(find.byKey(RecruitPostDetailView.inquireKey));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, AppRoutes.chatRoomOf('3'));
    }

    await inquire();
    final input = find.byType(MessageInputBar);
    await tester.enterText(
      find.descendant(of: input, matching: find.byType(TextField)),
      content,
    );
    await tester.pump();
    await tester.tap(
      find.byTooltip(tester.widget<MessageInputBar>(input).sendLabel),
    );
    await tester.pump(Duration.zero);
    expect(api.requestsTo(send).single.data, {'content': content});
    final bar = tester.widget<ChatTopBar>(find.byType(ChatTopBar));
    await tester.tap(find.byTooltip(bar.backTooltip));
    await tester.pumpAndSettle();
    expect(router.state.matchedLocation, post);

    await inquire();
    expect(find.byType(MessageBubble), findsNothing);
    final message = chatMessageJson(10, content: content);
    api.reply(history, {
      ...chatPageJson([]),
      'messages': [message],
    });
    pending.complete(message);
    await tester.pumpAndSettle();
    expect(
      tester.widget<MessageBubble>(find.byType(MessageBubble)).message,
      content,
    );
    expect(api.requestsTo(send), hasLength(1));
    expect(api.requestsTo(create), hasLength(2));
  });

  for (final systemBack in [false, true]) {
    testWidgets('공고에서 연 문의방은 ${systemBack ? '시스템' : '앱바'} 뒤로 가면 같은 공고로 돌아간다', (
      tester,
    ) async {
      final api = ChatApiStub()
        ..reply('GET /api/v1/chat-rooms', {'content': [], 'hasNext': false})
        ..reply('POST /api/v1/chat-rooms/inquiries', {
          'chatRoomId': 3,
          'created': false,
        })
        ..reply('GET /api/v1/chat-rooms/3', chatDetailJson())
        ..reply('GET /api/v1/chat-rooms/3/messages', chatPageJson([]));
      final container = await startRemote(
        tester,
        api,
        overrides: [
          recruitPostRepositoryProvider.overrideWithValue(_Posts()),
          hostBandRepositoryProvider.overrideWithValue(
            const FakeHostBandRepository(
              bands: [HostBand.authenticated(id: 2, name: '대표 밴드')],
            ),
          ),
        ],
      );
      final router = container.read(routerProvider);
      final post = AppRoutes.recruitDetailOf('11');
      router.go(post);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(RecruitPostDetailView.inquireKey));
      await tester.pumpAndSettle();
      expect(find.byKey(HostBandPickerSheet.nextKey), findsNothing);
      expect(
        tester.widget<ChatRoomView>(find.byType(ChatRoomView)).roomId,
        '3',
      );

      if (systemBack) {
        await tester.binding.handlePopRoute();
      } else {
        await tester.tap(find.byTooltip('뒤로'));
      }
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, post);
      expect(find.byKey(RecruitPostDetailView.inquireKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final status in ['ACCEPTED', 'PENDING', 'REJECTED']) {
    testWidgets('원격 문의 $status 상태에서 수락한 공연만 상세로 이동한다', (tester) async {
      final concert = FakeConcertRepository.sample;
      final api = ChatApiStub()
        ..reply('GET /api/v1/chat-rooms', {'content': [], 'hasNext': false})
        ..reply('GET /api/v1/chat-rooms/3', {
          ...chatDetailJson(status: status),
          'concertId': concert.concertId,
        })
        ..reply('GET /api/v1/chat-rooms/3/messages', chatPageJson([]));
      final container = await startRemote(tester, api);
      final router = container.read(routerProvider);
      final roomPath = AppRoutes.chatRoomOf('3');
      router.go(roomPath);
      await tester.pumpAndSettle();
      expect(find.byType(ChatRoomView), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      final accepted = find.byKey(const ValueKey('inquiry_accepted'));
      if (status == 'ACCEPTED') {
        final shortcut = find.descendant(
          of: accepted,
          matching: find.byType(AppButton),
        );
        await tester.ensureVisible(shortcut);
        await tester.tap(shortcut);
        await tester.pumpAndSettle();
        expect(
          router.state.matchedLocation,
          AppRoutes.showOf('${concert.concertId}'),
        );
        expect(
          tester
              .widget<ConcertDetailView>(find.byType(ConcertDetailView))
              .concertId,
          concert.concertId,
        );
        await tester.tap(find.byTooltip('뒤로'));
        await tester.pumpAndSettle();
        expect(router.state.matchedLocation, roomPath);
      } else {
        expect(accepted, findsNothing);
        expect(
          find.byKey(const ValueKey('inquiry_rejected')),
          status == 'REJECTED' ? findsOneWidget : findsNothing,
        );
        expect(
          await container.read(appChatRepositoryProvider)!.membershipGrant('3'),
          isNull,
        );
        expect(router.state.matchedLocation, roomPath);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('내 공고에서 열 때마다 기존 메시지함의 받은 문의 탭을 선택한다', (tester) async {
    const inbox = 'GET /api/v1/chat-rooms';
    final api = ChatApiStub()..reply(inbox, {'content': [], 'hasNext': false});
    final container = await startRemote(
      tester,
      api,
      overrides: [
        recruitPostRepositoryProvider.overrideWithValue(_Posts(mine: true)),
      ],
    );
    final router = container.read(routerProvider)..go(AppRoutes.chat);
    await tester.pumpAndSettle();
    for (final id in ['5', '9']) {
      await tester.tap(
        find
            .descendant(
              of: find.byType(AppTabList),
              matching: find.byType(InkWell),
            )
            .at(ChatInboxTab.sent.index),
      );
      await tester.pumpAndSettle();
      expect(api.requestsTo(inbox).last.queryParameters['tab'], 'SENT');
      unawaited(router.push<void>(AppRoutes.recruitDetailOf(id)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(RecruitPostDetailView.inquiriesKey));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, AppRoutes.chat);
      expect(
        tester.widget<AppTabList>(find.byType(AppTabList)).selectedIndex,
        ChatInboxTab.received.index,
      );
      final query = api.requestsTo(inbox).last.queryParameters;
      expect(query['tab'], 'RECEIVED');
      expect(query.containsKey('recruitPostId'), isFalse);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('받은 문의함 주소로 처음 들어가면 처음부터 받은 문의만 조회한다', (tester) async {
    const inbox = 'GET /api/v1/chat-rooms';
    final api = ChatApiStub()..reply(inbox, {'content': [], 'hasNext': false});
    final container = await startRemote(tester, api);
    container.read(routerProvider).go(AppRoutes.chatReceived);
    await tester.pumpAndSettle();
    expect(
      api.requestsTo(inbox).map((request) => request.queryParameters['tab']),
      ['RECEIVED'],
    );
    expect(
      tester.widget<AppTabList>(find.byType(AppTabList)).selectedIndex,
      ChatInboxTab.received.index,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('늦게 도착한 받은 문의가 현재 보낸 문의 탭을 덮지 않는다', (tester) async {
    const inbox = 'GET /api/v1/chat-rooms';
    final api = ChatApiStub();
    Map<String, Object?> page(int id, String direction) => {
      'content': [
        {
          'chatRoomId': id,
          'type': 'INQUIRY',
          'direction': direction,
          'inquiryStatus': 'PENDING',
          'counterpartBand': {'bandId': id, 'name': '밴드 $id'},
          'lastActivityAt': '2026-12-03T10:00:00',
        },
      ],
      'hasNext': false,
    };
    api.reply(inbox, {'content': [], 'hasNext': false});
    final container = await startRemote(tester, api);
    container.read(routerProvider).go(AppRoutes.chat);
    await tester.pumpAndSettle();
    final requested = Completer<void>();
    final received = api.hold(inbox, requested: requested);
    Finder tab(int index) => find
        .descendant(of: find.byType(AppTabList), matching: find.byType(InkWell))
        .at(index);
    await tester.tap(tab(1));
    final timeout = tester.binding.clock.fromNowBy(chatTestTimeout);
    while (!requested.isCompleted) {
      expect(tester.binding.clock.now().isBefore(timeout), isTrue);
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(api.requestsTo(inbox).last.queryParameters['tab'], 'RECEIVED');

    api.reply(inbox, page(11, 'SENT'));
    await tester.tap(tab(2));
    await tester.pumpAndSettle();
    expect(api.requestsTo(inbox).last.queryParameters['tab'], 'SENT');
    expect(find.byKey(const ValueKey('chat_inbox_room_11')), findsOneWidget);

    received.complete(page(12, 'RECEIVED'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('chat_inbox_room_11')), findsOneWidget);
    expect(find.byKey(const ValueKey('chat_inbox_room_12')), findsNothing);
  });

  for (final useTab in [true, false]) {
    testWidgets('메시지함은 ${useTab ? '탭' : '경로'} 복귀 시 필터를 유지하고 새 목록을 받는다', (
      tester,
    ) async {
      final api = ChatApiStub();
      final summary = <String, Object?>{
        'chatRoomId': 3,
        'type': 'INQUIRY',
        'direction': 'RECEIVED',
        'inquiryStatus': 'PENDING',
        'concertId': 7,
        'concertTitle': 'Loud Sunday',
        'counterpartBand': {'bandId': 2, 'name': '소음공장'},
        'lastMessage': {'type': 'TEXT', 'content': '처음 목록'},
        'lastActivityAt': '2026-11-29T14:00:00',
      };
      const inboxRoute = 'GET /api/v1/chat-rooms';
      api.reply(inboxRoute, {
        'content': [summary],
        'hasNext': false,
      });
      final router = (await startRemote(tester, api)).read(routerProvider);
      router.go(AppRoutes.chat);
      await tester.pumpAndSettle();
      expect(find.text('처음 목록'), findsOneWidget);
      final inboxState = tester.state(find.byType(ChatListView));
      await tester.tap(
        find
            .descendant(
              of: find.byType(AppTabList),
              matching: find.byType(InkWell),
            )
            .at(1),
      );
      await tester.pumpAndSettle();
      router.go(AppRoutes.home);
      await tester.pumpAndSettle();
      api.reply(inboxRoute, {
        'content': [
          {
            ...summary,
            'lastMessage': {'type': 'TEXT', 'content': '복귀 뒤 새 메시지'},
          },
        ],
        'hasNext': false,
      });

      if (useTab) {
        await tester.tap(
          find.descendant(
            of: find.byType(AppBottomNavBar),
            matching: find.text('메시지'),
          ),
        );
      } else {
        router.go(AppRoutes.chat);
      }
      await tester.pumpAndSettle();

      expect(
        api.requestsTo(inboxRoute).last.queryParameters['tab'],
        'RECEIVED',
      );
      expect(find.text('복귀 뒤 새 메시지'), findsOneWidget);
      expect(find.text('처음 목록'), findsNothing);
      expect(tester.state(find.byType(ChatListView)), same(inboxState));
      expect(
        tester.widget<AppTabList>(find.byType(AppTabList)).selectedIndex,
        1,
      );
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('dev fake를 끄면 방 주소에 직접 진입해도 메시지나 입력을 제공하지 않는다', (tester) async {
    final expiry = SessionExpiry();
    final api = ChatApiStub();
    api.reply('GET /api/v1/chat-rooms', {'content': [], 'hasNext': false});
    final remote = RemoteChatRepository(
      service: ChatService(chatTestDio(api)),
      myBands: chatTestMemberships(api),
      socket: FakeChatSocket(),
      readAccessToken: () async => 'test-token',
      expiry: expiry,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          concertScope,
          homePosts,
          appEnvProvider.overrideWithValue(
            const AppEnv(
              flavor: Flavor.dev,
              chatFakeEnabled: false,
              apiBaseUrl: '',
              kakaoNativeAppKey: '',
              googleIosClientId: '',
              googleServerClientId: '',
            ),
          ),
          sessionProvider.overrideWith(_Session.new),
          sessionExpiryProvider.overrideWithValue(expiry),
          chatRepositoryFactoryProvider.overrideWithValue(() => remote),
        ],
        child: const HighfiveApp(),
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HighfiveApp)),
    );
    container.read(routerProvider).go(AppRoutes.chatRoomOf('fake-room-1'));
    await tester.pumpAndSettle();
    expect(find.byType(ChatRoomView), findsOneWidget);
    expect(find.byType(ChatStatus), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(AppBottomNavBar), findsNothing);
    expect(container.read(appChatRepositoryProvider), same(remote));
    expect(container.read(chatFakeStoreProvider), isNull);
    expect(find.byKey(const ValueKey('chat_demo_actor')), findsNothing);
  });

  testWidgets('채팅 첫 진입 전 만료도 앱 수명에서 기록하여 새 fake 생성을 차단한다', (tester) async {
    final expiry = SessionExpiry();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          concertScope,
          homePosts,
          appEnvProvider.overrideWithValue(
            const AppEnv(
              flavor: Flavor.dev,
              chatFakeEnabled: true,
              apiBaseUrl: '',
              kakaoNativeAppKey: '',
              googleIosClientId: '',
              googleServerClientId: '',
            ),
          ),
          sessionProvider.overrideWith(_Session.new),
          sessionExpiryProvider.overrideWithValue(expiry),
        ],
        child: const HighfiveApp(),
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HighfiveApp)),
    );
    final delivered = expiry.stream.first;
    expiry.notify('AUTH_003');
    await tester.pump();
    await delivered;
    container.read(routerProvider).go(AppRoutes.chat);
    await tester.pumpAndSettle();
    expect(container.read(sessionProvider).value, isNotNull);
    expect(container.read(appChatRepositoryProvider), isNull);
    expect(find.byKey(const ValueKey('chat_open_inquiry')), findsNothing);
    expect(find.byType(ChatStatus), findsOneWidget);
  });
  testWidgets('fake 문의는 메시지함과 방을 왕복하고 수락 후 데모 참여 목록을 연다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          concertScope,
          homePosts,
          appEnvProvider.overrideWithValue(
            const AppEnv(
              flavor: Flavor.dev,
              chatFakeEnabled: true,
              apiBaseUrl: '',
              kakaoNativeAppKey: '',
              googleIosClientId: '',
              googleServerClientId: '',
            ),
          ),
          sessionProvider.overrideWith(_Session.new),
          sessionExpiryProvider.overrideWithValue(SessionExpiry()),
          myConcertsRepositoryProvider.overrideWithValue(
            FakeMyConcertsRepository(
              FakeConcertRepository(),
              concertIds: const [],
            ),
          ),
        ],
        child: const HighfiveApp(),
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HighfiveApp)),
    );
    container.read(routerProvider).go(AppRoutes.chat);
    await tester.pumpAndSettle();
    expect(find.byType(ChatListView), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('chat_open_inquiry')));
    await tester.pumpAndSettle();
    expect(find.byType(ChatRoomView), findsOneWidget);
    expect(find.byType(AppBottomNavBar), findsNothing);
    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();
    expect(find.byType(ChatListView), findsOneWidget);
    expect(find.byType(AppBottomNavBar), findsOneWidget);
    final old = container.read(appChatRepositoryProvider)!;
    final chatContainer = ProviderScope.containerOf(
      tester.element(find.byType(ChatListView)),
    );
    final roomId = chatContainer
        .read(chatRoomsProvider(ChatInboxTab.all))
        .requireValue
        .single
        .id;
    container.read(routerProvider).go(AppRoutes.chatRoomOf(roomId));
    await tester.pumpAndSettle();
    expect(
      tester.widget<ChatRoomView>(find.byType(ChatRoomView)).roomId,
      roomId,
    );
    expect(
      tester.widget<PostLinkBar>(find.byType(PostLinkBar)).showAction,
      isFalse,
    );
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byType(AppBottomNavBar), findsNothing);
    final host = container
        .read(chatFakeStoreProvider)!
        .bind(ChatDemoFixture.host.id);
    await host.decideInquiry(roomId, InquiryDecision.accepted);
    await tester.pumpAndSettle();
    final shortcut = find.descendant(
      of: find.byKey(const ValueKey('inquiry_accepted')),
      matching: find.byType(AppButton),
    );
    await tester.ensureVisible(shortcut);
    await tester.tap(shortcut);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('demo_concert_participants')),
      findsOneWidget,
    );
    expect(find.byType(ConcertDetailView), findsNothing);
    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();
    expect(find.byType(ChatRoomView), findsOneWidget);
    // 로그아웃은 설정에만 있다. 확인 팝업의 로그아웃을 누르는 순간 채팅을 막는다.
    container.read(routerProvider).push(AppRoutes.settings);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(SettingsView.signOutKey), 100);
    await tester.tap(find.byKey(SettingsView.signOutKey));
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .descendant(
            of: find.byType(AppDialog),
            matching: find.byType(AppButton),
          )
          .last,
    );
    expect(container.read(sessionProvider).value, isNotNull);
    await expectLater(old.send(roomId, 'late'), throwsA(isA<ChatException>()));
    (container.read(sessionProvider.notifier) as _Session).logoutGate
        .complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
