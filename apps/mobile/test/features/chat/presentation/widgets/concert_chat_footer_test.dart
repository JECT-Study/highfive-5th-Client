import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/presentation/widgets/concert_chat_footer.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_icon.dart';
import 'package:highfive/shared/widgets/app_notice.dart';
import 'package:highfive/shared/widgets/message/message_input_bar.dart';

import '../chat_capture.dart';

void main() {
  testWidgets('홈 표시기 위에서 대표자 안내와 입력 사이를 띄우고 팀원에게는 자물쇠만 보인다', (tester) async {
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

    final notice = find.byType(AppNotice);
    final icon = find.descendant(of: notice, matching: find.byType(AppIcon));
    await show(canSend: true);
    expect(tester.widget<AppIcon>(icon).icon, AppIcons.infoFilled);
    expect(tester.getRect(notice), const Rect.fromLTWH(20, 638, 335, 44));
    expect(
      tester.getRect(find.byType(MessageInputBar)),
      const Rect.fromLTWH(20, 712, 335, 47),
    );

    await show(canSend: false);
    expect(tester.widget<AppIcon>(icon).icon, AppIcons.lock);
    expect(find.byType(MessageInputBar), findsNothing);
    expect(tester.getRect(notice).bottom, 812 - 34 - 16);

    tester.view.viewPadding = FakeViewPadding.zero;
    tester.view.padding = FakeViewPadding.zero;
    await tester.pump();
    expect(tester.getRect(notice).bottom, 812 - 16);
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
