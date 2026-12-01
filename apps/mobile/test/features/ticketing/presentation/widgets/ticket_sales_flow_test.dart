import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/data/repositories/ticket_sales_repository.dart';
import 'package:highfive/features/ticketing/models/ticket_role.dart';
import 'package:highfive/features/ticketing/models/ticket_sales_status.dart';
import 'package:highfive/features/ticketing/models/ticket_schedule.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_sales_view_model.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_sales_section.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';

import '../../sales_capture_fixture.dart';
import '../../sales_schedule_fixture.dart';

void main() {
  setUpAll(loadSalesCaptureFonts);

  for (final width in [320.0, 390.0]) {
    testWidgets('일시중지·재개·수동 마감과 비변경 다시 만들기 확인창 $width', (tester) async {
      final now = DateTime.utc(2030, 5, 1);
      final cutoff = now.add(const Duration(days: 1));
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
      final repository = TicketSalesRepository(now: () => now);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 680);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ticketSalesRepositoryProvider.overrideWithValue(repository),
          ],
          child: RepaintBoundary(
            key: salesCaptureKey,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light,
              home: Scaffold(
                body: SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSpacing.x5),
                    child: TicketSalesSection(scope: scope),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> press(String key) async {
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
      }

      Future<void> confirm({bool accept = true}) async {
        final buttons = find.descendant(
          of: find.byType(AppDialog),
          matching: find.byType(AppButton),
        );
        await tester.tap(accept ? buttons.last : buttons.first);
        await tester.pumpAndSettle();
      }

      await captureSalesWidget(tester, 'open-${width.toInt()}');
      await press('sales_toggle');
      await captureSalesWidget(tester, 'paused-dialog-${width.toInt()}');
      await confirm();
      expect(
        find.byKey(const ValueKey(TicketSalesStatus.paused)),
        findsOneWidget,
      );
      await captureSalesWidget(tester, 'paused-${width.toInt()}');
      await press('sales_toggle');
      expect(
        find.byKey(const ValueKey(TicketSalesStatus.open)),
        findsOneWidget,
      );
      await press('sales_close');
      await confirm(accept: false);
      expect(
        repository.read(scope.actor, scope.source.readSchedule()),
        TicketSalesStatus.open,
      );
      await press('sales_close');
      await captureSalesWidget(tester, 'closed-dialog-${width.toInt()}');
      await confirm();
      expect(
        find.byKey(const ValueKey(TicketSalesStatus.closed)),
        findsOneWidget,
      );
      await captureSalesWidget(tester, 'closed-${width.toInt()}');
      await press('sales_recreate_preview');
      await captureSalesWidget(tester, 'recreate-dialog-${width.toInt()}');
      await confirm();
      expect(
        repository.read(scope.actor, scope.source.readSchedule()),
        TicketSalesStatus.closed,
      );
      expect(find.byKey(const ValueKey('sales_toggle')), findsNothing);
      expect(find.byKey(const ValueKey('sales_close')), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
