import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/models/live_ticket_page.dart';
import 'package:highfive/features/ticketing/models/ticket_sales_status.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_sales_card.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_sales_menu.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_bottom_sheet.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';

import '../../sales_capture_fixture.dart';

LiveTicketPage _page(TicketSalesStatus status) => LiveTicketPage(
  ticketPageId: 1,
  slug: 'test',
  status: status,
  price: 15000,
  salesLimit: 60,
  appliedCount: 10,
  paidCount: 8,
  remainingCount: 50,
  canManage: true,
  autoClosesAt: DateTime.utc(2030, 10, 12, 10),
  cancelDeadline: DateTime.utc(2030, 10, 11, 10),
);

Future<void> _pump(
  WidgetTester tester, {
  required double width,
  double scale = 1,
  double height = 812,
  TicketSalesStatus status = TicketSalesStatus.open,
  ValueChanged<TicketSalesAction>? onSelected,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);
  addTearDown(tester.view.reset);
  final page = _page(status);
  await tester.pumpWidget(
    ProviderScope(
      child: RepaintBoundary(
        key: salesCaptureKey,
        child: MaterialApp(
          theme: AppTheme.concertDark,
          debugShowCheckedModeBanner: false,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
              padding: const EdgeInsets.only(bottom: 48),
            ),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.x5),
              child: Builder(
                builder: (context) => TicketSalesCard(
                  page: page,
                  uri: Uri.https('example.test', '/t/test'),
                  onManage: status == TicketSalesStatus.closed
                      ? null
                      : () async {
                          final value = await showTicketSalesMenu(
                            context,
                            page,
                          );
                          if (value != null) onSelected?.call(value);
                        },
                  onRecreate: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadSalesCaptureFonts);
  for (final (width, scale, stacked) in [
    (320.0, 1.0, true),
    (360.0, 1.0, false),
    (375.0, 1.0, false),
    (390.0, 1.0, false),
    (375.0, 1.4, true),
    (320.0, 2.0, true),
  ]) {
    testWidgets('판매 카드 너비 $width, 글자 배율 $scale에서 두 동작을 잘림 없이 배치한다', (
      tester,
    ) async {
      await _pump(tester, width: width, scale: scale);
      final view = find.byKey(const ValueKey('concertTicket_view'));
      final action = find.byKey(const ValueKey('concertTicket_share'));
      final manage = find.byKey(const ValueKey('liveTicketSales_manage'));
      for (final button in [view, action, manage]) {
        final label = find.descendant(
          of: button,
          matching: find.byType(RichText),
        );
        expect(
          tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
          isFalse,
        );
        expect(
          tester.getSize(label).height,
          lessThanOrEqualTo(tester.getSize(button).height),
        );
      }
      final left = tester.getRect(view);
      final right = tester.getRect(action);
      expect(left.width, closeTo(right.width, 0.1));
      if (stacked) {
        expect(left.bottom, lessThan(right.top));
      } else {
        expect(left.top, right.top);
        expect(left.right, lessThan(right.left));
      }
      await captureSalesWidget(tester, 'sales-${width.toInt()}-$scale');
    });
  }

  for (final action in [
    TicketSalesAction.pause,
    TicketSalesAction.close,
    null,
  ]) {
    testWidgets('${action?.name ?? 'recreate'} 확인 창을 글자 2배에서도 읽고 취소할 수 있다', (
      tester,
    ) async {
      await _pump(
        tester,
        width: 320,
        height: 568,
        scale: 2,
        status: action == null
            ? TicketSalesStatus.closed
            : TicketSalesStatus.open,
      );
      final context = tester.element(find.byType(TicketSalesCard));
      final result = action == null
          ? confirmRecreate(context, _page(TicketSalesStatus.closed))
          : confirmSalesChange(context, action);
      await tester.pumpAndSettle();
      final buttons = find.descendant(
        of: find.byType(AppDialog),
        matching: find.byType(AppButton),
      );
      await captureSalesWidget(
        tester,
        'sales-dialog-${action?.name ?? 'recreate'}',
      );
      for (final button in [buttons.first, buttons.last]) {
        final label = find.descendant(
          of: button,
          matching: find.byType(RichText),
        );
        expect(
          tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
          isFalse,
        );
      }
      await tester.tap(buttons.first);
      await tester.pumpAndSettle();
      expect(await result, isFalse);
    });
  }

  for (final (status, action) in [
    (TicketSalesStatus.open, TicketSalesAction.pause),
    (TicketSalesStatus.paused, TicketSalesAction.resume),
  ]) {
    testWidgets('판매 메뉴는 $status 상태에서 하단 안전 영역을 피하고 선택한 명령을 반환한다', (
      tester,
    ) async {
      TicketSalesAction? result;
      await _pump(
        tester,
        width: 375,
        status: status,
        onSelected: (value) => result = value,
      );
      await tester.tap(find.byKey(const ValueKey('liveTicketSales_manage')));
      await tester.pumpAndSettle();
      final dismiss = find.descendant(
        of: find.byType(AppBottomSheet),
        matching: find.byType(AppButton),
      );
      expect(tester.getBottomLeft(dismiss).dy, lessThanOrEqualTo(812 - 48));
      await captureSalesWidget(tester, 'sales-menu-${status.name}');
      await tester.tap(find.byKey(ValueKey('liveTicketSales_${action.name}')));
      await tester.pumpAndSettle();
      expect(result, action);
      expect(find.byType(AppBottomSheet), findsNothing);
    });
  }
}
