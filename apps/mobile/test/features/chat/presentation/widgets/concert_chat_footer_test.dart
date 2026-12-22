import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/presentation/widgets/chat_read_only_notice.dart';
import 'package:highfive/features/chat/presentation/widgets/concert_chat_footer.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/message/message_input_bar.dart';

import '../chat_capture.dart';

void main() {
  testWidgets('홈 표시기 위에서 대표자에게는 입력창만, 팀원에게는 읽기 전용 한 줄만 보인다', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(375, 812);
    const insets = FakeViewPadding(bottom: 34);
    tester.view.viewPadding = insets;
    tester.view.padding = insets;
    addTearDown(tester.view.reset);
    await tester.runAsync(loadChatCaptureFonts);
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    Future<void> show({required bool canSend}) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.concertDark,
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: ConcertChatFooter(
              canSend: canSend,
              controller: controller,
              onSend: () {},
            ),
          ),
        ),
      ),
    );

    final notice = find.byType(ChatReadOnlyNotice);
    await show(canSend: true);
    expect(notice, findsNothing);
    final input = tester.getRect(find.byType(MessageInputBar));
    expect(input, const Rect.fromLTWH(20, 712, 335, 47));
    // 입력창 위에 고정 안내가 없어 대화가 바로 이어진다.
    expect(tester.getRect(find.byType(ConcertChatFooter)).top, input.top);

    await show(canSend: false);
    expect(find.byType(MessageInputBar), findsNothing);
    expect(tester.getRect(notice).bottom, 812 - 34 - 12);
    expect(tester.getRect(notice).height, lessThan(24));

    tester.view.viewPadding = FakeViewPadding.zero;
    tester.view.padding = FakeViewPadding.zero;
    await tester.pump();
    expect(tester.getRect(notice).bottom, 812 - 12);
  });

  testWidgets('멤버는 입력창과 전송 제어 없이 읽기 안내만 본다', (tester) async {
    final controller = TextEditingController(text: '남아 있는 초안');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ConcertChatFooter(
            canSend: false,
            controller: controller,
            onSend: () => fail('멤버는 전송할 수 없다'),
          ),
        ),
      ),
    );

    expect(find.byType(MessageInputBar), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(
      find.byKey(const ValueKey('concert_chat_read_only')),
      findsOneWidget,
    );
  });

  testWidgets('대표자만 입력 후 전송하고 권한을 잃으면 입력창이 사라진다', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    var sends = 0;
    var canSend = true;
    late StateSetter update;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return ConcertChatFooter(
                canSend: canSend,
                controller: controller,
                onSend: () => sends++,
              );
            },
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), '리허설 시간 확인했어요');
    await tester.pump();
    await tester.tap(find.byType(IconButton));
    expect(sends, 1);

    update(() => canSend = false);
    await tester.pump();
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(IconButton), findsNothing);
  });
}
