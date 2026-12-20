import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_tag.dart';
import 'package:highfive/shared/widgets/message/chat_list_row.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: Center(child: child)),
  ),
);

void main() {
  testWidgets('대표자 글자가 있을 때만 이름 옆에 태그를 붙인다', (tester) async {
    await _pump(tester, const ChatListRow(name: '조하은', leaderLabel: '대표자'));
    expect(find.byType(AppRoundTag), findsOneWidget);

    await _pump(tester, const ChatListRow(name: '조하은'));
    expect(find.byType(AppRoundTag), findsNothing);
  });

  testWidgets('네트워크 사진은 38 x 2 x 3 = 228로 줄여 디코딩한다', (tester) async {
    await _pump(
      tester,
      MediaQuery(
        data: const MediaQueryData(devicePixelRatio: 3),
        child: Offstage(
          child: ChatListRow(
            name: '조하은',
            image: const NetworkImage('https://example.invalid/p.jpg'),
          ),
        ),
      ),
    );
    final avatar = tester.widget<CircleAvatar>(
      find.byType(CircleAvatar, skipOffstage: false),
    );
    final image = avatar.backgroundImage;
    expect(image, isA<ResizeImage>());
    expect((image! as ResizeImage).width, 228);
  });

  testWidgets('사진이 없으면 backgroundImage는 null이다', (tester) async {
    await _pump(tester, const ChatListRow(name: '조하은'));
    expect(tester.takeException(), isNull);
    expect(
      tester.widget<CircleAvatar>(find.byType(CircleAvatar)).backgroundImage,
      isNull,
    );
  });
}
