import 'package:highfive/features/ticketing/presentation/providers/ticket_roster_providers.dart';

import '../../roster_fixture.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/data/repositories/local_ticket_account_owner_repository.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_account_owner_providers.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_roster_section.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_roster_view.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_roster_view_model.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_applicant_row.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_bottom_sheet.dart';
import 'package:highfive/shared/widgets/app_chip.dart';
import 'package:highfive/shared/widgets/app_button.dart';

const _host = (concertId: 'demo-concert', actorId: 'demo-host');
const _member = (concertId: 'demo-concert', actorId: 'demo-member-a');

void main() {
  testWidgets('열린 팀 필터에서 화면 높이가 줄어도 마지막 팀까지 선택할 수 있다', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(466, 678)
      ..padding = const FakeViewPadding(right: 84, bottom: 34);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [...rosterFixtureOverrides()],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: SafeArea(child: TicketRosterView(scope: _host)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(AppFilterChip));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(678, 228);
    await tester.pumpAndSettle();
    final choice = find
        .descendant(
          of: find.byType(AppBottomSheet),
          matching: find.byType(AppButton),
        )
        .last;
    await tester.ensureVisible(choice);
    await tester.pumpAndSettle();
    expect(tester.getRect(choice).right, lessThanOrEqualTo(594));
    expect(tester.getRect(choice).bottom, lessThanOrEqualTo(194));
    await tester.tap(choice);
    await tester.pumpAndSettle();
    expect(find.byType(AppBottomSheet), findsNothing);
  });

  testWidgets('같은 권한의 행 갱신은 검색 선택·포커스를 유지한다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [...rosterFixtureOverrides()],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: TicketRosterView(scope: _host, embedded: true),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(TicketRosterView)),
    );
    container
        .read(ticketAccountOwnerRepositoryProvider)
        .assign(_host, _host.actorId);
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    await tester.tap(field);
    await tester.enterText(field, '관객');
    await tester.pump();
    final controller = tester.widget<TextField>(field).controller!;
    controller.selection = const TextSelection(baseOffset: 0, extentOffset: 1);
    final before = tester.getRect(field);
    await container
        .read(ticketRosterStoreProvider)
        .confirmDeposit(_host, 'demo-application-02');
    await tester.pumpAndSettle();
    expect(controller.text, '관객');
    expect(
      controller.selection,
      const TextSelection(baseOffset: 0, extentOffset: 1),
    );
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );
    expect(tester.getRect(field), before);
    await closeRosterFixtures(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('기존 탭 스크롤 안에 넣어도 내부 세로 스크롤이나 높이 오류가 없다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [...rosterFixtureOverrides()],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: ListView(children: const [TicketRosterSection(scope: _host)]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final scrollables = tester.widgetList<Scrollable>(find.byType(Scrollable));
    expect(
      scrollables.where(
        (scrollable) => scrollable.axisDirection == AxisDirection.down,
      ),
      hasLength(1),
    );
    expect(find.byType(TicketApplicantRow), findsNWidgets(11));
    await closeRosterFixtures(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('검색 입력은 허용 투영과 필터를 따르고 담당 해제 때 표시값도 비운다', (tester) async {
    final authority = LocalTicketAccountOwnerRepository();
    addTearDown(authority.dispose);
    authority.assign(_host, _host.actorId);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...rosterFixtureOverrides(),
          ticketAccountOwnerRepositoryProvider.overrideWithValue(authority),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: TicketRosterView(scope: _host)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey('ticket_roster_filter_confirmed')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '입금 03');
    await tester.pumpAndSettle();

    final rows = tester.widgetList<TicketApplicantRow>(
      find.byType(TicketApplicantRow),
    );
    expect(rows.map((row) => row.applicant.id), ['demo-application-03']);

    authority.revoke(_host);
    await tester.pumpAndSettle();

    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      isEmpty,
    );
    final refreshed = tester.widgetList<TicketApplicantRow>(
      find.byType(TicketApplicantRow),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(TicketRosterView)),
      listen: false,
    );
    expect(
      container.read(ticketRosterViewModelProvider(_host)).requireValue.visible,
      hasLength(11),
    );
    expect(refreshed.first.applicant.id, 'demo-application-01');
    expect(
      refreshed.every((row) => row.applicant.depositorLabel == null),
      isTrue,
    );
    await closeRosterFixtures(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('계좌 담당 해제는 열린 밴드 선택지를 현재 범위로 갱신한다', (tester) async {
    final authority = LocalTicketAccountOwnerRepository();
    addTearDown(authority.dispose);
    const memberB = (concertId: 'demo-concert', actorId: 'demo-member-b');
    authority.assign(_host, memberB.actorId);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...rosterFixtureOverrides(),
          ticketAccountOwnerRepositoryProvider.overrideWithValue(authority),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: TicketRosterView(scope: memberB)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(AppFilterChip));
    await tester.pumpAndSettle();
    expect(find.byType(AppBottomSheet), findsOneWidget);
    final options = find.descendant(
      of: find.byType(AppBottomSheet),
      matching: find.byType(AppButton),
    );
    expect(options, findsNWidgets(3));

    authority.revoke(_host);
    await tester.pumpAndSettle();

    expect(options, findsNWidgets(2));
    await tester.tap(options.last);
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(TicketRosterView)),
      listen: false,
    );
    expect(
      container
          .read(ticketRosterViewModelProvider(memberB))
          .requireValue
          .query
          .bandId,
      'demo-band-b',
    );
    final rows = tester.widgetList<TicketApplicantRow>(
      find.byType(TicketApplicantRow),
    );
    expect(rows, hasLength(5));
    expect(rows.every((row) => row.applicant.bandId == 'demo-band-b'), isTrue);
    await closeRosterFixtures(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('scope 교체와 재진입은 캐시된 자기 검색어를 표시한다', (tester) async {
    final container = ProviderContainer(
      overrides: [...rosterFixtureOverrides()],
    );
    const memberB = (concertId: 'demo-concert', actorId: 'demo-member-b');
    container.listen(ticketRosterViewModelProvider(memberB), (_, _) {});
    final selectedScope = ValueNotifier(_host);
    addTearDown(selectedScope.dispose);
    final app = UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        home: ValueListenableBuilder(
          valueListenable: selectedScope,
          builder: (context, scope, child) =>
              Scaffold(body: TicketRosterView(scope: scope)),
        ),
      ),
    );
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    container
        .read(ticketRosterViewModelProvider(memberB).notifier)
        .setSearch('관객 04');
    await tester.enterText(find.byType(TextField), '관객 03');
    await tester.pumpAndSettle();

    selectedScope.value = memberB;
    await tester.pumpAndSettle();
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      '관객 04',
    );
    expect(
      tester
          .widgetList<TicketApplicantRow>(find.byType(TicketApplicantRow))
          .map((row) => row.applicant.id),
      ['demo-application-04'],
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      '관객 04',
    );
    await closeRosterFixtures(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('권한 없는 입금자 검색은 신청 행이나 입금자 표기를 노출하지 않는다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [...rosterFixtureOverrides()],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: TicketRosterView(scope: _member)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final before = tester.widgetList<TicketApplicantRow>(
      find.byType(TicketApplicantRow),
    );
    expect(before.every((row) => row.applicant.depositorLabel == null), isTrue);

    await tester.enterText(find.byType(TextField), '입금 03');
    await tester.pumpAndSettle();

    expect(find.byType(TicketApplicantRow), findsNothing);
    await closeRosterFixtures(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('외부인에게는 검색 입력과 명단을 그리지 않는다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [...rosterFixtureOverrides()],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: TicketRosterView(
              scope: (concertId: 'demo-concert', actorId: 'demo-guest'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsNothing);
    expect(find.byType(TicketApplicantRow), findsNothing);
    await closeRosterFixtures(tester);
    expect(tester.takeException(), isNull);
  });
}
