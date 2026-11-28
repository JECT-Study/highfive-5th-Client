import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/repositories/chat_demo_fixture.dart';
import 'package:highfive/features/chat/data/repositories/chat_repository.dart';
import 'package:highfive/features/chat/data/repositories/fake_chat_store.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/models/inquiry_decision.dart';
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';
import 'package:highfive/features/chat/presentation/views/inquiry_chat_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/message/invitation_card.dart';
import 'package:highfive/shared/widgets/message/join_result_card.dart';
import 'package:highfive/shared/widgets/message/system_message.dart';

import '../chat_capture.dart';

void main() {
  setUpAll(loadChatCaptureFonts);
  late FakeChatStore store;
  late ChatRepository host;
  late ChatRepository applicant;
  late ChatRoom room;

  setUp(() async {
    store = FakeChatStore(actors: ChatDemoFixture.actors);
    host = store.bind(ChatDemoFixture.host.id);
    applicant = store.bind(ChatDemoFixture.applicant.id);
    room = await applicant.openInquiry(ChatDemoFixture.target);
  });
  tearDown(() => store.dispose());

  Future<void> pump(
    WidgetTester tester,
    ChatRepository repository, {
    VoidCallback? browse,
  }) async {
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('capture'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: ProviderScope(
            overrides: [chatRepositoryProvider.overrideWithValue(repository)],
            child: InquiryChatView(
              roomId: room.id,
              onBack: () {},
              onBrowseRecruitments: browse ?? () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('주최 대표가 초대를 확인하면 시스템 메시지·권한·바로가기가 동작한다', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await pump(tester, host);
    await captureChatWidget(tester, 'room-pending');
    await tester.tap(
      find
          .descendant(
            of: find.byType(InvitationCard),
            matching: find.byType(AppButton),
          )
          .last,
    );
    await tester.pumpAndSettle();
    expect((await host.watchRoom(room.id).first).membershipGrant, isNull);
    await captureChatWidget(tester, 'room-confirmation');
    await tester.tap(find.byKey(const ValueKey('inquiry_invitation_confirm')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('inquiry_accepted')), findsOneWidget);
    expect(find.byType(SystemMessage), findsNWidgets(2));
    await captureChatWidget(tester, 'room-accepted');
    await tester.tap(
      find.descendant(
        of: find.byType(JoinResultCard),
        matching: find.byType(AppButton),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('demo_concert_participants')),
      findsOneWidget,
    );
    expect(find.byKey(ValueKey(ChatDemoFixture.host.teamId)), findsOneWidget);
    expect(
      find.byKey(ValueKey(ChatDemoFixture.applicant.teamId)),
      findsOneWidget,
    );
    await captureChatWidget(tester, 'room-demo-participants');
    store.dispose();
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNothing);
    await captureChatWidget(tester, 'room-session-ended');
  });

  testWidgets('신청팀은 결정할 수 없지만 수락 결과와 합류 권한을 함께 받는다', (tester) async {
    await pump(tester, applicant);
    expect(find.byType(InvitationCard), findsNothing);
    await host.decideInquiry(room.id, InquiryDecision.accepted);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('inquiry_accepted')), findsOneWidget);
    expect(find.byType(SystemMessage), findsNWidgets(2));
    expect(await applicant.membershipGrant(room.id), isNotNull);
  });

  testWidgets('거절한 결과의 행동은 공고 목록으로 가고 합류 권한은 생기지 않는다', (tester) async {
    var browsed = 0;
    await pump(tester, host, browse: () => browsed++);
    await tester.tap(
      find
          .descendant(
            of: find.byType(InvitationCard),
            matching: find.byType(AppButton),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('inquiry_rejected')), findsOneWidget);
    expect(find.byKey(const ValueKey('inquiry_accepted')), findsNothing);
    await captureChatWidget(tester, 'room-rejected');
    await tester.tap(
      find.descendant(
        of: find.byType(JoinResultCard),
        matching: find.byType(AppButton),
      ),
    );
    expect(browsed, 1);
    expect(await host.membershipGrant(room.id), isNull);
  });

  testWidgets('열린 초대 시트는 actor 전환 뒤 이전 주최자의 결정을 실행하지 않는다', (tester) async {
    final container = ProviderContainer(
      overrides: [chatRepositoryProvider.overrideWithValue(host)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: InquiryChatView(
            roomId: room.id,
            onBack: () {},
            onBrowseRecruitments: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .descendant(
            of: find.byType(InvitationCard),
            matching: find.byType(AppButton),
          )
          .last,
    );
    await tester.pumpAndSettle();
    container.updateOverrides([
      chatRepositoryProvider.overrideWithValue(applicant),
    ]);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('inquiry_invitation_confirm')));
    await tester.pumpAndSettle();
    expect(
      (await host.watchRoom(room.id).first).decision,
      InquiryDecision.pending,
    );
    expect(await host.membershipGrant(room.id), isNull);
  });

  testWidgets('방을 바꾼 뒤 이전 시트 확인은 어느 방의 결정도 변경하지 않는다', (tester) async {
    final target = ChatDemoFixture.target;
    final other = await applicant.openInquiry(
      InquiryTarget(
        postId: 'other-post',
        concertId: 'other-concert',
        title: target.title,
        details: target.details,
        host: target.host,
        applicant: target.applicant,
      ),
    );
    final selected = ValueNotifier(room.id);
    addTearDown(selected.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ProviderScope(
          overrides: [chatRepositoryProvider.overrideWithValue(host)],
          child: ValueListenableBuilder(
            valueListenable: selected,
            builder: (context, id, child) => InquiryChatView(
              roomId: id,
              onBack: () {},
              onBrowseRecruitments: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .descendant(
            of: find.byType(InvitationCard),
            matching: find.byType(AppButton),
          )
          .last,
    );
    await tester.pumpAndSettle();
    selected.value = other.id;
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('inquiry_invitation_confirm')));
    await tester.pumpAndSettle();
    for (final id in [room.id, other.id]) {
      final unchanged = await host.watchRoom(id).first;
      expect(unchanged.decision, InquiryDecision.pending);
      expect(unchanged.membershipGrant, isNull);
    }
  });
}
