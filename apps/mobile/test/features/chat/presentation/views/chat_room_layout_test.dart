import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/repositories/chat_demo_fixture.dart';
import 'package:highfive/features/chat/data/repositories/chat_repository.dart';
import 'package:highfive/features/chat/data/repositories/fake_chat_store.dart';
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';
import 'package:highfive/features/chat/presentation/views/chat_room_view.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_icon.dart';
import 'package:highfive/shared/widgets/message/message_bubble.dart';
import 'package:highfive/shared/widgets/message/post_link_bar.dart';
import 'package:highfive/shared/widgets/message/system_message.dart';

Future<void> _show(
  WidgetTester tester,
  ChatRepository repository,
  ChatRoomView view,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [chatRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(theme: AppTheme.light, home: view),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('짧은 대화는 메시지 영역 위쪽 여백에서 시작한다', (tester) async {
    final store = FakeChatStore(actors: ChatDemoFixture.actors);
    addTearDown(store.dispose);
    final applicant = store.bind(ChatDemoFixture.applicant.id);
    final room = await applicant.openInquiry(ChatDemoFixture.target);
    await applicant.send(room.id, '짧은 문의');
    await _show(
      tester,
      applicant,
      ChatRoomView(roomId: room.id, onBack: () {}),
    );

    final post = tester.getRect(find.byType(PostLinkBar));
    final system = tester.getRect(find.byType(SystemMessage));
    expect(system.top - post.bottom, closeTo(AppSpacing.x5, 0.1));
    expect(
      tester.getRect(find.byType(MessageBubble)).top,
      greaterThan(system.bottom),
    );
  });

  testWidgets('기본 영문 locale에서도 자정 정오와 분을 한국어 시각으로 표시한다', (tester) async {
    final times = [
      DateTime(2026, 11, 7, 0),
      DateTime(2026, 11, 7, 9, 5),
      DateTime(2026, 11, 7, 12),
      DateTime(2026, 11, 7, 15, 31),
    ];
    var index = 0;
    final store = FakeChatStore(
      actors: ChatDemoFixture.actors,
      clock: () => times[index++],
    );
    addTearDown(store.dispose);
    final applicant = store.bind(ChatDemoFixture.applicant.id);
    final room = await applicant.openInquiry(ChatDemoFixture.target);
    for (var i = 0; i < times.length; i++) {
      await applicant.send(room.id, '시각 $i');
    }
    await _show(
      tester,
      applicant,
      ChatRoomView(roomId: room.id, onBack: () {}),
    );

    final displayed = {
      for (final bubble in tester.widgetList<MessageBubble>(
        find.byType(MessageBubble),
      ))
        bubble.message: bubble.time,
    };
    expect(displayed, {
      '시각 0': '오전12:00',
      '시각 1': '오전9:05',
      '시각 2': '오후12:00',
      '시각 3': '오후3:31',
    });
  });

  testWidgets('긴 대화는 최신에서 열리고 과거 열람 후 전송하면 최신으로 돌아온다', (tester) async {
    final store = FakeChatStore(actors: ChatDemoFixture.actors);
    addTearDown(store.dispose);
    final applicant = store.bind(ChatDemoFixture.applicant.id);
    final host = store.bind(ChatDemoFixture.host.id);
    final room = await applicant.openInquiry(ChatDemoFixture.target);
    for (var i = 0; i < 30; i++) {
      await applicant.send(room.id, '지난 메시지 $i');
    }
    await _show(
      tester,
      applicant,
      ChatRoomView(roomId: room.id, onBack: () {}),
    );
    final list = find.byKey(const ValueKey('chat_messages'));
    final viewport = tester.getRect(list);
    final latest = tester.getRect(
      find.byKey(const ValueKey('fake-message-30')),
    );
    expect(latest.top, greaterThanOrEqualTo(viewport.top));
    expect(latest.bottom, lessThanOrEqualTo(viewport.bottom));

    await tester.drag(list, const Offset(0, 300));
    await tester.pumpAndSettle();
    final pastLatest = find.byKey(const ValueKey('fake-message-30'));
    expect(
      pastLatest.evaluate().isEmpty ||
          !tester.getRect(pastLatest).overlaps(viewport),
      isTrue,
    );
    await tester.enterText(find.byType(TextField), '새 문의');
    await tester.pump();
    await tester.tap(find.byTooltip('보내기'));
    await tester.pumpAndSettle();
    final sent = tester.getRect(find.byKey(const ValueKey('fake-message-31')));
    expect(sent.top, greaterThanOrEqualTo(viewport.top));
    expect(sent.bottom, lessThanOrEqualTo(viewport.bottom));

    await host.send(room.id, '새 답변');
    await tester.pumpAndSettle();
    final received = tester.getRect(
      find.byKey(const ValueKey('fake-message-32')),
    );
    expect(received.top, greaterThanOrEqualTo(viewport.top));
    expect(received.bottom, lessThanOrEqualTo(viewport.bottom));
  });

  testWidgets('공고 이동이 미연결이어도 기본 문의방에는 나가기가 있다', (tester) async {
    final store = FakeChatStore(actors: ChatDemoFixture.actors);
    addTearDown(store.dispose);
    final applicant = store.bind(ChatDemoFixture.applicant.id);
    final room = await applicant.openInquiry(ChatDemoFixture.target);
    await _show(
      tester,
      applicant,
      ChatRoomView(roomId: room.id, onBack: () {}),
    );

    expect(find.byTooltip('채팅방 나가기'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(PostLinkBar),
        matching: find.byType(AppIcon),
      ),
      findsNothing,
    );
    expect(find.byType(PostLinkBar), findsOneWidget);
  });

  testWidgets('실제 콜백을 주입한 공고와 더보기는 계속 동작한다', (tester) async {
    final store = FakeChatStore(actors: ChatDemoFixture.actors);
    addTearDown(store.dispose);
    final applicant = store.bind(ChatDemoFixture.applicant.id);
    final room = await applicant.openInquiry(ChatDemoFixture.target);
    var posts = 0;
    var mores = 0;
    await _show(
      tester,
      applicant,
      ChatRoomView(
        roomId: room.id,
        onBack: () {},
        onMore: () => mores++,
        onViewPost: (_) => posts++,
      ),
    );
    await tester.tap(find.byTooltip('더보기'));
    await tester.tap(find.byType(PostLinkBar));
    expect((posts, mores), (1, 1));
  });
}
