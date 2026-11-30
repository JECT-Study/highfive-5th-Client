import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/data/repositories/ticket_sales_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/ticket_settings_repository.dart';
import 'package:highfive/features/ticketing/models/ticket_role.dart';
import 'package:highfive/features/ticketing/models/ticket_sales_status.dart';
import 'package:highfive/features/ticketing/models/ticket_schedule.dart';
import 'package:highfive/features/ticketing/models/ticket_settings.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_sales_view_model.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_sales_section.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';

import '../../sales_schedule_fixture.dart';
import '../../settings_fixture.dart';

void main() {
  testWidgets('멈추기 취소는 상태를 유지하고 멈춘 화면도 시각 경계에서 마감된다', (tester) async {
    var now = DateTime.utc(2030, 1, 2, 15);
    final cutoff = now.add(const Duration(minutes: 5));
    final repo = TicketSalesRepository(now: () => now);
    final scope = (
      actor: (
        concertId: ticketPreviewConcertId,
        actorId: ticketPreviewActorId,
        role: TicketRole.organizer,
      ),
      source: SalesScheduleFixture(
        TicketSchedule(
          registrationClosesAt: cutoff,
          performanceStartsAt: cutoff.add(const Duration(hours: 1)),
          performanceEndsAt: cutoff.add(const Duration(hours: 3)),
          refundClosesAt: cutoff,
        ),
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [ticketSalesRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: TicketSalesSection(scope: scope)),
        ),
      ),
    );
    final toggle = find.byKey(const ValueKey('sales_toggle'));
    Future<void> choose({required bool confirm}) async {
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      final buttons = find.descendant(
        of: find.byType(AppDialog),
        matching: find.byType(AppButton),
      );
      await tester.tap(confirm ? buttons.last : buttons.first);
      await tester.pumpAndSettle();
    }

    await choose(confirm: false);
    expect(find.byKey(const ValueKey(TicketSalesStatus.open)), findsOneWidget);
    await choose(confirm: true);
    expect(
      find.byKey(const ValueKey(TicketSalesStatus.paused)),
      findsOneWidget,
    );
    now = cutoff;
    // 예약한 마감 타이머의 경계를 넘긴다. 비동기 완료를 기다리는 임의 지연이 아니다.
    await tester.pump(const Duration(minutes: 5));
    await tester.pump();
    expect(
      find.byKey(const ValueKey(TicketSalesStatus.closed)),
      findsOneWidget,
    );
    expect(toggle, findsNothing);
  });

  testWidgets('마감 버튼 down 뒤 actor가 바뀌면 repaint 전 up도 확인창을 열지 않는다', (
    tester,
  ) async {
    const host = (
      concertId: ticketPreviewConcertId,
      actorId: ticketPreviewActorId,
      role: TicketRole.organizer,
    );
    final actor = ValueNotifier<TicketPageScope>(host);
    addTearDown(actor.dispose);
    final now = DateTime(2026, 11, 28);
    final source = TicketSettingsRepository(
      role: host.role,
      concert: TicketSettingsConcert.demo,
      actorId: host.actorId,
      now: () => now,
      currentScope: () => actor.value,
    );
    final saved = source.save(validTicketSettings());
    final repository = TicketSalesRepository(now: () => now);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ticketSalesRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: TicketSalesSection(scope: (actor: host, source: source)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('sales_close'))),
    );
    actor.value = (
      concertId: host.concertId,
      actorId: 'demo-member-a',
      role: TicketRole.member,
    );
    // down → 전환 → up 사이에는 pump하지 않는다.
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.byType(AppDialog), findsNothing);
    expect(repository.read(host, saved.schedule), TicketSalesStatus.open);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final control in ['sales_toggle', 'sales_close']) {
    testWidgets('열린 판매 확인창도 자동 마감 시 함께 닫힌다 $control', (tester) async {
      var now = DateTime.utc(2030, 1, 2, 15);
      final cutoff = now.add(const Duration(minutes: 5));
      final scope = (
        actor: (
          concertId: ticketPreviewConcertId,
          actorId: ticketPreviewActorId,
          role: TicketRole.organizer,
        ),
        source: SalesScheduleFixture(
          TicketSchedule(
            registrationClosesAt: cutoff,
            performanceStartsAt: cutoff,
            performanceEndsAt: cutoff.add(const Duration(hours: 2)),
            refundClosesAt: cutoff,
          ),
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ticketSalesRepositoryProvider.overrideWithValue(
              TicketSalesRepository(now: () => now),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(body: TicketSalesSection(scope: scope)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey(control)));
      await tester.pumpAndSettle();
      expect(find.byType(AppDialog), findsOneWidget);

      now = cutoff;
      await tester.pump(const Duration(minutes: 5));
      await tester.pumpAndSettle();
      expect(find.byType(AppDialog), findsNothing);
      expect(
        find.byKey(const ValueKey(TicketSalesStatus.closed)),
        findsOneWidget,
      );
      expect(find.byType(Scaffold), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
