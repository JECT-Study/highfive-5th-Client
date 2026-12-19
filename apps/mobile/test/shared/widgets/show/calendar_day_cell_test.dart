import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/show/calendar_day_cell.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: Center(child: child)),
  ),
);

void main() {
  testWidgets('고를 수 없는 날짜는 두 테마에서 오늘·선택 강조보다 비활성 색을 우선한다', (tester) async {
    final semantics = tester.ensureSemantics();
    for (final theme in [AppTheme.concertDark, AppTheme.light]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Row(
              children: [
                const CalendarDayCell(date: '1'),
                const CalendarDayCell(date: '2', today: true, selected: true),
                CalendarDayCell(date: '3', onTap: () {}),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final colors = theme.extension<AppColors>()!;
      Color? color(String day) =>
          tester.widget<Text>(find.text(day)).style?.color;
      expect(color('1'), colors.labelDisable);
      expect(color('2'), colors.labelDisable);
      expect(color('3'), colors.labelStrong);
      final disabled = find.byType(CalendarDayCell).at(1);
      expect(
        tester
            .widget<Container>(
              find.descendant(of: disabled, matching: find.byType(Container)),
            )
            .decoration,
        isNull,
      );
      expect(
        tester.getSemantics(disabled),
        isSemantics(
          isButton: true,
          isEnabled: false,
          hasEnabledState: true,
          isSelected: false,
          hasSelectedState: true,
        ),
      );
    }
    semantics.dispose();
  });

  testWidgets('다크 테마에서 오늘 날짜를 고르기 전에도 읽을 수 있다', (tester) async {
    final theme = AppTheme.concertDark;
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: CalendarDayCell(date: '12', today: true, onTap: () {}),
        ),
      ),
    );
    final text = tester.widget<Text>(find.text('12'));
    final contrast =
        (text.style!.color!.computeLuminance() + 0.05) /
        (theme.scaffoldBackgroundColor.computeLuminance() + 0.05);
    expect(contrast, greaterThanOrEqualTo(4.5));
  });

  testWidgets('날짜 칸을 누르면 onTap을 부른다', (tester) async {
    var taps = 0;
    await _pump(tester, CalendarDayCell(date: '12', onTap: () => taps++));

    await tester.tap(find.byType(CalendarDayCell));

    expect(taps, 1);
  });

  testWidgets('고른 날인지와 누를 수 있는지를 접근성 정보로 알린다', (tester) async {
    final semantics = tester.ensureSemantics();
    for (final selected in [false, true]) {
      await _pump(
        tester,
        CalendarDayCell(date: '12', selected: selected, onTap: () {}),
      );
      expect(
        tester.getSemantics(find.byType(CalendarDayCell)),
        isSemantics(
          isButton: true,
          isSelected: selected,
          hasSelectedState: true,
          isEnabled: true,
          hasEnabledState: true,
        ),
        reason: 'selected=$selected',
      );
    }

    await _pump(tester, const CalendarDayCell(date: '12'));
    expect(
      tester.getSemantics(find.byType(CalendarDayCell)),
      isSemantics(isButton: true, isEnabled: false, hasEnabledState: true),
    );
    semantics.dispose();
  });

  testWidgets('빈 칸(Null)은 날짜 없이 날짜 칸과 같은 크기의 자리만 차지한다', (tester) async {
    await _pump(
      tester,
      const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CalendarDayCell.empty(),
          CalendarDayCell(date: '1'),
        ],
      ),
    );
    final empty = find.byType(CalendarDayCell).first;
    final day = find.byType(CalendarDayCell).last;

    expect(
      find.descendant(of: empty, matching: find.byType(Text)),
      findsNothing,
    );
    expect(tester.getSize(empty), tester.getSize(day));
  });
}
