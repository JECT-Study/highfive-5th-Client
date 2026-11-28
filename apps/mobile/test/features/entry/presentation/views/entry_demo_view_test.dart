import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/entry/presentation/views/entry_demo_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/qr/qr_list_card.dart';

Future<void> _start(WidgetTester tester) => tester.pumpWidget(
  ProviderScope(
    child: MaterialApp(theme: AppTheme.light, home: const EntryDemoView()),
  ),
);

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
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
    final first = tester.widget<QrListCard>(find.byType(QrListCard));
    final firstTime = first.rows.last.value;

    await _tap(tester, 'entry_next_scan');
    await _tap(tester, 'entry_case_guest_1');
    expect(find.byKey(const ValueKey('entry_duplicate')), findsOneWidget);
    expect(find.byKey(const ValueKey('entry_confirm')), findsNothing);
    expect(
      tester.widget<QrListCard>(find.byType(QrListCard)).rows.last.value,
      firstTime,
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('entry_totals'))).data,
      contains('입장 1'),
    );

    await _tap(tester, 'entry_next_scan');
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

    await _tap(tester, 'entry_revoke_before_confirm');

    expect(find.byKey(const ValueKey('entry_denied')), findsOneWidget);
    expect(find.byType(QrListCard), findsNothing);
    expect(find.byKey(const ValueKey('entry_confirm')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('entry_totals'))).data,
      isNot(contains('0')),
    );
  });

  testWidgets('좁은 화면에서 스크롤로 확정까지 접근하고 이름 검색은 아직 실행하지 않는다', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _start(tester);
    final search = tester.widget<AppButton>(
      find.byKey(const ValueKey('entry_name_search')),
    );
    expect(search.onPressed, isNull);
    await _tap(tester, 'entry_case_guest_1');
    await _tap(tester, 'entry_confirm');

    expect(find.byKey(const ValueKey('entry_complete')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
