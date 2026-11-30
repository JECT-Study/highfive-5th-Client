import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/models/ticket_refund_detail.dart';
import 'package:highfive/features/ticketing/models/ticket_roster_filter.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_preview_session_provider.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_settings_providers.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_refund_view_model.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_roster_view_model.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_management_preview.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_roster_section.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_applicant_row.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_team_totals_section.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';

import '../../roster_fixture.dart';
import '../../privacy_capture_fixture.dart';

Future<void> _reveal(
  WidgetTester tester,
  Finder target, {
  double delta = 250,
}) async {
  await tester.scrollUntilVisible(
    target,
    delta,
    scrollable: find
        .byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        )
        .first,
  );
  await tester.pumpAndSettle();
  await Scrollable.ensureVisible(tester.element(target), alignment: 0);
  await tester.pumpAndSettle();
  expect(target.hitTestable(), findsOneWidget);
}

Future<void> _close(WidgetTester tester) async {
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
  setUpAll(loadPrivacyFonts);
  for (final width in [320, 390]) {
    testWidgets('실제 방문에서 $width 폭 환불 열람·해제·종료·이탈을 반영한다', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width.toDouble(), 932);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      var now = DateTime(2026, 11, 28);
      await tester.pumpWidget(
        RepaintBoundary(
          key: privacySurfaceKey,
          child: ProviderScope(
            overrides: [
              ticketSettingsClockProvider.overrideWithValue(() => now),
            ],
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light,
              home: Scaffold(
                body: Builder(
                  builder: (context) => Center(
                    child: TextButton(
                      key: const ValueKey('ticketPrivacy_launch'),
                      onPressed: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => const TicketManagementPreview(),
                        ),
                      ),
                      child: const Text('합성 티켓 미리보기 열기'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ticketPrivacy_launch')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ticketActor_demo-host')));
      await tester.pumpAndSettle();
      final visit = ProviderScope.containerOf(
        tester.element(find.byKey(const ValueKey('ticketAccess_body'))),
      );
      final session = visit.read(ticketPreviewSessionProvider);
      session.settings.save(
        rosterSettingsDraft().copyWith(
          performanceStartsAt: DateTime(2027, 2, 3, 19),
          performanceEndsAt: DateTime(2027, 2, 3, 21),
          registrationClosesAt: DateTime(2027, 2, 3, 18),
          refundClosesAt: DateTime(2027, 2, 3, 17),
        ),
      );
      await session.pages.create(session.pageScope);
      session.accountOwners.assign(session.scope, session.actorId);
      await tester.pumpAndSettle();
      final scope = session.scope;
      final actor = ProviderScope.containerOf(
        tester.element(find.byType(TicketRosterSection)),
      );
      final provider = ticketRefundViewModelProvider(scope);
      final rosterVM = actor.read(
        ticketRosterViewModelProvider(scope).notifier,
      );
      rosterVM.setFilter(TicketRosterFilter.cancelled);
      await tester.pumpAndSettle();
      final open = find.byKey(
        const ValueKey('ticketRefund_open_demo-application-06'),
      );
      await _reveal(tester, open);
      await Scrollable.ensureVisible(
        tester.element(
          find.byWidgetPredicate(
            (widget) =>
                widget is TicketApplicantRow &&
                widget.applicant.id == 'demo-application-06',
          ),
        ),
        alignment: 0,
      );
      await tester.pumpAndSettle();
      expect(open.hitTestable(), findsOneWidget);
      expect(find.byKey(const ValueKey('ticketRefund_detail')), findsNothing);
      await capturePrivacyFrame(tester, 'owner-list', width);
      await tester.tap(open);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ticketRefund_detail')), findsOneWidget);
      final old = actor.read(provider);
      expect(old?.placeholder, TicketRefundPlaceholder.opaque);
      await capturePrivacyFrame(tester, 'detail', width);
      await _close(tester);
      expect(old?.placeholder, isNull);
      await capturePrivacyFrame(tester, 'dismissed', width);
      await tester.tap(open);
      await tester.pumpAndSettle();
      session.accountOwners.assign(scope, 'demo-member-b');
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('ticketRefund_unavailable')),
        findsOneWidget,
      );
      await capturePrivacyFrame(tester, 'revoked-detail', width);
      await _close(tester);
      expect(open, findsNothing);
      await capturePrivacyFrame(tester, 'nonowner-list', width);
      session.accountOwners.assign(scope, scope.actorId);
      await tester.pumpAndSettle();
      rosterVM.setFilter(TicketRosterFilter.cancelled);
      await tester.pumpAndSettle();
      await _reveal(tester, open);
      await Scrollable.ensureVisible(
        tester.element(
          find.byWidgetPredicate(
            (widget) =>
                widget is TicketApplicantRow &&
                widget.applicant.id == 'demo-application-06',
          ),
        ),
        alignment: 0,
      );
      await tester.pumpAndSettle();
      expect(open.hitTestable(), findsOneWidget);
      await tester.tap(open);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ticketRefund_detail')), findsOneWidget);
      final retained = await session.roster.load(scope);
      final forbidden = retained
          .expand(
            (row) => [row.maskedLabel, row.phoneSuffix, row.depositorLabel],
          )
          .whereType<String>()
          .where((value) => value.isNotEmpty)
          .toSet();
      final end = session.operationalSchedule.performanceEndsAt;
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      now = end;
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
      expect(retained.every((row) => !row.isReadable), isTrue);
      for (final value in [...forbidden, 'fixture:refund:void']) {
        expect(find.textContaining(value), findsNothing);
      }
      await capturePrivacyFrame(tester, 'expiry-observed', width);
      expect(
        find.byKey(const ValueKey('ticketRefund_unavailable')),
        findsOneWidget,
      );
      await capturePrivacyFrame(tester, 'expired-detail', width);
      await _close(tester);
      expect(find.byType(TicketApplicantRow), findsNothing);
      expect(
        find.byKey(const ValueKey('ticketRoster_expired')),
        findsOneWidget,
      );
      final totals = find.byType(TicketTeamTotalsSection);
      await Scrollable.ensureVisible(tester.element(totals), alignment: 0);
      await tester.pumpAndSettle();
      final bounds = tester.getRect(totals);
      expect(bounds.top, greaterThanOrEqualTo(0));
      expect(bounds.bottom, lessThanOrEqualTo(932));
      expect(
        tester.widget<TicketTeamTotalsSection>(totals).totals.amount,
        105000,
      );
      await capturePrivacyFrame(tester, 'expired-list', width);
      await tester.tap(find.byKey(const ValueKey('ticketActor_demo-guest')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ticketAccess_denied')), findsOneWidget);
      expect(find.byType(TicketApplicantRow), findsNothing);
      await capturePrivacyFrame(tester, 'role-loss', width);
      Navigator.of(tester.element(find.byType(TicketManagementPreview))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(TicketRosterSection), findsNothing);
      expect(
        find.byKey(const ValueKey('ticketPrivacy_launch')),
        findsOneWidget,
      );
      await capturePrivacyFrame(tester, 'route-closed', width);
      await tester.tap(find.byKey(const ValueKey('ticketPrivacy_launch')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ticketActor_demo-host')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('ticketRoster_expired')),
        findsOneWidget,
      );
      expect(find.byType(TicketApplicantRow), findsNothing);
      final expired = find.byKey(const ValueKey('ticketRoster_expired'));
      await Scrollable.ensureVisible(tester.element(expired), alignment: 1);
      await tester.pumpAndSettle();
      expect(tester.getRect(expired).bottom, lessThanOrEqualTo(932));
      await capturePrivacyFrame(tester, 'expired-reentry', width);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
