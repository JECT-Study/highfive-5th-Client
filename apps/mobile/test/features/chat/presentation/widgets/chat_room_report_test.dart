import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/sdk/mail_composer.dart';
import 'package:highfive/features/chat/data/repositories/chat_demo_fixture.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/presentation/widgets/chat_room_report.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';
import 'package:highfive/shared/widgets/message/report_item.dart';

void main() {
  final room = ChatRoom(
    id: '42',
    kind: ChatRoomKind.inquiry,
    target: ChatDemoFixture.target,
    access: const ChatRoomAccess(canSend: true, canDecide: false),
    messages: [
      ChatMessage(
        id: '11',
        text: 'private-message-body',
        authorId: 'user-private-id',
        authorName: 'private-nickname',
        teamId: '9',
        sentAt: DateTime.utc(2026),
      ),
    ],
  );

  Future<void> open(
    WidgetTester tester, {
    required bool Function() isCurrent,
    required Future<bool> Function(String, {String? subject, String? body})
    mail,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.concertDark,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              key: const ValueKey('test_open_report'),
              onPressed: () => composeChatReport(
                context,
                room: room,
                isCurrentRoom: isCurrent,
                openMail: mail,
              ),
              child: const Text('열기'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('test_open_report')));
    await tester.pumpAndSettle();
  }

  final submit = find.byKey(const ValueKey('chat_report_compose'));
  final reason = find.byKey(const ValueKey('chat_report_reason_abuse'));

  testWidgets('신고 초안은 사유 선택 후 운영 주소와 방 번호만 전달한다', (tester) async {
    String? address;
    String? draft;
    await open(
      tester,
      isCurrent: () => true,
      mail: (recipient, {subject, body}) async {
        address = recipient;
        draft = body;
        return true;
      },
    );
    expect(find.byType(ReportItem), findsNWidgets(5));
    expect(tester.widget<AppButton>(submit).onPressed, isNull);
    await tester.tap(reason);
    await tester.pump();
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(address, supportEmailAddress);
    expect(draft, contains(room.id));
    expect(draft, contains('욕설, 괴롭힘'));
    expect(draft, isNot(contains('private')));
  });

  testWidgets('신고 사유를 고르는 동안 방이 바뀌면 메일 앱을 열지 않는다', (tester) async {
    var current = true;
    var calls = 0;
    await open(
      tester,
      isCurrent: () => current,
      mail: (_, {subject, body}) async {
        calls++;
        return true;
      },
    );
    await tester.tap(reason);
    await tester.pump();
    current = false;
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(calls, 0);
  });

  testWidgets('메일 앱을 열지 못하면 직접 보낼 운영 주소를 보여준다', (tester) async {
    await open(
      tester,
      isCurrent: () => true,
      mail: (_, {subject, body}) async => false,
    );
    await tester.tap(reason);
    await tester.pump();
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.byType(AppDialog), findsOneWidget);
    expect(find.textContaining(supportEmailAddress), findsOneWidget);
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String?;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    expect(copied, isNull);
    final buttons = find.descendant(
      of: find.byType(AppDialog),
      matching: find.byType(AppButton),
    );
    await tester.tap(buttons.last);
    await tester.pumpAndSettle();
    expect(copied, contains(supportEmailAddress));
    expect(copied, contains('제목: 하이파이브 채팅 신고'));
    expect(copied, contains(room.id));
    expect(copied, contains('욕설, 괴롭힘'));
    expect(copied, isNot(contains('private')));
  });
}
