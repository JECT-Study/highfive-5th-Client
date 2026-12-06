import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_notice.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(
      body: Padding(padding: const EdgeInsets.all(20), child: child),
    ),
  ),
);

void main() {
  for (final theme in [AppTheme.light, AppTheme.concertDark]) {
    testWidgets('${theme.brightness}에서 안내와 경고는 각자의 글자색을 쓴다', (tester) async {
      final colors = theme.extension<AppColors>()!;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(
            body: Column(
              children: [
                AppNotice(message: 'info'),
                AppNotice(message: 'warning', type: AppNoticeType.warning),
              ],
            ),
          ),
        ),
      );

      expect(
        tester.widget<Text>(find.text('info')).style?.color,
        colors.infoForeground,
      );
      expect(
        tester.widget<Text>(find.text('warning')).style?.color,
        colors.statusDestructive,
      );
    });
  }

  testWidgets('글자 버튼을 누르면 onAction을 부른다', (tester) async {
    var pressed = 0;
    await _pump(
      tester,
      AppNotice(
        message: '저장을 해제했어요.',
        actionLabel: '되돌리기',
        actionKey: const ValueKey('notice_action'),
        onAction: () => pressed++,
      ),
    );

    await tester.tap(find.byKey(const ValueKey('notice_action')));

    expect(pressed, 1);
    final text = tester.widget<Text>(find.text('되돌리기'));
    expect(text.style?.decoration, TextDecoration.underline);
  });

  testWidgets('글자 버튼이 없으면 그리지 않는다', (tester) async {
    await _pump(tester, const AppNotice(message: '안내'));

    expect(find.byType(GestureDetector), findsNothing);
  });
}
