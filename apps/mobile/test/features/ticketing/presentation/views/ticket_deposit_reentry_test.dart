import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/models/ticket_applicant.dart';
import 'package:highfive/features/ticketing/models/ticket_deposit_confirmation.dart';
import 'package:highfive/features/ticketing/models/ticket_roster_scope.dart';
import 'package:highfive/features/ticketing/models/ticket_settings.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_preview_session_provider.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_roster_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_settings_providers.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_deposit_view_model.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_roster_view_model.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_management_preview.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_roster_section.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_applicant_row.dart';
import 'package:highfive/shared/theme/app_theme.dart';

void main() {
  testWidgets('행위자 선택이 예약한 빌드는 성공 pop 뒤 핸들을 다시 읽지 않는다', (tester) async {
    final container = ProviderContainer();
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          navigatorKey: navigator,
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                key: const ValueKey('openPendingPreview'),
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => const TicketManagementPreview(),
                  ),
                ),
                child: const Text('미리보기'),
              ),
            ),
          ),
        ),
      ),
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
    });
    await tester.tap(find.byKey(const ValueKey('openPendingPreview')));
    await tester.pumpAndSettle();
    final session = ProviderScope.containerOf(
      tester.element(find.byKey(const ValueKey('ticketActor_demo-host'))),
    ).read(ticketPreviewSessionProvider);
    session.selectActor('demo-host');
    final retired = session.roster;
    final scope = session.scope;
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await expectLater(retired.load(scope), throwsA(isA<TicketRosterFailure>()));
  });

  for (final immediateReentry in [false, true]) {
    testWidgets('실제 경로 종료·재진입은 입금 결과를 유지한다: 즉시=$immediateReentry', (
      tester,
    ) async {
      final container = ProviderContainer(
        overrides: [
          ticketSettingsClockProvider.overrideWithValue(
            () => DateTime(2026, 11, 28),
          ),
        ],
      );
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            navigatorKey: navigator,
            theme: AppTheme.light,
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  key: const ValueKey('openPreview'),
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => const TicketManagementPreview(),
                    ),
                  ),
                  child: const Text('미리보기'),
                ),
              ),
            ),
          ),
        ),
      );
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        container.dispose();
      });
      await tester.tap(find.byKey(const ValueKey('openPreview')));
      await tester.pumpAndSettle();
      final first = ProviderScope.containerOf(
        tester.element(
          find.byKey(const ValueKey('ticketActor_demo-host')).last,
        ),
      ).read(ticketPreviewSessionProvider);
      first.selectActor('demo-host');
      final host = first.scope;
      first.settings.save(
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
      await first.pages.create(first.pageScope);
      first.accountOwners.assign(host, 'demo-member-a');
      first.selectActor('demo-member-a');
      final retired = first.roster;
      final member = first.scope;
      await retired.confirmDeposit(member, 'demo-application-02');
      await tester.pumpAndSettle();
      final child = ProviderScope.containerOf(
        tester.element(find.byType(TicketRosterSection)),
      );
      final commandProvider = ticketDepositViewModelProvider(member);
      await child.read(commandProvider.future);
      final oldConfirm = child.read(commandProvider.notifier).confirm;
      final rosterProvider = ticketRosterViewModelProvider(member);
      final oldRoster = child.read(rosterProvider.notifier);
      oldRoster.setSearch('입금 02');
      expect(child.read(rosterProvider).requireValue.query.text, '입금 02');
      expect(
        child.read(rosterProvider).requireValue.visible.single.depositorLabel,
        isNotNull,
      );
      final canonical = container.read(ticketRosterStoreProvider);
      var closed = false;
      final retiredEvents = retired.changes.listen(
        (_) {},
        onDone: () => closed = true,
      );
      addTearDown(retiredEvents.cancel);

      navigator.currentState!.pop();
      expect(child.read(rosterProvider).value, isNull);
      oldRoster.setSearch('입금 03');
      expect(child.read(rosterProvider).value, isNull);
      // 퇴장 애니메이션을 진행하거나 다음 프레임을 그리기 전에 거부한다.
      await expectLater(
        retired.confirmDeposit(member, 'demo-application-12'),
        throwsA(
          isA<TicketDepositFailure>().having(
            (failure) => failure.reason,
            'reason',
            TicketDepositFailureReason.denied,
          ),
        ),
      );
      await expectLater(
        retired.load(member),
        throwsA(isA<TicketRosterFailure>()),
      );
      await oldConfirm({'demo-application-09'});
      final immediateRows = await canonical.load(host);
      expect(
        immediateRows
            .where(
              (row) => {
                'demo-application-09',
                'demo-application-12',
              }.contains(row.id),
            )
            .every((row) => row.status == TicketApplicationStatus.pending),
        isTrue,
      );
      if (immediateReentry) {
        // 이전 경로 구독과 퇴장 애니메이션이 남아 있는 같은 프레임에 연다.
        navigator.currentState!.push<void>(
          MaterialPageRoute(builder: (_) => const TicketManagementPreview()),
        );
        await tester.pump();
        final inFlight = ProviderScope.containerOf(
          tester.element(
            find
                .byKey(
                  const ValueKey('ticketActor_demo-host'),
                  skipOffstage: false,
                )
                .last,
          ),
        ).read(ticketPreviewSessionProvider);
        expect(inFlight, isNot(same(first)));
        inFlight.selectActor('demo-host');
        inFlight.accountOwners.assign(host, 'demo-member-b');
        inFlight.accountOwners.assign(host, 'demo-member-a');
      } else {
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('openPreview')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('openPreview')));
      }
      await tester.pumpAndSettle();
      expect(closed, isTrue, reason: '종료된 경로의 명단 핸들 스트림은 닫혀야 한다');
      final second = ProviderScope.containerOf(
        tester.element(
          find.byKey(const ValueKey('ticketActor_demo-host')).last,
        ),
      ).read(ticketPreviewSessionProvider);
      expect(second, isNot(same(first)));
      expect(container.read(ticketRosterStoreProvider), same(canonical));
      await expectLater(
        retired.confirmDeposit(member, 'demo-application-12'),
        throwsA(
          isA<TicketDepositFailure>().having(
            (failure) => failure.reason,
            'reason',
            TicketDepositFailureReason.denied,
          ),
        ),
      );
      second.selectActor('demo-host');
      expect(second.accountOwners.read(host).owner?.id, 'demo-member-a');
      expect(await second.pages.find(second.pageScope), isNotNull);
      final rows = await second.roster.load(host);
      expect(
        rows.singleWhere((row) => row.id == 'demo-application-02').status,
        TicketApplicationStatus.confirmed,
      );
      expect(
        rows.singleWhere((row) => row.id == 'demo-application-12').status,
        TicketApplicationStatus.pending,
      );
      final entry = (await second.roster.loadEntryPreview(host))
          .singleWhere((row) => row.applicationId == 'demo-application-02');
      expect(entry.qrEligible, isTrue);
      expect(entry.remainingCount, 2);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byType(TicketRosterSection),
        300,
        scrollable: find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        ),
      );
      final rendered = tester.widget<TicketApplicantRow>(
        find.byWidgetPredicate(
          (widget) =>
              widget is TicketApplicantRow &&
              widget.applicant.id == 'demo-application-02',
        ),
      );
      expect(rendered.applicant.status, TicketApplicationStatus.confirmed);
      expect(tester.takeException(), isNull);
    });
  }
}
