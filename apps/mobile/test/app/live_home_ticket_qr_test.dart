import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/live_home_ticket_qr.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/ticketing/data/repositories/live_ticket_page_repository.dart';
import 'package:highfive/features/ticketing/models/live_ticket_page.dart';
import 'package:highfive/features/ticketing/models/ticket_sales_status.dart';
import 'package:highfive/features/ticketing/presentation/providers/live_ticket_page_providers.dart';
import 'package:highfive/features/ticketing/presentation/view_models/live_ticket_page_view_model.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_application_link.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_bottom_sheet.dart';
import 'package:highfive/shared/widgets/error_view.dart';
import 'package:highfive/shared/widgets/loading_view.dart';

LiveTicketPage _page({
  String slug = 'test-qr',
  int id = 7,
  TicketSalesStatus status = TicketSalesStatus.open,
}) => LiveTicketPage(
  ticketPageId: id,
  slug: slug,
  status: status,
  price: null,
  salesLimit: 30,
  appliedCount: 2,
  paidCount: 1,
  remainingCount: 28,
  canManage: false,
  autoClosesAt: DateTime.utc(2099),
  cancelDeadline: DateTime.utc(2099),
  concertTitle: 'test concert',
);

class _Tickets extends Fake implements LiveTicketPageRepository {
  final calls = <int>[];
  Future<LiveTicketPage?> Function() load = () async => _page();

  @override
  Future<LiveTicketPage?> fetch(int concertId) {
    calls.add(concertId);
    return load();
  }
}

final _provider = liveTicketPageProvider(15);
final _panel = find.byType(TicketApplicationLinkPanel);
final _open = find.byKey(const ValueKey('open'));

void main() {
  late _Tickets tickets;
  late ProviderContainer scope;
  Object? session;
  Future<void> start(WidgetTester tester) async {
    tickets = _Tickets();
    session = Object();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          liveTicketSessionProvider.overrideWith((_) => session),
          liveTicketPageRepositoryProvider.overrideWithValue(tickets),
        ],
        child: MaterialApp(
          theme: AppTheme.appDefault,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                key: const ValueKey('open'),
                onPressed: () => showLiveHomeTicketQr(
                  context,
                  concertId: 15,
                  title: 'updated title',
                  applicationUriFor: (slug) => AppRoutes.ticketApplicationUri(
                    'ticket.example.test',
                    slug,
                  ),
                ),
                child: const Icon(Icons.qr_code),
              ),
            ),
          ),
        ),
      ),
    );
    scope = ProviderScope.containerOf(tester.element(_open));
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
  }

  testWidgets('이전 조회가 남아 있어도 열 때 새 주소를 받고 개설 당시 제목을 쓴다', (tester) async {
    await start(tester);
    final held = scope.listen(_provider, (_, _) {});
    addTearDown(held.close);
    await tester.pump();
    expect(held.read().requireValue?.slug, 'test-qr');
    final pending = Completer<LiveTicketPage?>();
    tickets.load = () => pending.future;
    await tester.tap(_open);
    await tester.pump();
    expect(_panel, findsNothing);
    expect(find.byType(LoadingView), findsOneWidget);
    pending.complete(_page(slug: 'updated'));
    await tester.pumpAndSettle();
    expect(tickets.calls, [15, 15]);
    final panel = tester.widget<TicketApplicationLinkPanel>(_panel);
    expect(panel.created, isFalse);
    expect(panel.uri, Uri.https('ticket.example.test', '/t/updated'));
    expect(panel.concertTitle, panel.page.concertTitle);
    panel.onClose();
    await tester.pumpAndSettle();
    expect(find.byType(AppBottomSheet), findsNothing);
  });

  testWidgets('통신 실패 후 재시도는 조회만 다시 한다', (tester) async {
    await start(tester);
    tickets.load = () async => throw const NetworkException();
    await tester.tap(_open);
    await tester.pumpAndSettle();
    expect(_panel, findsNothing);
    tickets.load = () async => _page();
    await tester.tap(find.byKey(const ValueKey('homeTicketQr_retry')));
    await tester.pumpAndSettle();
    expect(tickets.calls, [15, 15]);
    expect(_panel, findsOneWidget);
  });

  for (final (reason, replacement) in [
    ('재개설', _page(id: 8)),
    ('주소 변경', _page(slug: 'replaced')),
    ('판매 중지', _page(status: TicketSalesStatus.paused)),
    ('판매 마감', _page(status: TicketSalesStatus.closed)),
    ('미개설', null),
  ]) {
    testWidgets('열린 신청 QR은 $reason 갱신 후 남지 않는다', (tester) async {
      await start(tester);
      await tester.tap(_open);
      await tester.pumpAndSettle();
      expect(_panel, findsOneWidget);
      final pending = Completer<LiveTicketPage?>();
      tickets.load = () => pending.future;
      scope.invalidate(_provider);
      await tester.pump();
      expect(_panel, findsNothing);
      pending.complete(replacement);
      await tester.pumpAndSettle();
      expect(_panel, findsNothing);
      expect(find.byType(AppBottomSheet), findsNothing);
    });
  }

  testWidgets('앱 복귀 시 접근이 거부되면 발급된 QR을 숨긴다', (tester) async {
    await start(tester);
    await tester.tap(_open);
    await tester.pumpAndSettle();
    expect(_panel, findsOneWidget);
    tickets.load = () async => throw const ApiException(statusCode: 403);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(tickets.calls, [15, 15]);
    expect(_panel, findsNothing);
  });

  testWidgets('열기 전에 판매가 종료되었거나 링크가 잘못되면 QR을 표시하지 않는다', (tester) async {
    await start(tester);
    for (final page in [
      _page(status: TicketSalesStatus.closed),
      _page(slug: '../other'),
    ]) {
      tickets.load = () async => page;
      await tester.tap(_open);
      await tester.pumpAndSettle();
      expect(_panel, findsNothing);
      expect(find.byType(ErrorView), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('조회 도중 계정이 변경되면 이전 계정의 늦은 응답을 보여 주지 않는다', (tester) async {
    await start(tester);
    final pending = Completer<LiveTicketPage?>();
    tickets.load = () => pending.future;
    await tester.tap(_open);
    await tester.pump();
    expect(tickets.calls, [15]);
    session = Object();
    scope.invalidate(liveTicketSessionProvider);
    await tester.pump();
    pending.complete(_page());
    await tester.pumpAndSettle();
    expect(_panel, findsNothing);
    expect(find.byType(AppBottomSheet), findsNothing);
  });

  testWidgets('로그아웃 뒤 열린 시트를 닫고 새 요청을 보내지 않는다', (tester) async {
    await start(tester);
    await tester.tap(_open);
    await tester.pumpAndSettle();
    expect(_panel, findsOneWidget);
    session = null;
    scope.invalidate(liveTicketSessionProvider);
    await tester.pumpAndSettle();
    expect(find.byType(AppBottomSheet), findsNothing);
    await tester.tap(_open);
    await tester.pumpAndSettle();
    expect(tickets.calls, [15]);
    expect(_panel, findsNothing);
  });
}
