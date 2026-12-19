import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_icon.dart';
import 'package:highfive/shared/widgets/app_top_bar.dart';
import 'package:highfive/shared/widgets/message/message_input_bar.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: Center(child: child)),
  ),
);

void main() {
  testWidgets('공연 입력창은 44pt 보내기 영역과 본문 사이의 여백을 유지한다', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await _pump(
      tester,
      SizedBox(
        width: 335,
        child: MessageInputBar(
          controller: controller,
          hintText: '',
          sendLabel: 'send',
          onSend: () {},
          concert: true,
        ),
      ),
    );
    final input = tester.getRect(find.byType(MessageInputBar));
    final text = tester.getRect(find.byType(TextField));
    final send = tester.getRect(find.byType(AppIconButton));
    expect(input.height, 47);
    expect(send.size, const Size.square(44));
    // 1pt 입력 테두리를 포함한 피그마 좌표.
    expect(text.left - input.left, 17);
    expect(input.right - send.right, 7);
    expect(send.left - text.right, 10);
  });

  testWidgets('메시지 입력창과 보내기 아이콘은 현재 표면과 전경 역할을 따른다', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    for (final theme in [AppTheme.light, AppTheme.concertDark]) {
      final colors = theme.extension<AppColors>()!;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: MessageInputBar(
              controller: controller,
              hintText: '',
              sendLabel: 'send',
              onSend: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final container = tester.widget<Container>(
        find
            .descendant(
              of: find.byType(MessageInputBar),
              matching: find.byType(Container),
            )
            .first,
      );
      expect(
        (container.decoration! as BoxDecoration).color,
        colors.inputSurface,
      );
      for (final input in ['', 'sample']) {
        controller.text = input;
        await tester.pump();
        final icon = tester.widget<AppIcon>(find.byType(AppIcon));
        expect(icon.color, colors.iconNormal);
      }
    }
  });

  testWidgets('글자가 없거나 공백뿐이면 보내기를 눌러도 onSend를 부르지 않는다', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    var sends = 0;
    await _pump(
      tester,
      MessageInputBar(
        controller: controller,
        hintText: '메시지를 입력해 주세요',
        sendLabel: '보내기',
        onSend: () => sends++,
      ),
    );

    await tester.tap(find.byTooltip('보내기'));
    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.tap(find.byTooltip('보내기'));

    expect(sends, 0);
  });

  testWidgets('글자를 넣으면 버튼과 키보드 보내기가 같은 동작을 호출한다', (tester) async {
    final semantics = tester.ensureSemantics();
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    var sends = 0;
    await _pump(
      tester,
      MessageInputBar(
        controller: controller,
        hintText: '메시지를 입력해 주세요',
        sendLabel: '보내기',
        onSend: () => sends++,
      ),
    );
    expect(
      tester.getSemantics(find.byTooltip('보내기')),
      isSemantics(isButton: true, isEnabled: false, hasEnabledState: true),
    );

    await tester.enterText(find.byType(TextField), '안녕하세요');
    await tester.pump();
    expect(
      tester.getSemantics(find.byTooltip('보내기')),
      isSemantics(isButton: true, isEnabled: true, hasEnabledState: true),
    );
    await tester.tap(find.byTooltip('보내기'));

    expect(sends, 1);
    final field = find.byType(TextField);
    expect(
      tester.widget<TextField>(field).textInputAction,
      TextInputAction.send,
    );
    await tester.showKeyboard(field);
    await tester.testTextInput.receiveAction(TextInputAction.send);
    expect(sends, 2);
    semantics.dispose();
  });

  testWidgets('enabled가 false면 입력창이 막히고 글자가 있어도 보낼 수 없다', (tester) async {
    final controller = TextEditingController(text: '안녕하세요');
    addTearDown(controller.dispose);
    var sends = 0;
    await _pump(
      tester,
      MessageInputBar(
        controller: controller,
        hintText: '팀 대표만 입력 가능해요',
        sendLabel: '보내기',
        onSend: () => sends++,
        enabled: false,
      ),
    );

    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    await tester.tap(find.byTooltip('보내기'));
    expect(sends, 0);
  });
}
