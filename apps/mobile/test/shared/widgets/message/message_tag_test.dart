import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_tag.dart';
import 'package:highfive/shared/widgets/message/message_tag.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: Center(child: child)),
  ),
);

void main() {
  testWidgets('문의 방향별 태그의 다크 색을 목록과 상단에서 함께 쓴다', (tester) async {
    for (final (direction, expected) in [
      (InquiryDirection.sent, const Color(0xff2e4201)),
      (InquiryDirection.received, const Color(0xff4e0e75)),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.concertDark,
          home: Scaffold(body: MessageTag(direction: direction)),
        ),
      );
      final pill = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byType(AppRoundTag),
          matching: find.byType(DecoratedBox),
        ),
      );
      expect((pill.decoration as BoxDecoration).color, expected);
    }
  });

  testWidgets('상태 글자가 있을 때만 앞에 상태 태그를 붙인다', (tester) async {
    await _pump(
      tester,
      const MessageTag(direction: InquiryDirection.sent, statusLabel: '거절됨'),
    );
    expect(find.text('거절됨'), findsOneWidget);
    expect(find.text('보낸 문의'), findsOneWidget);

    await _pump(tester, const MessageTag(direction: InquiryDirection.sent));
    expect(find.text('거절됨'), findsNothing);
    expect(find.text('보낸 문의'), findsOneWidget);
  });
}
