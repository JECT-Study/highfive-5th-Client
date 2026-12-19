import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/models/live_ticket_page.dart';
import 'package:highfive/features/ticketing/models/ticket_sales_status.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_sales_card.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';

import '../../sales_capture_fixture.dart';

void main() {
  setUpAll(loadSalesCaptureFonts);
  testWidgets('안전 영역이 달라지면 남은 폭에 맞춰 두 버튼 문구를 모두 표시한다', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(466, 678)
      ..padding = const FakeViewPadding(right: 84, bottom: 34);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.appDefault,
          home: Scaffold(
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
                child: TicketSalesCard(
                  uri: Uri.https('example.test', '/t/test'),
                  page: LiveTicketPage(
                    ticketPageId: 1,
                    slug: 'test',
                    status: TicketSalesStatus.open,
                    price: 15000,
                    salesLimit: 60,
                    appliedCount: 10,
                    paidCount: 8,
                    remainingCount: 50,
                    canManage: true,
                    autoClosesAt: DateTime.utc(2030, 10, 12, 10),
                    cancelDeadline: DateTime.utc(2030, 10, 11, 10),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final view = find.byKey(const ValueKey('concertTicket_view'));
    final share = find.byKey(const ValueKey('concertTicket_share'));
    void checkLabels() {
      for (final button in [view, share]) {
        final label = find.descendant(
          of: button,
          matching: find.byType(RichText),
        );
        expect(
          tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
          isFalse,
        );
      }
    }

    checkLabels();
    expect(tester.getTopLeft(view).dy, tester.getTopLeft(share).dy);
    tester.view
      ..physicalSize = const Size(404, 678)
      ..padding = const FakeViewPadding(left: 84, bottom: 34);
    await tester.pumpAndSettle();
    checkLabels();
    expect(
      tester.getBottomLeft(view).dy,
      lessThan(tester.getTopLeft(share).dy),
    );
  });
}
