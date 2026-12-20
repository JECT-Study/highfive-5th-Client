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

class _PopupCounter extends NavigatorObserver {
  int pushed = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute) pushed++;
  }
}

final _provider = liveTicketPageProvider(15);
final _panel = find.byType(TicketApplicationLinkPanel);
final _open = find.byKey(const ValueKey('open'));

void main() {
  late _Tickets tickets;
  late ProviderContainer scope;
  late _PopupCounter popups;
  Object? session;
  Future<void> start(
    WidgetTester tester, {
    Size? size,
    VoidCallback? onNav,
  }) async {
    if (size != null) {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size;
      addTearDown(tester.view.reset);
    }
    tickets = _Tickets();
    popups = _PopupCounter();
    session = Object();
    Widget button() => Builder(
      builder: (context) => TextButton(
        key: const ValueKey('open'),
        onPressed: () => showLiveHomeTicketQr(
          context,
          concertId: 15,
          title: 'updated title',
          applicationUriFor: (slug) =>
              AppRoutes.ticketApplicationUri('ticket.example.test', slug),
        ),
        child: const Icon(Icons.qr_code),
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          liveTicketSessionProvider.overrideWith((_) => session),
          liveTicketPageRepositoryProvider.overrideWithValue(tickets),
        ],
        child: MaterialApp(
          navigatorObservers: [popups],
          theme: AppTheme.appDefault,
          // onNav가 있으면 실제 홈처럼 하단 탭 위쪽에 중첩 Navigator를 둔다.
          home: onNav == null
              ? Scaffold(body: button())
              : Scaffold(
                  body: Navigator(
                    onGenerateRoute: (_) => MaterialPageRoute<void>(
                      builder: (_) => Scaffold(body: button()),
                    ),
                  ),
                  bottomNavigationBar: SizedBox(
                    height: 80,
                    child: TextButton(
                      key: const ValueKey('nav'),
                      onPressed: onNav,
                      child: const Icon(Icons.home),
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
    await tester.binding.handlePopRoute();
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

  for (final size in const [Size(382, 678), Size(382, 420)]) {
    group('중첩 홈 ${size.height.toInt()}', () {
      var navTaps = 0;
      final sheet = find.byType(AppBottomSheet);
      Future<void> open(WidgetTester tester) async {
        navTaps = 0;
        await start(tester, size: size, onNav: () => navTaps++);
        await tester.tap(_open);
        await tester.pumpAndSettle();
        expect(_panel, findsOneWidget);
      }

      testWidgets('루트에 열려 하단 탭을 덮고 위쪽 홈이 보인다', (tester) async {
        await open(tester);
        final element = tester.element(sheet);
        expect(
          identical(
            Navigator.of(element),
            Navigator.of(element, rootNavigator: true),
          ),
          isTrue,
        );
        final rect = tester.getRect(sheet);
        expect(rect.bottom, size.height);
        expect(rect.width, size.width);
        expect(rect.height, lessThanOrEqualTo(size.height * 700 / 812 + 0.01));
        expect(
          rect.top,
          greaterThanOrEqualTo(size.height * (1 - 700 / 812) - 0.01),
        );
        await tester.tap(
          find.byKey(const ValueKey('nav')),
          warnIfMissed: false,
        );
        await tester.pump();
        expect(navTaps, 0);
      });

      testWidgets('손잡이는 고정하고 내용만 스크롤해 끝까지 닿는다', (tester) async {
        await open(tester);
        final handle = find
            .descendant(of: sheet, matching: find.byType(Container))
            .first;
        final before = tester.getRect(handle);
        final share = find.byKey(const ValueKey('ticketLink_shareImage'));
        await tester.ensureVisible(share);
        await tester.pumpAndSettle();
        expect(before.top, greaterThanOrEqualTo(tester.getRect(sheet).top));
        expect(tester.getRect(handle), before);
        final rect = tester.getRect(sheet);
        expect(tester.getRect(share).bottom, lessThanOrEqualTo(rect.bottom));
        expect(tester.getRect(share).top, greaterThanOrEqualTo(before.bottom));
        expect(tester.takeException(), isNull);
      });

      testWidgets('바깥 누르기, 뒤로 가기, 아래로 끌기로 시트만 닫힌다', (tester) async {
        await open(tester);
        await tester.tapAt(Offset(size.width / 2, 20));
        await tester.pumpAndSettle();
        expect(sheet, findsNothing);
        expect(_open, findsOneWidget);

        await tester.tap(_open);
        await tester.pumpAndSettle();
        expect(_panel, findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(sheet, findsNothing);
        expect(_open, findsOneWidget);

        await tester.tap(_open);
        await tester.pumpAndSettle();
        final top = tester.getRect(sheet).topCenter;
        await tester.dragFrom(
          top + const Offset(0, 10),
          Offset(0, size.height),
        );
        await tester.pumpAndSettle();
        expect(sheet, findsNothing);
        expect(_open, findsOneWidget);
        expect(navTaps, 0);
      });

      testWidgets('회전하면 열린 시트 높이를 새 화면 높이로 다시 맞춘다', (tester) async {
        await open(tester);
        tester.view.physicalSize = Size(size.height, size.width);
        await tester.pumpAndSettle();
        final rect = tester.getRect(sheet);
        expect(rect.bottom, size.width);
        expect(rect.height, lessThanOrEqualTo(size.width * 700 / 812 + 0.01));
        expect(tester.takeException(), isNull);
      });

      testWidgets('첫 프레임 전 같은 콜백을 두 번 불러도 시트와 요청은 하나다', (tester) async {
        navTaps = 0;
        await start(tester, size: size, onNav: () => navTaps++);
        final press = tester.widget<TextButton>(_open).onPressed!;
        press();
        press();
        await tester.pumpAndSettle();
        expect(popups.pushed, 1);
        expect(sheet, findsOneWidget);
        expect(tickets.calls, [15]);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(sheet, findsNothing);
        await tester.tap(_open);
        await tester.pumpAndSettle();
        expect(popups.pushed, 2);
        expect(sheet, findsOneWidget);
      });

      testWidgets('로그아웃하면 루트 시트가 닫히고 하단 탭이 다시 눌린다', (tester) async {
        await open(tester);
        session = null;
        scope.invalidate(liveTicketSessionProvider);
        await tester.pumpAndSettle();
        expect(sheet, findsNothing);
        await tester.tap(find.byKey(const ValueKey('nav')));
        expect(navTaps, 1);
      });
    });
  }

  testWidgets('상단 안전 영역 44가 있는 375x812에서도 높이 700, 위쪽 112를 지킨다', (tester) async {
    const size = Size(375, 812);
    const inset = FakeViewPadding(top: 44);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size
      ..viewPadding = inset
      ..padding = inset;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.appDefault,
        home: const Scaffold(body: SizedBox.shrink()),
      ),
    );
    unawaited(
      showAppBottomSheet<void>(
        tester.element(find.byType(Scaffold)),
        useRootNavigator: true,
        maxHeightFactor: 700 / 812,
        builder: (_) => const SizedBox(height: 2000),
      ),
    );
    await tester.pumpAndSettle();
    final rect = tester.getRect(find.byType(AppBottomSheet));
    expect(rect.height, 700);
    expect(rect.top, 112);
    expect(rect.bottom, size.height);
    final handle = find
        .descendant(
          of: find.byType(AppBottomSheet),
          matching: find.byType(Container),
        )
        .first;
    expect(tester.getRect(handle).top, greaterThanOrEqualTo(rect.top));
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
