import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_preview_scaffold.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';

void main() {
  testWidgets('긴 미리보기의 생성 버튼은 하단 안전 영역과 별도 여백을 유지한다', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(375, 812);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetPadding);
    final action = find.byKey(const ValueKey('ticketCreate_submit'));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.concertDark,
        home: TicketPreviewScaffold(
          submitLabel: '생성',
          onConfirm: () async {},
          body: const SizedBox(height: 1800),
        ),
      ),
    );

    for (final inset in [0.0, 34.0, 48.0]) {
      tester.view.padding = FakeViewPadding(bottom: inset);
      await tester.pump();
      expect(action.hitTestable(), findsOneWidget);
      expect(
        tester.getBottomLeft(action).dy,
        tester.view.physicalSize.height - inset - AppSpacing.x2_5,
      );
    }
  });
}
