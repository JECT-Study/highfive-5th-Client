import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/entry/presentation/providers/entry_providers.dart';
import 'package:highfive/features/entry/presentation/view_models/entry_view_model.dart';
import 'package:highfive/features/entry/presentation/views/entry_demo_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_top_bar.dart';
import 'package:highfive/shared/widgets/show/entry_attendee_row.dart';

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Finder _key(String value) => find.byKey(ValueKey(value));

Finder _detail(String bookingId) => find.descendant(
  of: _key('entry_search_booking_$bookingId'),
  matching: find.byType(AppIconButton),
);

Future<void> _query(WidgetTester tester, String value) async {
  await tester.enterText(_key('entry_search_query'), value);
  await tester.pumpAndSettle();
}

Future<void> _start(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(theme: AppTheme.light, home: const EntryDemoRoot()),
    ),
  );
  await _tap(tester, _key('entry_name_search'));
}

EntryAttendeeRow _pair(WidgetTester tester) => tester.widget<EntryAttendeeRow>(
  find.descendant(
    of: _key('entry_search_booking_demo-booking-pair'),
    matching: find.byType(EntryAttendeeRow),
  ),
);

int _count(WidgetTester tester) => int.parse(
  RegExp(r'\d+')
      .firstMatch(tester.widget<Text>(_key('entry_search_count')).data!)![0]!,
);

List<int> _totals(WidgetTester tester) =>
    RegExp(r'\d+')
        .allMatches(tester.widget<Text>(_key('entry_totals')).data!)
        .map((match) => int.parse(match[0]!))
        .toList();

