import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/repositories/chat_demo_fixture.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/presentation/widgets/concert_chat_participants.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/message/chat_list_row.dart';

Future<void> _open(
  WidgetTester tester, {
  required List<ChatActor> members,
  required VoidCallback onClose,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(375, 812);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final target = ChatDemoFixture.target;
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.concertDark,
      home: Scaffold(
        body: ConcertChatParticipants(
          room: ChatRoom(
            id: 'concert',
            kind: ChatRoomKind.performance,
            target: target,
            teams: [target.host, target.applicant],
            messages: const [],
            participants: members,
            access: const ChatRoomAccess(canSend: false, canDecide: false),
          ),
          onClose: onClose,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('참여 밴드와 대표자 배지를 구분하고 명단은 눌러도 닫히지 않는다', (tester) async {
    var dismissed = 0;
    await _open(
      tester,
      members: ChatDemoFixture.actors,
      onClose: () => dismissed++,
    );

    final panel = find.byType(Drawer);
    final colors = AppColors.concertDark;
    expect(tester.getTopLeft(panel).dx, 56);
    expect(tester.widget<Drawer>(panel).backgroundColor, colors.fillNormal);
    final host = find.byKey(
      ValueKey('concert_participant_${ChatDemoFixture.host.id}'),
    );
    final badge = find.descendant(
      of: host,
      matching: find.byWidget(tester.widget<ChatListRow>(host).leaderBadge!),
    );
    final fill = tester.widget<Container>(
      find.descendant(of: badge, matching: find.byType(Container)),
    );
    expect((fill.decoration! as BoxDecoration).color, colors.actionFill);
    final avatar = find.descendant(
      of: host,
      matching: find.byType(CircleAvatar),
    );
    expect(tester.getSize(avatar), const Size.square(38));
    final member = find.byKey(
      ValueKey('concert_participant_${ChatDemoFixture.member.id}'),
    );
    expect(tester.widget<ChatListRow>(member).leaderBadge, isNull);
    await tester.tap(member);
    expect(dismissed, 0);

    final barrier = find.byTooltip('참여자 닫기');
    expect(tester.getSize(barrier).width, 56);
    await tester.tap(barrier);
    expect(dismissed, 1);
  });

  testWidgets('우측 참여자 패널은 내용 폭과 바깥 닫기 영역을 유지하고 배경만 끝까지 확장한다', (tester) async {
    await _open(tester, members: ChatDemoFixture.actors, onClose: () {});
    tester.view.physicalSize = const Size(466, 678);
    addTearDown(tester.view.reset);
    for (final padding in [
      const FakeViewPadding(right: 84, bottom: 34),
      const FakeViewPadding(left: 84, bottom: 34),
    ]) {
      tester.view.padding = tester.view.viewPadding = padding;
      await tester.pumpAndSettle();
      final drawer = tester.getRect(find.byType(Drawer));
      final member = tester.getRect(find.byType(ChatListRow).first);
      final barrier = tester.getRect(find.byTooltip('참여자 닫기'));
      expect(drawer.right, 466);
      expect(member.width, 320 - AppSpacing.x5 * 2);
      expect(member.right, drawer.right - padding.right - AppSpacing.x5);
      expect(barrier.left, padding.left);
      expect(barrier.right, drawer.left);
      expect(barrier.bottom, 678 - padding.bottom);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('밴드만 조회된 방은 팀 수를 표시하고 빈 멤버 행을 만들지 않는다', (tester) async {
    await _open(tester, members: const [], onClose: () {});
    expect(find.byType(ChatListRow), findsNothing);
    expect(find.text(ChatDemoFixture.target.host.name), findsOneWidget);
    expect(find.text(ChatDemoFixture.target.applicant.name), findsOneWidget);
  });
}
