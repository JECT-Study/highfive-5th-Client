import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_component_tokens.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_badge.dart';

void main() {
  testWidgets('두 테마에서 배지 숫자와 바탕의 명암비가 4.5 이상이다', (tester) async {
    for (final (theme, muted) in [
      for (final theme in [AppTheme.light, AppTheme.concertDark])
        for (final muted in [false, true]) (theme, muted),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey((theme.brightness, muted)),
          theme: theme,
          home: Scaffold(
            body: Center(child: AppBadge(count: 7, muted: muted)),
          ),
        ),
      );
      final badge = find.byType(AppBadge);
      final container = tester.widget<Container>(
        find.descendant(of: badge, matching: find.byType(Container)),
      );
      final number = tester.widget<Text>(
        find.descendant(of: badge, matching: find.byType(Text)),
      );
      final luminance = [
        (container.decoration! as BoxDecoration).color!.computeLuminance(),
        number.style!.color!.computeLuminance(),
      ]..sort();
      expect(
        (luminance.last + 0.05) / (luminance.first + 0.05),
        greaterThanOrEqualTo(4.5),
        reason: '${theme.brightness.name} muted=$muted',
      );
    }
  });

  testWidgets('99를 넘으면 99+로 줄여 보인다', (tester) async {
    for (final (count, shown) in [(7, '7'), (99, '99'), (120, '99+')]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Center(child: AppBadge(count: count)),
          ),
        ),
      );
      expect(find.text(shown), findsOneWidget, reason: '$count');
      expect(
        tester.getSize(find.byType(AppBadge)),
        const Size.square(AppBadgeTokens.size),
        reason: '숫자가 길어도 원 크기 그대로 ($count)',
      );
    }
  });

  testWidgets('알림을 끈 방의 배지는 일반 배지와 다른 회색 바탕이다', (tester) async {
    for (final muted in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.concertDark,
          home: Scaffold(
            body: Center(child: AppBadge(count: 3, muted: muted)),
          ),
        ),
      );
      final badge = find.byType(AppBadge);
      final container = tester.widget<Container>(
        find.descendant(of: badge, matching: find.byType(Container)),
      );
      final colors = tester.element(badge).colors;
      expect(
        (container.decoration! as BoxDecoration).color,
        muted ? colors.labelAlternative : colors.accentStrong,
      );
    }
  });
}