void main() {
  for (final change in ['revoke', 'scope', 'sameActor']) {
    testWidgets('$change 외부 변경은 사용자 조작 없이 검색어·명단·현황을 지운다', (tester) async {
      await _start(tester);
      await _query(tester, '가상');
      expect(find.byType(EntryAttendeeRow), findsNWidgets(2));
      expect(_totals(tester), [0, 3]);
      final entryContainer = ProviderScope.containerOf(
        tester.element(find.byType(EntryDemoView)),
      );
      final repository = entryContainer.read(entryRepositoryProvider);
      final originalScope = repository.scope;

      switch (change) {
        case 'revoke':
          repository.revokeOperator(repository.scope);
        case 'scope':
          repository.activate('demo-other-concert', 'demo-other-operator');
        case 'sameActor':
          repository.activate('demo-concert', 'demo-operator');
      }
      await tester.pumpAndSettle();

      expect(_key('entry_denied'), findsOneWidget);
      expect(_key('entry_search_count'), findsNothing);
      expect(find.byType(EntryAttendeeRow), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(_totals(tester), isEmpty);
      final state = entryContainer.read(entryViewModelProvider);
      expect(state.scope, same(originalScope));
      expect(state.query, isEmpty);
      expect(state.matches, isEmpty);
      expect(state.result!.guest, isNull);
      expect(state.totals, isNull);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('검색 전과 0건·1건·동명이인 여러 건을 구별하고 실제 신청 수를 표시한다', (tester) async {
    await _start(tester);
    expect(_key('entry_search_initial'), findsOneWidget);
    expect(find.byType(EntryAttendeeRow), findsNothing);
    await _query(tester, '   ');
    expect(_key('entry_search_initial'), findsOneWidget);
    await _query(tester, '없는 가명');
    expect(_key('entry_search_empty'), findsOneWidget);
    expect(find.byType(EntryAttendeeRow), findsNothing);
    expect(_count(tester), 0);

    await _query(tester, '입금 대기');
    expect(find.byType(EntryAttendeeRow), findsOneWidget);
    expect(_count(tester), 1);
    await _query(tester, '가상');
    expect(find.byType(EntryAttendeeRow), findsNWidgets(2));
    expect(_count(tester), 2);
    expect(
      tester
          .widgetList<EntryAttendeeRow>(find.byType(EntryAttendeeRow))
          .map((row) => row.phone),
      ['가짜 0001', '가짜 0002'],
    );
  });

  for (final sample in const [
    (query: '입금 대기', booking: 'demo-booking-pending', result: 'entry_unpaid'),
    (query: '취소', booking: 'demo-booking-cancelled', result: 'entry_cancelled'),
    (query: '가상', booking: 'demo-booking-confirmed', result: 'entry_expired'),
  ]) {
    testWidgets('${sample.result} 행은 쓰기 없이 이유를 확인하고 같은 검색으로 복귀한다', (
      tester,
    ) async {
      await _start(tester);
      await _query(tester, sample.query);
      final row = tester.widget<EntryAttendeeRow>(
        find.descendant(
          of: _key('entry_search_booking_${sample.booking}'),
          matching: find.byType(EntryAttendeeRow),
        ),
      );
      expect(row.onEnter, isNull);

      await _tap(tester, _detail(sample.booking));

      expect(_key(sample.result), findsOneWidget);
      expect(_key('entry_confirm'), findsNothing);
      expect(tester.widget<Text>(_key('entry_totals')).data, contains('입장 0'));
      await _tap(tester, _key('entry_next_scan'));
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        sample.query,
      );
    });
  }

  testWidgets('행 본문은 소비하지 않고 명시적 확정 뒤 부분·완료 잔여가 같은 목록에 반영된다', (tester) async {
    await _start(tester);
    await _query(tester, '가상');
    await _tap(
      tester,
      find.descendant(
        of: _key('entry_search_booking_demo-booking-pair'),
        matching: find.text('가상 관객'),
      ),
    );
    expect(_key('entry_result'), findsNothing);
    expect(tester.widget<Text>(_key('entry_totals')).data, contains('입장 0'));
    await _tap(tester, _detail('demo-booking-pair'));
    expect(_key('entry_result'), findsOneWidget);
    expect(tester.widget<Text>(_key('entry_totals')).data, contains('입장 0'));

    await _tap(tester, _key('entry_confirm'));
    expect(_key('entry_complete'), findsOneWidget);
    await _tap(tester, _key('entry_next_scan'));
    expect(_pair(tester).enterLabel, '1명');
    expect(_pair(tester).onEnter, isNotNull);
    expect(
      tester.widget<Text>(_key('entry_search_status_demo-booking-pair')).data,
      contains('부분 입장'),
    );
    await _tap(tester, _detail('demo-booking-pair'));
    await _tap(tester, _key('entry_confirm'));
    await _tap(tester, _key('entry_next_scan'));
    expect(_pair(tester).enterLabel, '0명');
    expect(_pair(tester).onEnter, isNull);
    await _tap(tester, _detail('demo-booking-pair'));
    expect(_key('entry_duplicate'), findsOneWidget);
    expect(tester.widget<Text>(_key('entry_totals')).data, contains('입장 2'));
  });

  testWidgets('입장 가능한 행의 실제 인원 버튼은 조회만 하고 확정해야 정확히 한 명 입장한다', (tester) async {
    await _start(tester);
    await _query(tester, '가상');
    final enterButton = find.descendant(
      of: _key('entry_search_booking_demo-booking-pair'),
      matching: find.byType(AppButton),
    );

    await _tap(tester, enterButton);

    expect(_key('entry_result'), findsOneWidget);
    expect(
      find.descendant(
        of: _key('entry_guest_details'),
        matching: find.text('0001'),
      ),
      findsOneWidget,
    );
    expect(_totals(tester), [0, 3]);

    await _tap(tester, _key('entry_confirm'));

    expect(_key('entry_complete'), findsOneWidget);
    expect(_totals(tester), [1, 3]);
    expect(
      find.descendant(
        of: _key('entry_guest_details'),
        matching: find.text('demo-unit-1'),
      ),
      findsOneWidget,
    );
    await _tap(tester, _key('entry_next_scan'));
    expect(_pair(tester).enterLabel, '1명');
    expect(_totals(tester), [1, 3]);
  });

  testWidgets('권한 거절의 복귀 버튼은 검색을 닫고 스캔으로 돌아가며 재진입에도 명단을 노출하지 않는다', (
    tester,
  ) async {
    await _start(tester);
    await _query(tester, '가상');
    await _tap(tester, _detail('demo-booking-pair'));
    await _tap(tester, _key('entry_dev_cases_toggle'));

    await _tap(tester, _key('entry_revoke_before_confirm'));

    expect(_key('entry_denied'), findsOneWidget);
    expect(find.byType(EntryAttendeeRow), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(_key('entry_next_scan'), findsNothing);

    await _tap(tester, _key('entry_search_denied_back'));

    expect(_key('entry_scan'), findsOneWidget);
    expect(_key('entry_denied'), findsNothing);
    expect(_key('entry_search_back'), findsNothing);
    expect(_key('entry_search'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    await _tap(tester, _key('entry_name_search'));
    expect(_key('entry_denied'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });
}
