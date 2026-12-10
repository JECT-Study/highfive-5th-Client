import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_text_area.dart';

Future<void> _pump(WidgetTester tester, Widget child, {double textScale = 1}) =>
    tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: Scaffold(
            body: SingleChildScrollView(
              child: Center(child: SizedBox(width: 335, child: child)),
            ),
          ),
        ),
      ),
    );

const _longHint =
    '피드에 올릴 내용을 적어주세요.\n\n'
    '리허설 순서, 준비물, 장비 공유처럼\n'
    '참여 팀이 알아야 할 내용을 적으면 좋아요.';

/// 안내 문구(또는 입력한 글)의 아래 끝이 칸 안에 있고, 글자 수보다 위에 있다.
void _expectFits(WidgetTester tester, Finder text, String counter) {
  final box = tester.getRect(find.byType(AppTextArea));
  final textRect = tester.getRect(text);
  final counterRect = tester.getRect(find.text(counter));
  expect(textRect.top, greaterThanOrEqualTo(box.top));
  expect(textRect.bottom, lessThanOrEqualTo(counterRect.top));
  expect(counterRect.bottom, lessThanOrEqualTo(box.bottom));
}

void main() {
  testWidgets('입력칸 밖을 누르면 키보드를 내린다', (tester) async {
    await _pump(tester, const AppTextArea());

    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);

    // 화면 아래 빈 곳.
    await tester.tapAt(const Offset(10, 590));
    await tester.pump();
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('입력하면 글자 수가 바뀌고 최대 글자 수를 넘지 않는다', (tester) async {
    await _pump(tester, const AppTextArea(maxLength: 5));
    expect(find.text('0/5'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '하이파이브공연');
    await tester.pump();

    expect(find.text('5/5'), findsOneWidget);
  });

  testWidgets('비활성이면 입력되지 않는다', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await _pump(tester, AppTextArea(controller: controller, enabled: false));

    await tester.enterText(find.byType(TextField), '공연');

    expect(controller.text, isEmpty);
  });

  testWidgets('기본 칸은 높이가 정해져 있다', (tester) async {
    await _pump(tester, const AppTextArea(maxLength: 200));
    expect(tester.getSize(find.byType(AppTextArea)).height, 100);
  });

  group('늘어나는 칸 (minHeight)', () {
    testWidgets('짧은 안내면 최소 높이 그대로다', (tester) async {
      await _pump(
        tester,
        const AppTextArea(hintText: '짧은 안내', maxLength: 2000, minHeight: 180),
      );
      expect(tester.getSize(find.byType(AppTextArea)).height, 180);
    });

    testWidgets('글자 크기를 키워도 안내 문구가 칸 안, 글자 수 위에 있다', (tester) async {
      await _pump(
        tester,
        const AppTextArea(hintText: _longHint, maxLength: 2000, minHeight: 180),
        textScale: 2,
      );
      expect(tester.getSize(find.byType(AppTextArea)).height, greaterThan(180));
      _expectFits(tester, find.text(_longHint), '0/2000');
    });

    testWidgets('긴 글을 쓰면 칸이 늘어나 글이 다 보인다', (tester) async {
      await _pump(tester, const AppTextArea(maxLength: 2000, minHeight: 180));
      final text = List.filled(15, '리허설 순서를 공유합니다.').join('\n');
      await tester.enterText(find.byType(TextField), text);
      await tester.pump();

      expect(tester.getSize(find.byType(AppTextArea)).height, greaterThan(180));
      _expectFits(
        tester,
        find.byType(EditableText),
        '${text.characters.length}/2000',
      );
    });
  });
}
