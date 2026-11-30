import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/entry/presentation/views/entry_demo_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_top_bar.dart';
import 'package:highfive/shared/widgets/qr/qr_list_card.dart';
import 'package:highfive/shared/widgets/show/entry_attendee_row.dart';

Future<void> _start(WidgetTester tester) => tester.pumpWidget(
  ProviderScope(
    child: MaterialApp(theme: AppTheme.light, home: const EntryDemoRoot()),
  ),
);

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('콜백 없는 단독 루트가 pop을 막아도 툴바·시스템 뒤로가기는 재귀하지 않는다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: const EntryDemoRoot(canPop: false),
        ),
      ),
    );
    expect(
      ModalRoute.of(tester.element(find.byType(EntryDemoView)))!.popDisposition,
      RoutePopDisposition.doNotPop,
    );

    await _tap(tester, 'entry_back');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('entry_scan')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Router 없는 단독 프리뷰도 툴바 뒤로가기 콜백을 유지한다', (tester) async {
    var backs = 0;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: EntryDemoRoot(onBack: () => backs++),
        ),
      ),
    );
    expect(find.byType(BackButtonListener), findsNothing);
    expect(tester.takeException(), isNull);

    await _tap(tester, 'entry_back');

    expect(backs, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('기본 대기는 중앙 정사각 표시와 예시 동작을 먼저 보여주고 DEV 사례는 접혀 있다', (tester) async {
    await _start(tester);
    final placeholder = find.byKey(const ValueKey('entry_scan_placeholder'));
    final size = tester.getSize(placeholder);
    final pageCenter = tester.getCenter(find.byType(Scaffold));

    expect(size.width, size.height);
    expect(tester.getCenter(placeholder).dx, pageCenter.dx);
    expect(
      find.byKey(const ValueKey('entry_scan_instruction')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('entry_case_guest_1')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('entry_case_wrong_concert')),
      findsNothing,
    );

    await _tap(tester, 'entry_dev_cases_toggle');
    expect(find.byKey(const ValueKey('entry_dev_cases_panel')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('entry_case_wrong_concert')),
      findsOneWidget,
    );
    await _tap(tester, 'entry_dev_cases_toggle');
    expect(find.byKey(const ValueKey('entry_dev_cases_panel')), findsNothing);
    expect(
      find.byKey(const ValueKey('entry_case_wrong_concert')),
      findsNothing,
    );
    await _tap(tester, 'entry_case_guest_1');
    expect(find.byKey(const ValueKey('entry_result')), findsOneWidget);
  });

  testWidgets('조회·닫기는 소비하지 않고 확정·재스캔·다른 단위를 구별한다', (tester) async {
    await _start(tester);
    await _tap(tester, 'entry_case_guest_1');
    expect(find.byKey(const ValueKey('entry_result')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('entry_totals'))).data,
      contains('입장 0'),
    );
    await _tap(tester, 'entry_close_result');
    await _tap(tester, 'entry_case_guest_1');
    await _tap(tester, 'entry_confirm');
    expect(find.byKey(const ValueKey('entry_complete')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('entry_guest_details')),
        matching: find.text('09:30:00'),
      ),
      findsOneWidget,
    );

    await _tap(tester, 'entry_next_scan');
    await _tap(tester, 'entry_case_guest_1');
    expect(find.byKey(const ValueKey('entry_duplicate')), findsOneWidget);
    expect(find.byKey(const ValueKey('entry_confirm')), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('entry_guest_details')),
        matching: find.text('09:30:00'),
      ),
      findsOneWidget,
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('entry_totals'))).data,
      contains('입장 1'),
    );

    await _tap(tester, 'entry_next_scan');
    await _tap(tester, 'entry_dev_cases_toggle');
    await _tap(tester, 'entry_case_guest_2');
    await _tap(tester, 'entry_confirm');
    expect(find.byKey(const ValueKey('entry_complete')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('entry_totals'))).data,
      contains('입장 2'),
    );
  });

  for (final sample in const [
    (input: 'entry_case_wrong_concert', output: 'entry_wrong_concert'),
    (input: 'entry_case_unknown', output: 'entry_unknown'),
    (input: 'entry_case_expired', output: 'entry_expired'),
    (input: 'entry_case_cancelled', output: 'entry_cancelled'),
    (input: 'entry_case_unpaid', output: 'entry_unpaid'),
    (input: 'entry_case_denied', output: 'entry_denied'),
  ]) {
    testWidgets('${sample.output}에는 확정 버튼과 관객 상세가 없다', (tester) async {
      await _start(tester);

      await _tap(tester, 'entry_dev_cases_toggle');
      await _tap(tester, sample.input);

      expect(find.byKey(ValueKey(sample.output)), findsOneWidget);
      expect(find.byKey(const ValueKey('entry_confirm')), findsNothing);
      expect(find.byKey(const ValueKey('entry_guest_details')), findsNothing);
      expect(find.byKey(const ValueKey('entry_next_scan')), findsOneWidget);
    });
  }

  testWidgets('결과에서 권한을 잃으면 상세가 사라지고 권한 없는 현황을 0으로 표시하지 않는다', (tester) async {
    await _start(tester);
    await _tap(tester, 'entry_case_guest_1');
    await _tap(tester, 'entry_confirm');
    await _tap(tester, 'entry_next_scan');
    await _tap(tester, 'entry_dev_cases_toggle');
    await _tap(tester, 'entry_case_guest_2');
    await _tap(tester, 'entry_dev_cases_toggle');
    await _tap(tester, 'entry_revoke_before_confirm');

    expect(find.byKey(const ValueKey('entry_denied')), findsOneWidget);
    expect(find.byType(QrListCard), findsNothing);
    expect(find.byKey(const ValueKey('entry_confirm')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('entry_totals'))).data,
      isNot(matches(RegExp(r'\d'))),
    );
  });

  testWidgets('320 폭에서도 정사각 표시와 예시·접이식 사례·확정에 스크롤로 접근한다', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _start(tester);
    final placeholder = find.byKey(const ValueKey('entry_scan_placeholder'));
    final size = tester.getSize(placeholder);
    expect(size.width, size.height);
    expect(tester.getCenter(placeholder).dx, 160);
    expect(size.width, lessThanOrEqualTo(320));
    expect(find.byKey(const ValueKey('entry_case_guest_2')), findsNothing);
    await _tap(tester, 'entry_name_search');
    await tester.enterText(
      find.byKey(const ValueKey('entry_search_query')),
      '가상',
    );
    await tester.pumpAndSettle();
    expect(find.byType(EntryAttendeeRow), findsNWidgets(2));
    final pair = find.byKey(
      const ValueKey('entry_search_booking_demo-booking-pair'),
    );
    await tester.ensureVisible(pair);
    final detail = find.descendant(
      of: pair,
      matching: find.byType(AppIconButton),
    );
    await tester.ensureVisible(detail);
    await tester.tap(detail);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('entry_result')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('entry_totals'))).data,
      contains('입장 0'),
    );
    await _tap(tester, 'entry_search_back');
    expect(find.byKey(const ValueKey('entry_scan')), findsOneWidget);
    await _tap(tester, 'entry_case_guest_1');
    await _tap(tester, 'entry_confirm');

    expect(find.byKey(const ValueKey('entry_complete')), findsOneWidget);
    await _tap(tester, 'entry_next_scan');
    await _tap(tester, 'entry_dev_cases_toggle');
    await _tap(tester, 'entry_case_guest_2');
    await _tap(tester, 'entry_confirm');
    expect(find.byKey(const ValueKey('entry_complete')), findsOneWidget);
    await _tap(tester, 'entry_next_scan');
    await _tap(tester, 'entry_dev_cases_toggle');
    await _tap(tester, 'entry_case_guest_2');
    expect(find.byKey(const ValueKey('entry_duplicate')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
