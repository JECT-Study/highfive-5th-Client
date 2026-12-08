import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_list_row.dart';

Future<Color?> _titleColor(
  WidgetTester tester, {
  required bool destructive,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: AppListRow(title: 'row', destructive: destructive),
      ),
    ),
  );
  return tester.widget<Text>(find.text('row')).style?.color;
}

void main() {
  testWidgets('destructive면 글자가 빨갛고, 아니면 기본 글자색이다', (tester) async {
    final colors = AppTheme.light.extension<AppColors>()!;

    expect(
      await _titleColor(tester, destructive: true),
      colors.statusDestructive,
    );
    expect(await _titleColor(tester, destructive: false), colors.labelNormal);
  });
}
