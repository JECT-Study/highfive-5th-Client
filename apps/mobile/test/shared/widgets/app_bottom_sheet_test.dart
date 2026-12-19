import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_component_tokens.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_bottom_sheet.dart';
import 'package:highfive/shared/widgets/app_button.dart';

const _action = ValueKey('sheet_action');

Future<void> _showSheet(
  WidgetTester tester, {
  required double bottom,
  required double expectedGap,
  bool scrollable = false,
  TargetPlatform platform = TargetPlatform.android,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(360, 640)
    ..viewPadding = FakeViewPadding(bottom: bottom)
    ..padding = FakeViewPadding(bottom: bottom);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.appDefault.copyWith(platform: platform),
      home: const Scaffold(body: SizedBox.shrink()),
    ),
  );
  final closed = showAppBottomSheet<void>(
    tester.element(find.byType(Scaffold)),
    scrollable: scrollable,
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (scrollable) const SizedBox(height: 700),
        AppButton(
          key: _action,
          label: '확인',
          onPressed: () => Navigator.pop(context),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
  if (scrollable) {
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -500),
    );
    await tester.pumpAndSettle();
  }
  final action = find.byKey(_action);
  final gap = tester.view.physicalSize.height - tester.getBottomLeft(action).dy;
  expect(gap, expectedGap);
  await tester.tap(action);
  await tester.pumpAndSettle();
  await closed;
  expect(find.byType(AppBottomSheet), findsNothing);
}

void main() {
  testWidgets('3버튼 탐색 영역 위에 하단 버튼 전체가 보인다', (tester) async {
    await _showSheet(tester, bottom: 48, expectedGap: 48 + AppSpacing.x2);
  });

  testWidgets('긴 시트를 끝까지 스크롤하면 마지막 버튼이 탐색 영역 위에 보인다', (tester) async {
    await _showSheet(
      tester,
      bottom: 48,
      expectedGap: 48 + AppSpacing.x2,
      scrollable: true,
    );
  });

  testWidgets('제스처 영역이 기본 여백보다 작으면 여백을 더하지 않는다', (tester) async {
    await _showSheet(
      tester,
      bottom: 24,
      expectedGap: AppBottomSheetTokens.paddingBottom,
    );
  });

  testWidgets('iOS 홈 인디케이터에는 Android 탐색 버튼 여백을 더하지 않는다', (tester) async {
    await _showSheet(
      tester,
      bottom: 34,
      expectedGap: 34,
      platform: TargetPlatform.iOS,
    );
  });
}
