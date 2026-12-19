import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_time_sheet.dart';

import '../../support/capture.dart';

Future<void> _open(
  WidgetTester tester, {
  required TimeOfDay initial,
  required ValueChanged<TimeOfDay?> onResult,
}) async {
  await tester.pumpWidget(
    capturable(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.concertDark,
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                key: const ValueKey('open'),
                onPressed: () async => onResult(
                  await showAppTimeSheet(
                    context,
                    title: '취소 마감 시간',
                    initialTime: initial,
                  ),
                ),
                child: Text(appTimeLabel(initial)),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const ValueKey('open')));
  await tester.pumpAndSettle();
}

CupertinoPicker _wheel(WidgetTester tester, String name) =>
    tester.widget<CupertinoPicker>(find.byKey(ValueKey('appTime_$name')));

void main() {
  testWidgets('시와 분을 직접 돌려 분 단위로 확정하고 중복 반환하지 않는다', (tester) async {
    usePhoneSize(tester, width: 375, height: 812);
    final results = <TimeOfDay?>[];
    await _open(
      tester,
      initial: const TimeOfDay(hour: 18, minute: 13),
      onResult: results.add,
    );
    expect(find.byType(EditableText), findsNothing);
    expect(_wheel(tester, 'hour').scrollController!.selectedItem, 18);
    expect(_wheel(tester, 'minute').scrollController!.selectedItem, 13);
    _wheel(tester, 'hour').scrollController!.jumpToItem(23);
    _wheel(tester, 'minute').scrollController!.jumpToItem(59);
    await tester.pumpAndSettle();
    expect(results, isEmpty);
    await capture(tester, 'time-selection');
    final confirm = find.byKey(const ValueKey('appTime_confirm'));
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(results, [const TimeOfDay(hour: 23, minute: 59)]);
    expect(find.byType(CupertinoPicker), findsNothing);
  });

  testWidgets('좁은 화면에서도 자정을 선택하고 24시간 형식으로 표시한다', (tester) async {
    usePhoneSize(tester, width: 320, height: 568);
    final results = <TimeOfDay?>[];
    await _open(
      tester,
      initial: const TimeOfDay(hour: 23, minute: 59),
      onResult: results.add,
    );
    _wheel(tester, 'hour').scrollController!.jumpToItem(24);
    _wheel(tester, 'minute').scrollController!.jumpToItem(60);
    await tester.pumpAndSettle();
    final confirm = find.byKey(const ValueKey('appTime_confirm'));
    await tester.ensureVisible(confirm);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(appTimeLabel(results.single!), '00:00');
    expect(tester.takeException(), isNull);
  });

  testWidgets('확정하기 전 뒤로 가면 선택한 시간을 버린다', (tester) async {
    usePhoneSize(tester);
    final results = <TimeOfDay?>[];
    await _open(
      tester,
      initial: const TimeOfDay(hour: 9, minute: 5),
      onResult: results.add,
    );
    _wheel(tester, 'minute').scrollController!.jumpToItem(27);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(results, [null]);
  });
}
