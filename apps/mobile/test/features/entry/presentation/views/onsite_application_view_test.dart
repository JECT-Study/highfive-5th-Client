import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/entry/data/repositories/synthetic_entry_repository.dart';
import 'package:highfive/features/entry/presentation/providers/entry_providers.dart';
import 'package:highfive/features/entry/presentation/views/entry_demo_view.dart';
import 'package:highfive/features/entry/presentation/views/onsite_application_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/show/entry_attendee_row.dart';

Finder keyed(String key) => find.byKey(ValueKey(key));

Future<void> tap(WidgetTester tester, String key) async {
  final target = keyed(key);
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> start(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(theme: AppTheme.light, home: const EntryDemoRoot()),
    ),
  );
  await tap(tester, 'entry_onsite_application');
}

Future<void> reviewFirst(WidgetTester tester) async {
  final button = find.descendant(
    of: keyed('onsite_row_demo-onsite-1'),
    matching: find.byType(AppButton),
  );
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

List<int> visibleTotals(WidgetTester tester) =>
    RegExp(r'\d+')
        .allMatches(tester.widget<Text>(keyed('entry_totals')).data!)
        .map((match) => int.parse(match[0]!))
        .toList();

SyntheticEntryRepository repositoryOf(WidgetTester tester) =>
    ProviderScope.containerOf(
      tester.element(find.byType(OnsiteApplicationView)),
    ).read(entryRepositoryProvider);

void main() {
  testWidgets('개발 CTA에서 표식 열기·시스템 닫기는 신청 없이 같은 원장으로 돌아간다', (tester) async {
    await start(tester);
    final repository = repositoryOf(tester);
    await tap(tester, 'onsite_open_sheet');
    expect(keyed('onsite_qr_placeholder'), findsOneWidget);
    expect(visibleTotals(tester), [0, 3]);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(keyed('onsite_application_sheet'), findsNothing);
    expect(keyed('onsite_empty'), findsOneWidget);
    expect(repositoryOf(tester), same(repository));
    expect(repository.onsiteApplications(repository.scope), isEmpty);
    await tap(tester, 'onsite_back');
    expect(keyed('entry_scan'), findsOneWidget);
    await tap(tester, 'entry_onsite_application');
    expect(repositoryOf(tester), same(repository));
    expect(visibleTotals(tester), [0, 3]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('합성 접수·검토·입금과 J172 검색·J171 개별 입장은 별도 동작이다', (tester) async {
    await start(tester);
    await tap(tester, 'onsite_open_sheet');
    final create = tester
        .widget<AppButton>(keyed('onsite_create_pending'))
        .onPressed!;
    create();
    create();
    await tester.pumpAndSettle();
    expect(keyed('onsite_row_demo-onsite-1'), findsOneWidget);
    expect(keyed('onsite_row_demo-onsite-2'), findsNothing);
    expect(visibleTotals(tester), [0, 3]);
    await reviewFirst(tester);
    expect(keyed('onsite_transfer_review'), findsOneWidget);
    expect(visibleTotals(tester), [0, 3]);
    await tap(tester, 'onsite_cancel_review');
    expect(visibleTotals(tester), [0, 3]);
    await reviewFirst(tester);
    final confirm = tester
        .widget<AppButton>(keyed('onsite_confirm_deposit'))
        .onPressed!;
    confirm();
    confirm();
    await tester.pumpAndSettle();
    expect(keyed('onsite_outcome_confirmed'), findsOneWidget);
    expect(visibleTotals(tester), [0, 5]);

    await tap(tester, 'onsite_lookup');

    expect(keyed('entry_search'), findsOneWidget);
    expect(keyed('entry_search_booking_demo-onsite-1'), findsOneWidget);
    expect(visibleTotals(tester), [0, 5]);
    final row = tester.widget<EntryAttendeeRow>(
      find.descendant(
        of: keyed('entry_search_booking_demo-onsite-1'),
        matching: find.byType(EntryAttendeeRow),
      ),
    );
    row.onDetail!();
    await tester.pumpAndSettle();
    expect(keyed('entry_result'), findsOneWidget);
    expect(visibleTotals(tester), [0, 5]);
    await tap(tester, 'entry_confirm');
    expect(keyed('entry_complete'), findsOneWidget);
    expect(visibleTotals(tester), [1, 5]);
    await tap(tester, 'entry_next_scan');
    expect(keyed('entry_search_status_demo-onsite-1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('권한 회수는 검토 화면을 즉시 지우며 과거 버튼도 복구하지 못한다', (tester) async {
    await start(tester);
    await tap(tester, 'onsite_open_sheet');
    await tap(tester, 'onsite_create_pending');
    await reviewFirst(tester);
    final confirm = tester
        .widget<AppButton>(keyed('onsite_confirm_deposit'))
        .onPressed!;
    final repository = repositoryOf(tester);

    repository.revokeOperator(repository.scope);
    await tester.pumpAndSettle();
    confirm();
    await tester.pumpAndSettle();

    expect(keyed('onsite_denied'), findsOneWidget);
    expect(keyed('onsite_transfer_review'), findsNothing);
    expect(keyed('onsite_row_demo-onsite-1'), findsNothing);
    expect(keyed('onsite_outcome_confirmed'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('마감 뒤 신규 CTA는 비활성이어도 기존 티켓 검색은 연결되어 있다', (tester) async {
    await start(tester);
    await tap(tester, 'onsite_open_sheet');
    await tap(tester, 'onsite_create_pending');
    await reviewFirst(tester);
    await tap(tester, 'onsite_confirm_deposit');
    await tap(tester, 'entry_dev_cases_toggle');
    await tap(tester, 'onsite_close_sales');

    expect(
      tester.widget<AppButton>(keyed('onsite_open_sheet')).onPressed,
      isNull,
    );
    expect(visibleTotals(tester), [0, 5]);
    await tap(tester, 'onsite_lookup');
    expect(keyed('entry_search_booking_demo-onsite-1'), findsOneWidget);
    expect(visibleTotals(tester), [0, 5]);
    expect(tester.takeException(), isNull);
  });
}
