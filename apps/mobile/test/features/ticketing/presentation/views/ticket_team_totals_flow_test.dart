import 'package:highfive/features/ticketing/presentation/providers/ticket_deposit_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_reversal_providers.dart';

import 'dart:async';

import '../../roster_fixture.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/data/repositories/fixture_ticket_roster_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/local_ticket_account_owner_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/ticket_roster_repository.dart';
import 'package:highfive/features/ticketing/models/ticket_applicant.dart';
import 'package:highfive/features/ticketing/models/ticket_roster_filter.dart';
import 'package:highfive/features/ticketing/models/ticket_roster_scope.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_account_owner_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_preview_session_provider.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_roster_providers.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_roster_view_model.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_roster_view.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_team_totals_section.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';

const _host = (concertId: 'demo-concert', actorId: 'demo-host');
const _member = (concertId: 'demo-concert', actorId: 'demo-member-b');

Future<void> _mount(
  WidgetTester tester,
  TicketRosterRepository repository, {
  LocalTicketAccountOwnerRepository? authority,
  TicketRosterScope scope = _host,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ticketPreviewSessionProvider.overrideWith(
          (ref) => createTicketPreviewSession(ref)
            ..bindRoute(() => true)
            ..selectActor(scope.actorId),
        ),
        ticketRosterRepositoryProvider.overrideWithValue(repository),
        if (repository is FixtureTicketRosterRepository) ...[
          ticketDepositRepositoryProvider.overrideWithValue(repository),
          ticketReversalRepositoryProvider.overrideWithValue(repository),
        ],
        if (repository is FixtureTicketRosterRepository)
          ticketRosterStoreProvider.overrideWith((ref) {
            ref.onDispose(repository.dispose);
            return repository;
          }),
        if (authority != null)
          ticketAccountOwnerRepositoryProvider.overrideWithValue(authority),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: TicketRosterView(scope: scope)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapAction(WidgetTester tester, String key) async {
  final button = find.byKey(ValueKey(key));
  await tester.scrollUntilVisible(
    button,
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
  expect(button.hitTestable(), findsOneWidget);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

Future<void> _showTotals(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.byType(TicketTeamTotalsSection),
    -200,
    scrollable: find
        .byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        )
        .first,
  );
  await tester.pumpAndSettle();
}

Future<void> _pressAndConfirm(WidgetTester tester, String key) async {
  await _tapAction(tester, key);
  await tester.tap(
    find
        .descendant(
          of: find.byType(AppDialog),
          matching: find.byType(AppButton),
        )
        .last,
  );
  await tester.pumpAndSettle();
  await _showTotals(tester);
}

void main() {
  late LocalTicketAccountOwnerRepository authority;
  late FixtureTicketRosterRepository repository;

  setUp(() {
    authority = LocalTicketAccountOwnerRepository();
    authority.assign(_host, _host.actorId);
  });
  tearDown(() async {
    await authority.dispose();
  });

  testWidgets('검색과 상태·팀 필터는 허용된 전체 명단의 합계를 바꾸지 않는다', (tester) async {
    repository = rosterFixture(authority);
    await _mount(tester, repository, authority: authority);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(TicketRosterView)),
    );
    final vm = container.read(ticketRosterViewModelProvider(_host).notifier);
    vm.setSearch('일치하지 않는 합성 표기');
    vm.setFilter(TicketRosterFilter.cancelled);
    vm.setBand('demo-band-b');
    await tester.pumpAndSettle();

    final totals = tester
        .widget<TicketTeamTotalsSection>(find.byType(TicketTeamTotalsSection))
        .totals;
    expect((totals.amount, totals.entered), (105000, 1));
    expect(totals.teams.map((team) => team.bandId), [
      'demo-band-a',
      'demo-band-b',
    ]);
  });

  testWidgets('실제 입금 확인 버튼은 같은 명단 스트림의 합계도 갱신한다', (tester) async {
    repository = rosterFixture(authority);
    await _mount(tester, repository, authority: authority);
    await _tapAction(tester, 'ticketDeposit_confirm_demo-application-02');
    await _showTotals(tester);

    final totals = tester
        .widget<TicketTeamTotalsSection>(find.byType(TicketTeamTotalsSection))
        .totals;
    expect((totals.amount, totals.entered), (135000, 1));
    expect(
      totals.teams.singleWhere((team) => team.bandId == 'demo-band-b').amount,
      45000,
    );
    expect(tester.takeException(), isNull);
  });

  for (final action in [
    (key: 'ticketReversal_returnToPending_demo-application-03', amount: 75000),
    (
      key: 'ticketReversal_acceptCancellation_demo-application-11',
      amount: 75000,
    ),
  ]) {
    testWidgets('${action.key} 후 취소·복원 금액은 합계에서 빠진다', (tester) async {
      repository = rosterFixture(authority);
      await _mount(tester, repository, authority: authority);
      await _pressAndConfirm(tester, action.key);

      final totals = tester
          .widget<TicketTeamTotalsSection>(find.byType(TicketTeamTotalsSection))
          .totals;
      expect((totals.amount, totals.entered), (action.amount, 1));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('팀원 투영은 다른 팀 금액이나 팀 식별자를 합계에 넣지 않는다', (tester) async {
    repository = rosterFixture(authority);
    await _mount(tester, repository, authority: authority, scope: _member);
    final totals = tester
        .widget<TicketTeamTotalsSection>(find.byType(TicketTeamTotalsSection))
        .totals;
    expect((totals.amount, totals.entered), (15000, 0));
    expect(totals.teams, [
      (bandId: 'demo-band-b', label: '예시 밴드 B', amount: 15000, entered: 0),
    ]);
  });

  testWidgets('부분 입장 스트림은 신청 매수 대신 실제 입장 인원만 갱신한다', (tester) async {
    final stream = _EntryRoster();
    addTearDown(stream.dispose);
    await _mount(tester, stream);
    stream.enter(1);
    await tester.pumpAndSettle();
    var totals = tester
        .widget<TicketTeamTotalsSection>(find.byType(TicketTeamTotalsSection))
        .totals;
    expect((totals.amount, totals.entered), (45000, 1));
    stream.enter(2);
    await tester.pumpAndSettle();
    totals = tester
        .widget<TicketTeamTotalsSection>(find.byType(TicketTeamTotalsSection))
        .totals;
    expect((totals.amount, totals.entered), (45000, 2));
  });
}

// 입장 명령은 후속 티켓 범위다. 기존 조회 경계로 도착하는 부분 입장 이벤트만 재현한다.
class _EntryRoster implements TicketRosterRepository {
  final _changes = StreamController<String>.broadcast(sync: true);
  var entered = 0;

  @override
  Stream<String> get changes => _changes.stream;

  void enter(int count) {
    entered = count;
    _changes.add(_host.concertId);
  }

  Future<void> dispose() => _changes.close();

  @override
  Future<List<TicketApplicant>> load(TicketRosterScope scope) async => [
    TicketApplicant(
      id: 'demo-partial',
      concertId: scope.concertId,
      maskedLabel: '가상 관객',
      phoneSuffix: '0000',
      depositorLabel: null,
      quantity: 3,
      requestedAmount: 45000,
      depositedAmount: 45000,
      enteredCount: entered,
      bandId: 'demo-band-a',
      bandLabel: '예시 밴드 A',
      requestedAt: DateTime.utc(2030),
      channel: TicketApplicationChannel.online,
      status: TicketApplicationStatus.confirmed,
      cancellation: TicketCancellationStatus.none,
    ),
  ];
}
