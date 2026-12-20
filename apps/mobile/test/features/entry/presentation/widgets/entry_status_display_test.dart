import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/entry/models/entry_ticket.dart';
import 'package:highfive/features/entry/presentation/widgets/entry_status_display.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_theme.dart';

void main() {
  for (final (name, theme) in [
    ('light', AppTheme.light),
    ('concertDark', AppTheme.concertDark),
  ]) {
    testWidgets('입장 진행 막대는 $name 테마의 막대 색을 그린다', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(
            body: EntryStatusDisplay(
              totals: EntryTotals(entered: 1, confirmed: 2),
            ),
          ),
        ),
      );

      expect(
        find.byKey(const ValueKey('entry_progress')),
        paints
          ..rect(color: theme.extension<AppColors>()!.fillStrong)
          ..rect(color: theme.colorScheme.primary),
      );
    });
  }
}
