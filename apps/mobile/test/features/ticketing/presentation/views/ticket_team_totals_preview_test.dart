import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/models/ticket_settings.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_preview_session_provider.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_settings_providers.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_preview_session.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_roster_view_model.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_management_preview.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_roster_section.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_team_totals_section.dart';
import 'package:highfive/shared/theme/app_theme.dart';

Future<TicketPreviewSession> _mount(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ticketSettingsClockProvider.overrideWithValue(
          () => DateTime(2026, 11, 28),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const TicketManagementPreview(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('ticketActor_demo-host')));
  await tester.pumpAndSettle();
  final container = ProviderScope.containerOf(
    tester.element(find.byKey(const ValueKey('ticketAccess_body'))),
  );
  final session = container.read(ticketPreviewSessionProvider);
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
      refundPolicy: '합성 환불 규정',
    ),
  );
  await session.pages.create(session.pageScope);
  session.accountOwners.assign(session.scope, session.actorId);
  await tester.pumpAndSettle();
  return session;
}

Future<void> _showTotals(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.byType(TicketTeamTotalsSection),
    250,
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

void main() {
  setUpAll(() async {
    final fonts = FontLoader('Pretendard');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      fonts.addFont(
        rootBundle.load('assets/fonts/pretendard/Pretendard-$weight.otf'),
      );
    }
    await fonts.load();
  });

  testWidgets('320 폭 중첩 미리보기에서도 합계 금액과 원 단위는 한 줄이다', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 932);
    addTearDown(tester.view.reset);
    await _mount(tester);
    await _showTotals(tester);
    final amount = find.byKey(const ValueKey('ticket_totals_amount'));
    final text = tester.widget<Text>(amount).data!;
    expect(text, '105,000원');
    final paragraph = tester.renderObject<RenderParagraph>(amount);
    final lines = paragraph
        .getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: text.length),
        )
        .map((box) => box.top)
        .toSet();
    expect(lines, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('실제 방문에서 권한 회수는 전역 합계를 즉시 버리고 밴드 투영만 다시 보인다', (tester) async {
    final session = await _mount(tester);
    await _showTotals(tester);
    expect(
      tester
          .widget<TicketTeamTotalsSection>(find.byType(TicketTeamTotalsSection))
          .totals
          .amount,
      105000,
    );
    await tester.tap(find.byKey(const ValueKey('ticketActor_demo-member-b')));
    await tester.pumpAndSettle();
    await _showTotals(tester);
    final child = ProviderScope.containerOf(
      tester.element(find.byType(TicketRosterSection)),
    );
    final state = child.read(ticketRosterViewModelProvider(session.scope));
    expect(
      state.requireValue.applicants.every((row) => row.depositorLabel == null),
      isTrue,
    );
    final totals = tester
        .widget<TicketTeamTotalsSection>(find.byType(TicketTeamTotalsSection))
        .totals;
    expect((totals.amount, totals.entered), (15000, 0));
    expect(totals.teams.map((team) => team.bandId), ['demo-band-b']);

    await tester.tap(find.byKey(const ValueKey('ticketActor_demo-guest')));
    await tester.pumpAndSettle();
    expect(find.byType(TicketTeamTotalsSection), findsNothing);
  });

  testWidgets('같은 접근 핸들 행 갱신은 검색 조건과 무관하게 합계를 갱신한다', (tester) async {
    final session = await _mount(tester);
    await _showTotals(tester);
    final child = ProviderScope.containerOf(
      tester.element(find.byType(TicketRosterSection)),
    );
    final provider = ticketRosterViewModelProvider(session.scope);
    final vm = child.read(provider.notifier);
    vm.setSearch('존재하지 않는 합성 신청');
    await tester.pumpAndSettle();
    await session.roster.confirmDeposit(session.scope, 'demo-application-02');
    await tester.pumpAndSettle();
    expect(child.read(provider).requireValue.query.text, '존재하지 않는 합성 신청');
    expect(child.read(provider).requireValue.visible, isEmpty);
    final totals = tester
        .widget<TicketTeamTotalsSection>(find.byType(TicketTeamTotalsSection))
        .totals;
    expect((totals.amount, totals.entered), (135000, 1));
    expect(totals.teams.map((team) => team.amount), [90000, 45000]);
    expect(tester.takeException(), isNull);
  });
}
