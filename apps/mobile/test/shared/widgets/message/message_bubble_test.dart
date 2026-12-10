import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_tag.dart';
import 'package:highfive/shared/widgets/message/message_bubble.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: Center(child: child)),
  ),
);

void main() {
  testWidgets('공연 말풍선은 넓은 화면에서 본문 폭을 제한하고 좁은 화면에서는 줄바꿈한다', (tester) async {
    final message = List.filled(30, '긴 메시지').join(' ');
    for (final width in [420.0, 200.0]) {
      await _pump(
        tester,
        SizedBox(
          width: width,
          child: MessageBubble(
            direction: MessageBubbleDirection.received,
            message: message,
            time: '',
            concert: true,
          ),
        ),
      );
      final bubble = find.descendant(
        of: find.byType(MessageBubble),
        matching: find.byType(Container),
      );
      final outer = tester.getRect(bubble);
      final body = tester.getRect(find.text(message));
      expect(outer.width, width.clamp(0.0, 335.0));
      expect(body.left - outer.left, 18);
      expect(body.top - outer.top, 10);
      expect(outer.bottom - body.bottom, 10);
      final shape =
          tester.widget<Container>(bubble).decoration! as BoxDecoration;
      final radius = shape.borderRadius! as BorderRadius;
      expect(radius.topLeft, const Radius.circular(16));
      expect(radius.bottomLeft, Radius.zero);
    }
  });

  testWidgets('블랙·라임 말풍선은 발신 방향에 관계없이 같은 표면을 사용한다', (tester) async {
    for (final direction in MessageBubbleDirection.values) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.concertDark,
          home: Scaffold(
            body: MessageBubble(direction: direction, message: '내용', time: ''),
          ),
        ),
      );
      final box = tester.widget<Container>(
        find.descendant(
          of: find.byType(MessageBubble),
          matching: find.byType(Container),
        ),
      );
      final decoration = box.decoration! as BoxDecoration;
      expect(decoration.color, const Color(0xff302f34), reason: direction.name);
      expect(decoration.border, isNull);
    }
  });

  testWidgets('받은 말풍선만 보낸 사람 이름과 밴드 태그를 보인다', (tester) async {
    for (final (direction, shown) in [
      (MessageBubbleDirection.received, true),
      (MessageBubbleDirection.sent, false),
    ]) {
      await _pump(
        tester,
        MessageBubble(
          direction: direction,
          message: '안녕하세요',
          time: '오후3:31',
          senderName: '만만수',
          bandLabel: '오프비트 대표',
        ),
      );
      final matcher = shown ? findsOneWidget : findsNothing;
      expect(find.text('만만수'), matcher, reason: '$direction');
      expect(find.byType(AppTag), matcher, reason: '$direction');
    }
  });

  testWidgets('보낸 사람 이름이 없으면 밴드 태그도 그리지 않는다', (tester) async {
    await _pump(
      tester,
      const MessageBubble(
        direction: MessageBubbleDirection.received,
        message: '안녕하세요',
        time: '오후3:31',
        bandLabel: '오프비트 대표',
      ),
    );

    expect(find.byType(AppTag), findsNothing);
  });
}
