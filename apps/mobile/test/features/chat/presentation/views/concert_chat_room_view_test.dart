import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/repositories/chat_demo_fixture.dart';
import 'package:highfive/features/chat/data/repositories/chat_repository.dart';
import 'package:highfive/features/chat/data/repositories/fake_chat_store.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/models/inquiry_decision.dart';
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';
import 'package:highfive/features/chat/presentation/views/concert_chat_room_view.dart';
import 'package:highfive/features/chat/presentation/widgets/concert_chat_participants.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/message/message_bubble.dart';
import 'package:highfive/shared/widgets/message/message_input_bar.dart';
import 'package:highfive/shared/widgets/message/system_message.dart';

import '../chat_capture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadChatCaptureFonts);
  late FakeChatStore store;
  late FakeChatRepository host;
  late String roomId;
  Future<void> prepare(WidgetTester tester) async {
    store = FakeChatStore(
      actors: [
        ...ChatDemoFixture.actors,
        const ChatActor(
          id: 'outsider',
          teamId: 'other',
          name: '외부인',
          role: ChatRole.leader,
        ),
      ],
      clock: () => DateTime.utc(2026, 11, 28, 6, 31),
    );
    addTearDown(store.dispose);
    host = store.bind(ChatDemoFixture.host.id);
    // 저장소 비동기 준비는 fake clock 밖에서 끝내야 위젯 pump가 멈추지 않는다.
    roomId = (await tester.runAsync(() async {
      final inquiry = await store
          .bind(ChatDemoFixture.applicant.id)
          .openInquiry(ChatDemoFixture.target);
      await host.decideInquiry(inquiry.id, InquiryDecision.accepted);
      return (await host.rooms().first)
          .singleWhere((room) => room.kind == ChatRoomKind.performance)
          .id;
    }))!;
  }

  Future<void> send(WidgetTester tester, String text) =>
      tester.runAsync(() => host.send(roomId, text));

  Future<void> mount(
    WidgetTester tester,
    ChatRepository repository, {
    bool showParticipants = false,
    VoidCallback? onBack,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [chatRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
          theme: AppTheme.light,
          home: RepaintBoundary(
            key: const ValueKey('capture'),
            child: ConcertChatRoomView(
              roomId: roomId,
              onBack: onBack ?? () {},
              onMembers: () {},
              showParticipants: showParticipants,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('오류 화면의 다시 시도는 재조회하고 뒤로는 onBack을 부른다', (tester) async {
    await prepare(tester);
    var backs = 0;
    await mount(tester, store.bind('outsider'), onBack: () => backs++);
    expect(find.byKey(const ValueKey('concert_chat_retry')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('concert_chat_retry')));
    await tester.pumpAndSettle();
    // 외부인은 다시 시도해도 권한이 없어 같은 오류 화면이 남는다.
    expect(find.byKey(const ValueKey('concert_chat_retry')), findsOneWidget);
    await captureChatWidget(tester, 'concert_chat_error_reuse');
    await tester.tap(find.byTooltip('뒤로'));
    expect(backs, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('대표자가 보낸 메시지는 같은 공연 멤버 스트림에 작성자와 함께 도착한다', (tester) async {
    await prepare(tester);
    final member = store.bind(ChatDemoFixture.member.id);
    await mount(tester, host);
    final delivered = <ChatRoom>[];
    final subscription = member.watchRoom(roomId).listen(delivered.add);
    await tester.enterText(find.byType(TextField), '리허설은 오후 여섯 시예요');
    await tester.pump();
    await tester.tap(find.byTooltip('메시지 보내기'));
    await tester.pumpAndSettle();
    final message = delivered.last.messages.single;
    expect(message.authorId, ChatDemoFixture.host.id);
    expect(message.text, '리허설은 오후 여섯 시예요');
    expect(
      tester
          .widget<MessageInputBar>(find.byType(MessageInputBar))
          .controller
          .text,
      isEmpty,
    );
    expect(find.byType(MessageBubble), findsOneWidget);
    await tester.runAsync(subscription.cancel);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('참여 멤버는 내역과 전체 roster를 보지만 입력 제어는 없다', (tester) async {
    await prepare(tester);
    await send(tester, '공연 순서를 확인해 주세요');
    final member = store.bind(ChatDemoFixture.member.id);
    await mount(tester, member);
    expect(find.byType(MessageBubble), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(MessageInputBar), findsNothing);
    // 실제 참여자 경로는 라우터 테스트에서 검증하고, 여기서는 같은 화면의 명단을 본다.
    await mount(tester, member, showParticipants: true);
    expect(find.byType(ConcertChatParticipants), findsOneWidget);
    for (final actor in ChatDemoFixture.actors) {
      expect(
        find.byKey(ValueKey('concert_participant_${actor.id}')),
        findsOneWidget,
      );
    }
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('같은 첫 합류를 대표자는 기록 안내까지 한 안내로, 읽기 전용 팀원은 두 안내로 본다', (
    tester,
  ) async {
    await prepare(tester);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(375, 812);
    addTearDown(tester.view.reset);
    await mount(tester, host);
    final notices = find.byType(SystemMessage);
    // 보통 길이의 밴드명은 각 안내가 한 줄씩 표시된다.
    expect(tester.getSize(notices).height, closeTo(71, 1));
    final leader = tester.widget<SystemMessage>(notices).message;
    await tester.pumpWidget(const SizedBox.shrink());
    await mount(tester, store.bind(ChatDemoFixture.member.id));
    final member = tester.widgetList<SystemMessage>(notices);
    expect(member, hasLength(2));
    final leaderLines = leader.split('\n');
    expect(leaderLines, containsAll(member.map((item) => item.message)));
    // 확정 내용을 기록하라는 줄은 보낼 수 있는 대표자에게만 붙는다.
    expect(leaderLines, hasLength(3));
  });

  testWidgets('외부인이 공연방 ID로 직접 들어와도 메시지와 roster를 노출하지 않는다', (tester) async {
    await prepare(tester);
    await send(tester, '참여자 전용 내용');
    await mount(tester, store.bind('outsider'));
    expect(find.byType(MessageBubble), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(ConcertChatParticipants), findsNothing);
    expect(find.byKey(const ValueKey('concert_chat_retry')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('세션을 폐기하면 열린 공연방의 이력과 입력창을 제거한다', (tester) async {
    await prepare(tester);
    await send(tester, '이전 세션');
    await mount(tester, host);
    expect(find.byType(MessageBubble), findsOneWidget);
    store.dispose();
    await tester.pumpAndSettle();
    expect(find.byType(MessageBubble), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.byKey(const ValueKey('concert_chat_retry')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('화면에 전부 보인 가장 최신 말풍선까지만 읽는다', (tester) async {
    await prepare(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    for (var index = 0; index < 30; index++) {
      await send(tester, '공연 준비 메시지 $index');
    }
    final member = store.bind(ChatDemoFixture.member.id);
    await mount(tester, member);
    final scope = ProviderScope.containerOf(
      tester.element(find.byType(ConcertChatRoomView)),
    );
    int unread() =>
        scope.read(chatRoomProvider(roomId)).requireValue.unreadCount;
    expect(unread(), 0);
    final scrollable = find.descendant(
      of: find.byKey(const ValueKey('concert_chat_messages')),
      matching: find.byType(Scrollable),
    );
    final position = tester.state<ScrollableState>(scrollable).position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    for (final text in ['과거 대화 열람 중 도착 1', '도착 2', '도착 3']) {
      await send(tester, text);
    }
    await tester.pumpAndSettle();
    expect(unread(), 3);
    // 새 메시지 중 첫 번째만 화면 하단에 보이면 그 메시지까지만 읽는다.
    final arrived = scope
        .read(chatRoomProvider(roomId))
        .requireValue
        .messages
        .reversed
        .elementAt(2);
    final arrivedBubble = find.byKey(ValueKey('concert_message_${arrived.id}'));
    // 멀리 있는 말풍선은 아직 만들어지지 않으므로 최신 쪽으로 조금씩 옮긴다.
    while (arrivedBubble.evaluate().isEmpty) {
      position.jumpTo(position.pixels - 200);
      await tester.pump();
    }
    await Scrollable.ensureVisible(tester.element(arrivedBubble));
    await tester.pumpAndSettle();
    expect(unread(), 2);
    position.jumpTo(0);
    await tester.pumpAndSettle();
    expect(unread(), 0);
    // 최신 위치에서 하단 여백보다 적게 올려도 새 메시지는 전부 보이므로 읽는다.
    position.jumpTo(5);
    await tester.pumpAndSettle();
    await send(tester, '거의 최신 위치에서 도착');
    await tester.pumpAndSettle();
    expect(unread(), 0);
    position.jumpTo(0);
    await tester.pumpAndSettle();
  });

  testWidgets('실제 저장소의 대표자·멤버 화면을 375 폭으로 캡처한다', (tester) async {
    await prepare(tester);
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await send(tester, '안녕하세요! 리허설은 오후 여섯 시예요.');
    await mount(tester, store.bind(ChatDemoFixture.applicant.id));
    await captureChatWidget(tester, 'concert-leader');
    // 새 ProviderScope로 actor를 바꿔 실제 멤버 권한을 다시 조회한다.
    await tester.pumpWidget(const SizedBox.shrink());
    await mount(tester, store.bind(ChatDemoFixture.member.id));
    await captureChatWidget(tester, 'concert-member');
    expect(find.byType(TextField), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
