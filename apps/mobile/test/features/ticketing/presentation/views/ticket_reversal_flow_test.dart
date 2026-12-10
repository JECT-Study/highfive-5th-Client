import '../../roster_fixture.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/data/repositories/fixture_ticket_roster_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/local_ticket_account_owner_repository.dart';
import 'package:highfive/features/ticketing/models/ticket_applicant.dart';
import 'package:highfive/features/ticketing/models/ticket_reversal.dart';
import 'package:highfive/features/ticketing/models/ticket_reversal_state.dart';
import 'package:highfive/features/ticketing/models/ticket_settings.dart';
import 'package:highfive/features/ticketing/models/ticket_roster_filter.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_account_owner_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_roster_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_preview_session_provider.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_reversal_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_settings_providers.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_preview_session.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_management_preview.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_roster_section.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_roster_view_model.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_reversal_view_model.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';
import 'package:highfive/shared/widgets/app_selection_controls.dart';

const _host = (concertId: 'demo-concert', actorId: 'demo-host');

Future<TicketPreviewSession> _mount(
  WidgetTester tester,
  LocalTicketAccountOwnerRepository authority,
  FixtureTicketRosterRepository repository,
) async {
  final container = ProviderContainer(
    overrides: [
      ticketSettingsClockProvider.overrideWithValue(
        () => DateTime(2026, 11, 28),
      ),
      ticketAccountOwnerRepositoryProvider.overrideWithValue(authority),
      ticketRosterStoreProvider.overrideWith((ref) {
        ref.onDispose(repository.dispose);
        return repository;
      }),
    ],
  );
  container.listen(ticketReversalViewModelProvider(_host), (_, _) {});
  final rootCommand = container.read(
    ticketReversalViewModelProvider(_host).notifier,
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        home: const TicketManagementPreview(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('ticketActor_demo-host')));
  await tester.pumpAndSettle();
  final child = ProviderScope.containerOf(
    tester.element(find.byKey(const ValueKey('ticketAccess_body'))),
  );
  final session = child.read(ticketPreviewSessionProvider);
  session.settings.save(
    TicketSettingsDraft(
      price: '10000',
      capacity: '100',
      account: TicketDemoAccount.sample,
      contact: TicketDemoContact.sample,
      performanceStartsAt: DateTime(2027, 1, 12, 19),
      performanceEndsAt: DateTime(2027, 1, 12, 21),
      registrationClosesAt: DateTime(2027, 1, 12, 18),
      refundClosesAt: DateTime(2027, 1, 12, 17),
      refundPolicy: '합성 공연 환불 규정',
    ),
  );
  await session.pages.create(session.pageScope);
  await tester.pumpAndSettle();
  final scoped = ProviderScope.containerOf(
    tester.element(find.byType(TicketRosterSection)),
  );
  expect(
    scoped.read(ticketReversalViewModelProvider(_host).notifier),
    isNot(same(rootCommand)),
  );
  expect(
    container.read(ticketReversalViewModelProvider(_host).notifier),
    same(rootCommand),
  );
  expect(scoped.read(ticketReversalRepositoryProvider), same(session.roster));
  return session;
}

Future<void> _openAction(WidgetTester tester, String key) async {
  final action = find.byKey(ValueKey(key));
  await tester.scrollUntilVisible(
    action,
    200,
    scrollable: find
        .byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        )
        .first,
  );
  await tester.pumpAndSettle();
  expect(action.hitTestable(), findsOneWidget);
  await tester.tap(action);
  await tester.pumpAndSettle();
}

Future<void> _confirm(WidgetTester tester) async {
  await tester.tap(
    find
        .descendant(
          of: find.byType(AppDialog),
          matching: find.byType(AppButton),
        )
        .last,
  );
  await tester.pumpAndSettle();
}

