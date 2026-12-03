import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/show/show_recruit_progress_card.dart';
import 'package:highfive/shared/widgets/show/show_team_avatar.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(
      body: Padding(padding: const EdgeInsets.all(20), child: child),
    ),
  ),
);

Finder _dashed() => find.byWidgetPredicate(
  (widget) => widget is CustomPaint && widget.painter is DashedCirclePainter,
);

void main() {
  testWidgets('확정 팀은 원, 남은 자리는 점선 원으로 보인다', (tester) async {
    await _pump(
      tester,
      const ShowRecruitProgressCard(
        title: '3팀 확정, 1팀 더 모집 중',
        teamImages: [null, null, null],
        openSlots: 1,
      ),
    );

    expect(find.text('3팀 확정, 1팀 더 모집 중'), findsOneWidget);
    expect(find.byType(Positioned), findsNWidgets(4));
    expect(_dashed(), findsOneWidget);
  });

  testWidgets('원이 많아도 최대 개수만 그려 카드를 넘치지 않는다', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _pump(
      tester,
      const ShowRecruitProgressCard(
        title: '1팀 확정, 20팀 더 모집 중',
        teamImages: [null],
        openSlots: 20,
      ),
    );

    expect(
      find.byType(Positioned),
      findsNWidgets(ShowRecruitProgressCard.maxCircles),
    );
    expect(tester.takeException(), isNull);
  });
}
