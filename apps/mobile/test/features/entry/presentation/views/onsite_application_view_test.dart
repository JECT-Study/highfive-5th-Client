import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/entry/data/repositories/synthetic_entry_repository.dart';
import 'package:highfive/features/entry/models/entry_ticket.dart';
import 'package:highfive/features/entry/presentation/providers/entry_providers.dart';
import 'package:highfive/features/entry/presentation/view_models/entry_view_model.dart';
import 'package:highfive/features/entry/presentation/view_models/onsite_application_view_model.dart';
import 'package:highfive/features/entry/presentation/views/entry_demo_view.dart';
import 'package:highfive/features/entry/presentation/views/onsite_application_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_top_bar.dart';
import 'package:highfive/shared/widgets/qr/qr_list_card.dart';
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
  testWidgets('같은 신청의 검토 B를 다시 열면 과거 검토 A의 권한 회수 콜백은 무효다', (tester) async {
    await start(tester);
    await tap(tester, 'onsite_open_sheet');
    await tap(tester, 'onsite_create_pending');
    await reviewFirst(tester);
    final scoped = ProviderScope.containerOf(
      tester.element(find.byType(OnsiteApplicationView)),
    );
    final repository = scoped.read(entryRepositoryProvider);
    final scope = repository.scope;
    final reviewA = scoped.read(onsiteApplicationViewModelProvider).review!;
    await tap(tester, 'entry_dev_cases_toggle');
    final staleRevoke = tester
        .widget<AppButton>(keyed('onsite_revoke_review'))
        .onPressed!;
    await tap(tester, 'onsite_cancel_review');
    await reviewFirst(tester);
    final reviewB = scoped.read(onsiteApplicationViewModelProvider).review!;
    expect(reviewB, isNot(same(reviewA)));
    expect(reviewB.bookingId, reviewA.bookingId);

    staleRevoke();
    await tester.pumpAndSettle();

    expect(
      scoped.read(onsiteApplicationViewModelProvider).review,
      same(reviewB),
    );
    expect(keyed('onsite_transfer_review'), findsOneWidget);
    expect(repository.totals(scope)!.confirmed, 3);
    expect(
      repository.onsiteApplications(scope)!.single.status,
      EntryBookingStatus.pending,
    );
    await tap(tester, 'entry_dev_cases_toggle');
    await tap(tester, 'onsite_revoke_review');
    expect(repository.totals(scope), isNull);
    expect(keyed('onsite_denied'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('외부 입금 확인은 열린 증빙 대신 확인 결과와 같은 원장 현황을 표시한다', (tester) async {
    await start(tester);
    await tap(tester, 'onsite_open_sheet');
    await tap(tester, 'onsite_create_pending');
    await reviewFirst(tester);
    final staleConfirm = tester
        .widget<AppButton>(keyed('onsite_confirm_deposit'))
        .onPressed!;
    final repository = repositoryOf(tester);
    final externalReview = repository.reviewSyntheticTransfer(
      repository.scope,
      'demo-onsite-1',
    )!;

    repository.confirmOnsiteDeposit(externalReview);
    repository.closeSyntheticTransfer(externalReview);
    await tester.pumpAndSettle();
    staleConfirm();
    await tester.pumpAndSettle();

    expect(keyed('onsite_transfer_review'), findsNothing);
    expect(keyed('onsite_outcome_confirmed'), findsOneWidget);
    expect(keyed('onsite_row_demo-onsite-1'), findsOneWidget);
    expect(keyed('onsite_outcome_denied'), findsNothing);
    expect(visibleTotals(tester), [0, 5]);
    expect(tester.takeException(), isNull);
  });

  for (final reviewing in [false, true]) {
    testWidgets('과거 ${reviewing ? '검토' : '시트'}의 닫기와 뒤로가기 콜백은 새 단계를 닫지 않는다', (
      tester,
    ) async {
      await start(tester);
      if (reviewing) {
        for (var index = 0; index < 2; index++) {
          await tap(tester, 'onsite_open_sheet');
          await tap(tester, 'onsite_create_pending');
        }
        await reviewFirst(tester);
      } else {
        await tap(tester, 'onsite_open_sheet');
      }
      final closeKey = reviewing
          ? 'onsite_cancel_review'
          : 'onsite_close_sheet';
      final staleClose = tester.widget<AppButton>(keyed(closeKey)).onPressed!;
      final staleBack = tester
          .widget<AppIconButton>(keyed('onsite_back'))
          .onPressed!;
      await tap(tester, closeKey);
      if (reviewing) {
        final second = find.descendant(
          of: keyed('onsite_row_demo-onsite-2'),
          matching: find.byType(AppButton),
        );
        await tester.ensureVisible(second);
        await tester.tap(second);
        await tester.pumpAndSettle();
      } else {
        await tap(tester, 'onsite_open_sheet');
      }
      final container = ProviderScope.containerOf(
        tester.element(find.byType(OnsiteApplicationView)),
      );
      final before = container.read(onsiteApplicationViewModelProvider);
      final repository = repositoryOf(tester);

      staleClose();
      staleBack();
      await tester.pumpAndSettle();

      final after = container.read(onsiteApplicationViewModelProvider);
      if (reviewing) {
        expect(after.review, same(before.review));
        expect(after.review!.bookingId, 'demo-onsite-2');
        expect(keyed('onsite_transfer_review'), findsOneWidget);
      } else {
        expect(after.request, same(before.request));
        expect(after.request, isNotNull);
        expect(keyed('onsite_application_sheet'), findsOneWidget);
      }
      expect(repositoryOf(tester), same(repository));
      expect(after.rows, hasLength(reviewing ? 2 : 0));
      expect(visibleTotals(tester), [0, 3]);
      await tap(tester, closeKey);
      expect(
        container.read(onsiteApplicationViewModelProvider).request,
        isNull,
      );
      expect(container.read(onsiteApplicationViewModelProvider).review, isNull);
      expect(keyed('onsite_page'), findsOneWidget);
      expect(visibleTotals(tester), [0, 3]);
      expect(tester.takeException(), isNull);
    });
  }

  for (final sameBooking in [false, true]) {
    testWidgets('과거 A 취소 버튼은 ${sameBooking ? 'A의 새 검토' : 'B 검토'}를 취소하지 않는다', (
      tester,
    ) async {
      await start(tester);
      for (var index = 0; index < 2; index++) {
        await tap(tester, 'onsite_open_sheet');
        await tap(tester, 'onsite_create_pending');
      }
      await reviewFirst(tester);
      await tap(tester, 'entry_dev_cases_toggle');
      final staleCancel = tester
          .widget<AppButton>(keyed('onsite_cancel_application'))
          .onPressed!;
      await tap(tester, 'onsite_cancel_review');
      final targetId = sameBooking ? 'demo-onsite-1' : 'demo-onsite-2';
      final target = find.descendant(
        of: keyed('onsite_row_$targetId'),
        matching: find.byType(AppButton),
      );
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
      await tap(tester, 'entry_dev_cases_toggle');
      final container = ProviderScope.containerOf(
        tester.element(find.byType(OnsiteApplicationView)),
      );
      final currentReview = container
          .read(onsiteApplicationViewModelProvider)
          .review!;
      final currentCancel = tester
          .widget<AppButton>(keyed('onsite_cancel_application'))
          .onPressed!;
      final repository = repositoryOf(tester);

      staleCancel();
      await tester.pumpAndSettle();

      expect(
        container.read(onsiteApplicationViewModelProvider).review,
        same(currentReview),
      );
      expect(keyed('onsite_transfer_review'), findsOneWidget);
      final rows = repository.onsiteApplications(repository.scope)!;
      expect(rows, hasLength(2));
      expect(
        rows.every((row) => row.status == EntryBookingStatus.pending),
        isTrue,
      );
      expect(visibleTotals(tester), [0, 3]);
      currentCancel();
      currentCancel();
      await tester.pumpAndSettle();
      final remaining = repository.onsiteApplications(repository.scope)!;
      expect(remaining, hasLength(1));
      expect(
        remaining.single.id,
        sameBooking ? 'demo-onsite-2' : 'demo-onsite-1',
      );
      expect(keyed('onsite_transfer_review'), findsNothing);
      expect(keyed('onsite_outcome_cancelled'), findsOneWidget);
      expect(keyed('onsite_outcome_denied'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  for (final firstConfirmed in [false, true]) {
    testWidgets(
      '첫 신청이 ${firstConfirmed ? '확인' : '대기'}여도 두 번째 확인 행은 해당 신청의 한 매만 입장시킨다',
      (tester) async {
        await start(tester);
        await tap(tester, 'onsite_open_sheet');
        await tap(tester, 'onsite_create_pending');
        if (firstConfirmed) {
          await reviewFirst(tester);
          await tap(tester, 'onsite_confirm_deposit');
        }
        await tap(tester, 'onsite_open_sheet');
        await tap(tester, 'onsite_create_pending');
        final secondAction = find.descendant(
          of: keyed('onsite_row_demo-onsite-2'),
          matching: find.byType(AppButton),
        );
        await tester.ensureVisible(secondAction);
        await tester.tap(secondAction);
        await tester.pumpAndSettle();
        await tap(tester, 'onsite_confirm_deposit');
        final repository = repositoryOf(tester);
        final container = ProviderScope.containerOf(
          tester.element(find.byType(OnsiteApplicationView)),
        );

        await tester.ensureVisible(secondAction);
        await tester.tap(secondAction);
        await tester.pumpAndSettle();

        expect(keyed('entry_result'), findsOneWidget);
        final selected = container.read(entryViewModelProvider);
        expect(selected.selection!.bookingId, 'demo-onsite-2');
        expect(selected.selection!.ticketId, 'demo-onsite-2-unit-1');
        expect(
          tester.widget<QrListCard>(keyed('entry_guest_details')).rows,
          contains((label: '합성 신청', value: 'demo-onsite-2')),
        );
        final confirm = tester
            .widget<AppButton>(keyed('entry_confirm'))
            .onPressed!;
        confirm();
        confirm();
        await tester.pumpAndSettle();

        expect(keyed('entry_complete'), findsOneWidget);
        expect(visibleTotals(tester), [1, firstConfirmed ? 7 : 5]);
        final scope = repository.scope;
        final rows = repository.search(scope, '현장 합성 관객')!;
        final first = rows.singleWhere(
          (row) => row.booking.id == 'demo-onsite-1',
        );
        final second = rows.singleWhere(
          (row) => row.booking.id == 'demo-onsite-2',
        );
        expect(first.remaining, 2);
        expect(
          first.booking.status,
          firstConfirmed
              ? EntryBookingStatus.confirmed
              : EntryBookingStatus.pending,
        );
        expect(second.remaining, 1);
        expect(
          repository.inspect(scope, 'demo-onsite-2-unit-1').verdict,
          EntryVerdict.duplicate,
        );
        await tap(tester, 'entry_next_scan');
        for (final id in ['demo-onsite-1', 'demo-onsite-2']) {
          expect(
            tester.widget<Text>(keyed('entry_search_identity_$id')).data,
            contains(id),
          );
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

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
