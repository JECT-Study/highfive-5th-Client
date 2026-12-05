import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_notice.dart';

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
}