void main() {
  late LocalTicketAccountOwnerRepository authority;
  late FixtureTicketRosterRepository repository;

  setUp(() {
    authority = LocalTicketAccountOwnerRepository();
    authority.assign(_host, _host.actorId);
    repository = FixtureTicketRosterRepository(
      authority,
      isCurrent: (_) => true,
      now: () => DateTime(2026, 11, 28),
    );
  });
  tearDown(() async {
    await authority.dispose();
  });

  testWidgets('행위자 전환 중 이전 세션의 효과 조회는 반환 전에 거절된다', (tester) async {
    final session = await _mount(tester, authority, repository);
    final pending = session.roster.readReversalState(session.scope);
    session.selectActor('demo-member-b');
    await expectLater(
      pending,
      throwsA(
        isA<TicketReversalFailure>().having(
          (failure) => failure.reason,
          'reason',
          TicketReversalFailureReason.denied,
        ),
      ),
    );
    final current = await session.roster.readReversalState(session.scope);
    expect(current.consumedQuantity, 1);
    expect(current.outbox, isEmpty);
    await tester.pumpAndSettle();
    await closeRosterFixtures(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('복원 버튼은 확인 후 원본 명단과 새 입장 조회를 함께 변경한다', (tester) async {
    await _mount(tester, authority, repository);

    await _openAction(
      tester,
      'ticketReversal_returnToPending_demo-application-03',
    );
    expect(find.byType(AppDialog), findsOneWidget);
    await _confirm(tester);

    final row = (await repository.load(_host))
        .singleWhere((row) => row.id == 'demo-application-03');
    expect(row.status, TicketApplicationStatus.pending);
    expect(
      (await repository.loadEntryPreview(_host))
          .singleWhere((entry) => entry.applicationId == row.id)
          .qrEligible,
      isFalse,
    );
    expect(
      find.byKey(
        const ValueKey('ticketReversal_returnToPending_demo-application-03'),
      ),
      findsNothing,
    );
    await closeRosterFixtures(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('취소 확인에서 닫으면 명단과 알림을 바꾸지 않는다', (tester) async {
    await _mount(tester, authority, repository);
    await _openAction(
      tester,
      'ticketReversal_acceptCancellation_demo-application-01',
    );

    await tester.tap(
      find
          .descendant(
            of: find.byType(AppDialog),
            matching: find.byType(AppButton),
          )
          .first,
    );
    await tester.pumpAndSettle();

    expect(
      (await repository.load(_host))
          .singleWhere((row) => row.id == 'demo-application-01')
          .status,
      TicketApplicationStatus.pending,
    );
    expect((await repository.readReversalState(_host)).outbox, isEmpty);
    await closeRosterFixtures(tester);
  });

  testWidgets('취소 요청 버튼은 확인 후 취소 상태와 합성 알림을 남긴다', (tester) async {
    await _mount(tester, authority, repository);

    await _openAction(
      tester,
      'ticketReversal_acceptCancellation_demo-application-01',
    );
    await _confirm(tester);

    expect(
      (await repository.load(_host))
          .singleWhere((row) => row.id == 'demo-application-01')
          .cancellation,
      TicketCancellationStatus.completed,
    );
    expect((await repository.readReversalState(_host)).outbox, hasLength(1));
    await closeRosterFixtures(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('환불 필요 버튼은 외부 환불 확인 후 완료를 기록한다', (tester) async {
    await _mount(tester, authority, repository);

    await _openAction(
      tester,
      'ticketReversal_recordRefund_demo-application-06',
    );
    await _confirm(tester);

    expect(
      (await repository.load(_host))
          .singleWhere((row) => row.id == 'demo-application-06')
          .cancellation,
      TicketCancellationStatus.completed,
    );
    await closeRosterFixtures(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('일반 복원은 검색 상태 팀을 유지하고 실제 권한과 행위자 변경은 즉시 비운다', (tester) async {
    final session = await _mount(tester, authority, repository);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(TicketRosterSection)),
    );
    final provider = ticketRosterViewModelProvider(_host);
    final vm = container.read(provider.notifier);
    vm.setSearch('관객 03');
    vm.setFilter(TicketRosterFilter.confirmed);
    vm.setBand('demo-band-a');
    await tester.pumpAndSettle();
    await _openAction(
      tester,
      'ticketReversal_returnToPending_demo-application-03',
    );
    await _confirm(tester);
    final after = container.read(provider).requireValue;
    expect(after.query.text, '관객 03');
    expect(after.query.filter, TicketRosterFilter.confirmed);
    expect(after.query.bandId, 'demo-band-a');
    expect(after.visible, isEmpty);
    expect(
      after.applicants
          .singleWhere((row) => row.id == 'demo-application-03')
          .status,
      TicketApplicationStatus.pending,
    );
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      '관객 03',
    );
    authority.assign(_host, 'demo-member-a');
    expect(container.read(provider).value, isNull);
    await tester.pumpAndSettle();
    final revoked = container.read(provider).requireValue;
    expect(revoked.query.text, isEmpty);
    expect(revoked.query.filter, TicketRosterFilter.all);
    expect(revoked.query.bandId, isNull);
    expect(
      revoked.applicants.every((row) => row.depositorLabel == null),
      isTrue,
    );
    vm.setSearch('관객 04');
    session.selectActor('demo-member-b');
    expect(container.read(provider).value, isNull);
    await tester.pumpAndSettle();
    final memberContainer = ProviderScope.containerOf(
      tester.element(find.byType(TicketRosterSection)),
    );
    final memberState = memberContainer
        .read(ticketRosterViewModelProvider(session.scope))
        .requireValue;
    expect(memberState.query.text, isEmpty);
    expect(memberState.query.filter, TicketRosterFilter.all);
    expect(memberState.query.bandId, isNull);
    expect(
      memberState.applicants.every((row) => row.bandId == 'demo-band-b'),
      isTrue,
    );
    await closeRosterFixtures(tester);
    expect(tester.takeException(), isNull);
  });

  for (final scenario in [
    (action: 'returnToPending', id: 'demo-application-03'),
    (action: 'acceptCancellation', id: 'demo-application-01'),
    (action: 'recordRefund', id: 'demo-application-06'),
  ]) {
    testWidgets('이전 ${scenario.action} 콜백은 paint 전 왕복 후 확인창을 열지 않는다', (
      tester,
    ) async {
      final session = await _mount(tester, authority, repository);
      final action = find.byKey(
        ValueKey('ticketReversal_${scenario.action}_${scenario.id}'),
      );
      await tester.scrollUntilVisible(
        action,
        200,
        scrollable: find
            .byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            )
            .first,
      );
      final callback = tester.widget<AppButton>(action).onPressed!;
      session.selectActor('demo-member-a');
      session.selectActor(_host.actorId);
      callback();
      await tester.pumpAndSettle();
      expect(find.byType(AppDialog), findsNothing);
      expect((await repository.readReversalState(_host)).outbox, isEmpty);
      await closeRosterFixtures(tester);
      expect(tester.takeException(), isNull);
    });
    testWidgets('행위자 왕복 뒤 이전 ${scenario.action} 확인은 명단과 효과를 바꾸지 않는다', (
      tester,
    ) async {
      final session = await _mount(tester, authority, repository);
      final beforeRows = await repository.load(_host);
      final before = await repository.readReversalState(_host);
      await _openAction(
        tester,
        'ticketReversal_${scenario.action}_${scenario.id}',
      );

      // paint 전 같은 scope로 돌아와도 이전 의도의 세대는 이미 끝났다.
      session.selectActor('demo-member-a');
      session.selectActor(_host.actorId);
      await _confirm(tester);

      final afterRows = await repository.load(_host);
      final after = await repository.readReversalState(_host);
      expect(
        afterRows.map(
          (row) => (
            row.id,
            row.status,
            row.cancellation,
            row.depositedAmount,
            row.quantity,
            row.enteredCount,
          ),
        ),
        beforeRows.map(
          (row) => (
            row.id,
            row.status,
            row.cancellation,
            row.depositedAmount,
            row.quantity,
            row.enteredCount,
          ),
        ),
      );
      expect(after.consumedQuantity, before.consumedQuantity);
      expect(after.outbox, isEmpty);
      await closeRosterFixtures(tester);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('확인 후 대기로 복원한 신청의 이전 체크 선택이 살아나지 않는다', (tester) async {
    final session = await _mount(tester, authority, repository);
    final checkbox = find.byKey(
      const ValueKey('ticketDeposit_select_demo-application-02'),
    );
    await tester.scrollUntilVisible(
      checkbox,
      200,
      scrollable: find
          .byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          )
          .first,
    );
    tester.widget<AppCheckbox>(checkbox).onChanged!(true);
    await tester.pump();
    expect(tester.widget<AppCheckbox>(checkbox).checked, isTrue);
    await session.roster.confirmDeposit(_host, 'demo-application-02');
    await tester.pumpAndSettle();
    expect(tester.widget<AppCheckbox>(checkbox).checked, isFalse);
    await session.roster.reverse(
      _host,
      'demo-application-02',
      TicketReversalAction.returnToPending,
    );
    await tester.pumpAndSettle();
    expect(tester.widget<AppCheckbox>(checkbox).checked, isFalse);
    final other = find.byKey(
      const ValueKey('ticketDeposit_select_demo-application-12'),
    );
    await tester.scrollUntilVisible(
      other,
      200,
      scrollable: find
          .byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          )
          .first,
    );
    tester.widget<AppCheckbox>(other).onChanged!(true);
    await tester.pump();
    tester
        .widget<AppButton>(
          find.byKey(const ValueKey('ticketDeposit_confirmSelected')),
        )
        .onPressed!();
    await tester.pumpAndSettle();
    final rows = await repository.load(_host);
    expect(
      rows.singleWhere((row) => row.id == 'demo-application-02').status,
      TicketApplicationStatus.pending,
    );
    expect(
      rows.singleWhere((row) => row.id == 'demo-application-12').status,
      TicketApplicationStatus.confirmed,
    );
    await closeRosterFixtures(tester);
    expect(tester.takeException(), isNull);
  });
}
