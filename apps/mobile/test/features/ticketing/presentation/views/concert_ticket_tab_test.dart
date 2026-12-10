import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/entry/data/repositories/live_entry_repository.dart';
import 'package:highfive/features/entry/data/services/live_entry_service.dart';
import 'package:highfive/features/entry/presentation/providers/live_entry_providers.dart';
import 'package:highfive/features/entry/presentation/widgets/ended_entry_summary.dart';
import 'package:highfive/features/ticketing/data/repositories/booking_management_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/live_ticket_page_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/live_ticket_sales_repository.dart';
import 'package:highfive/features/ticketing/data/services/booking_management_service.dart';
import 'package:highfive/features/ticketing/data/services/live_ticket_page_service.dart';
import 'package:highfive/features/ticketing/data/services/live_ticket_sales_service.dart';
import 'package:highfive/features/ticketing/models/live_ticket_page.dart';
import 'package:highfive/features/ticketing/presentation/providers/booking_management_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/live_ticket_page_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/live_ticket_sales_providers.dart';
import 'package:highfive/features/ticketing/presentation/views/concert_ticket_tab.dart';
import 'package:highfive/features/ticketing/presentation/widgets/concert_ticket_create_form.dart';
import 'package:highfive/features/ticketing/presentation/widgets/live_ticket_sales_controls.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';

import '../../../../helpers/concert_http_adapter.dart';
import '../../../../support/capture.dart';

final _draft = LiveTicketPageDraft(
  price: null,
  salesLimit: 30,
  bankName: '테스트 은행',
  accountNumber: '000-000',
  accountHolder: '테스트',
  contactLink: 'https://example.test/contact',
  policyConfirmed: true,
);

Map<String, Object?> _page() => {
  'ticketPageId': 9,
  'slug': 'show',
  'status': 'SELLING',
  'price': null,
  'free': true,
  'salesLimit': 30,
  'remainingCount': 25,
  'appliedCount': 5,
  'paidCount': 3,
  'autoClosesAt': '2030-02-17T18:00:00',
  'cancelDeadline': '2030-02-16T17:00:00',
  'accountOwner': null,
  'canManage': true,
  'contact': {'phone': null, 'link': 'https://example.test/contact'},
  'account': {
    'bankName': '테스트',
    'accountNumber': '000-000',
    'accountHolder': '테스트',
  },
  'concert': {
    'title': '테스트 공연',
    'genres': [],
    'teams': [],
    'performDate': '2030-02-17',
    'startTime': '18:00:00',
  },
};

class _Harness {
  _Harness(this.adapter) {
    final dio = Dio(BaseOptions(baseUrl: 'https://example.test'))
      ..httpClientAdapter = adapter;
    addTearDown(() => dio.close(force: true));
    container = ProviderContainer(
      overrides: [
        liveEntryRepositoryProvider.overrideWithValue(
          LiveEntryRepository(LiveEntryService(dio)),
        ),
        liveTicketSalesRepositoryProvider.overrideWithValue(
          LiveTicketSalesRepository(LiveTicketSalesService(dio)),
        ),
        bookingManagementRepositoryProvider.overrideWithValue(
          BookingManagementRepository(BookingManagementService(dio)),
        ),
        liveTicketPageRepositoryProvider.overrideWithValue(
          RemoteLiveTicketPageRepository(LiveTicketPageService(dio)),
        ),
      ],
    );
    addTearDown(container.dispose);
  }

  final ConcertHttpAdapter adapter;
  late final ProviderContainer container;

  Future<void> render(
    WidgetTester tester, {
    bool host = true,
    bool ended = false,
    String? date = '2030-02-17',
  }) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: capturable(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.appDefault,
            home: Scaffold(
              body: SingleChildScrollView(
                child: ConcertTicketTab(
                  concertId: 7,
                  isHostLeader: host,
                  endedEntrySummary: ended
                      ? const EndedEntrySummary(concertId: 7)
                      : null,
                  onOpenEntry: ended ? () async {} : null,
                  performDate: date,
                  startTime: '18:00:00',
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }
}

void main() {
  final start = find.byKey(const ValueKey('concertTicket_start'));
  final retry = find.byKey(const ValueKey('concertTicket_retry'));
  final published = find.byKey(const ValueKey('concertTicket_published'));
  final form = find.byType(ConcertTicketCreateForm);
  ResponseBody missing() =>
      concertResponse(null, status: 404, code: 'TICKET_001');

  testWidgets('종료 공연은 서버가 집계한 수량과 금액, 입장만 조회하고 관리 명령을 닫는다', (tester) async {
    final amount = {
      'amount': 45000,
      'canceledAmount': 0,
      'canceledQuantity': 0,
    };
    final h = _Harness(
      ConcertHttpAdapter(
        (request) => switch (request.path.split('/').last) {
          'ticket-page' => concertResponse(_page()),
          'summary' => concertResponse({
            'total': amount,
            'bands': [
              {'bandId': 7, 'bandName': '합주 팀', 'amount': amount},
            ],
            'none': {...amount, 'amount': 0},
          }),
          'status' => concertResponse({
            'confirmedCount': 3,
            'enteredCount': 2,
            'salesLimit': 30,
            'overLimit': false,
          }),
          _ => throw StateError('예상하지 않은 요청'),
        },
      ),
    );
    await h.render(tester, ended: true);
    expect(find.byKey(const ValueKey('concertTicket_ended')), findsOneWidget);
    expect(find.textContaining('신청 5장'), findsOneWidget);
    final summary = find.byKey(const ValueKey('live_booking_summary'));
    expect(
      find.descendant(of: summary, matching: find.text('합주 팀')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: summary, matching: find.text('45,000원')),
      findsOneWidget,
    );
    expect(find.textContaining('입장 2 / 입금 확인 3명'), findsOneWidget);
    expect(find.byType(LiveTicketSalesControls), findsNothing);
    for (final key in [
      'live_booking_toggle',
      'concertTicket_openEntry',
      'concertTicket_start',
    ]) {
      expect(find.byKey(ValueKey(key)), findsNothing);
    }
    expect(h.adapter.requests.map((r) => r.method), everyElement('GET'));
    expect(
      h.adapter.requests.map((r) => r.path.split('/').last),
      unorderedEquals(['ticket-page', 'summary', 'status']),
    );
  });

  for (final denied in [false, true]) {
    testWidgets('종료 공연의 티켓이 ${denied ? '접근 거절' : '미개설'}이면 집계를 요청하지 않는다', (
      tester,
    ) async {
      final h = _Harness(
        ConcertHttpAdapter(
          (_) => denied
              ? concertResponse(null, status: 403, code: 'AUTH_005')
              : missing(),
        ),
      );
      await h.render(tester, ended: true);
      expect(start, findsNothing);
      expect(find.byKey(const ValueKey('concertTicket_ended')), findsNothing);
      expect(h.adapter.requests.map((r) => r.path), [
        '/api/v1/concerts/7/ticket-page',
      ]);
    });
  }

  testWidgets('종료 공연에서 입장 현황이 거절되면 입장 인원을 표시하지 않는다', (tester) async {
    final h = _Harness(
      ConcertHttpAdapter(
        (r) => r.path.endsWith('/ticket-page')
            ? concertResponse(_page())
            : concertResponse(null, status: 403, code: 'AUTH_005'),
      ),
    );
    await h.render(tester, ended: true);
    expect(find.byKey(const ValueKey('entry_totals')), findsNothing);
    expect(find.byKey(const ValueKey('live_booking_summary')), findsNothing);
    expect(find.byKey(const ValueKey('endedEntry_denied')), findsOneWidget);
  });

  testWidgets('생성 버튼은 주최 대표자가 시작 전 일정을 확정한 공연에서만 열린다', (tester) async {
    final h = _Harness(ConcertHttpAdapter((_) => missing()));
    await h.render(tester, host: false);
    expect(start, findsNothing);
    await h.render(tester, date: null);
    expect(start, findsNothing);
    await h.render(tester, date: '2000-01-01');
    expect(start, findsNothing);
    expect(form, findsNothing);
    await h.render(tester);
    expect(start, findsOneWidget);
    expect(h.adapter.requests.map((r) => r.method), ['GET']);
  });

  testWidgets('작성 중 대표 권한을 잃으면 폼을 닫고 회복해도 입력 상태를 재사용하지 않는다', (tester) async {
    final h = _Harness(ConcertHttpAdapter((_) => missing()));
    await h.render(tester);
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(form, findsOneWidget);
    await h.render(tester, host: false);
    expect(form, findsNothing);
    await h.render(tester);
    expect(form, findsNothing);
    expect(start, findsOneWidget);
  });

  testWidgets('참여 권한 거절은 미개설로 표시하지 않고 서버 오류는 조회로만 재시도한다', (tester) async {
    var reads = 0;
    final h = _Harness(
      ConcertHttpAdapter(
        (_) => ++reads == 1
            ? concertResponse(null, status: 500, code: 'COMMON_001')
            : concertResponse(null, status: 403, code: 'AUTH_005'),
      ),
    );
    await h.render(tester);
    expect(retry, findsOneWidget);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(retry, findsNothing);
    expect(start, findsNothing);
    expect(h.adapter.requests.map((r) => r.method), ['GET', 'GET']);
  });

  testWidgets('대표 권한이 있는 다른 계정으로 전환해도 작성 중인 폼을 넘기지 않는다', (tester) async {
    final first = _Harness(ConcertHttpAdapter((_) => missing()));
    final second = _Harness(ConcertHttpAdapter((_) => missing()));
    await first.render(tester);
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(form, findsOneWidget);
    await second.render(tester);
    expect(form, findsNothing);
    expect(start, findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });

  for (final (status, code) in [(403, 'AUTH_005'), (400, 'TICKET_003')]) {
    testWidgets('서버가 생성 불가($code)로 응답하면 폼과 초안을 닫고 재전송을 막는다', (tester) async {
      final h = _Harness(
        ConcertHttpAdapter(
          (r) => r.method == 'POST'
              ? concertResponse(null, status: status, code: code)
              : missing(),
        ),
      );
      await h.render(tester);
      await tester.tap(start);
      await tester.pumpAndSettle();
      final submit = tester.widget<ConcertTicketCreateForm>(form).onSubmit;
      submit(_draft);
      await tester.pumpAndSettle();
      expect(form, findsNothing);
      expect(
        find.byKey(const ValueKey('concertTicket_createError')),
        findsOneWidget,
      );
      expect(start, findsNothing);
      submit(_draft);
      await tester.pumpAndSettle();
      expect(h.adapter.requests.map((r) => r.method), ['GET', 'POST']);
    });
  }

  testWidgets('생성 뒤 재조회가 실패해도 재시도는 첫 페이지를 재생성하지 않는다', (tester) async {
    var reads = 0;
    final h = _Harness(
      ConcertHttpAdapter((r) {
        if (r.method == 'POST') {
          return concertResponse({
            'ticketPageId': 9,
            'slug': 'show',
            'created': true,
          }, status: 201);
        }
        return switch (++reads) {
          1 => missing(),
          2 => concertResponse(null, status: 500, code: 'COMMON_001'),
          _ => concertResponse(_page()),
        };
      }),
    );
    await h.render(tester);
    await tester.tap(start);
    await tester.pumpAndSettle();
    final submit = tester.widget<ConcertTicketCreateForm>(form).onSubmit;
    submit(_draft);
    submit(_draft);
    await tester.pumpAndSettle();
    expect(retry, findsOneWidget);
    expect(form, findsNothing);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(published, findsOneWidget);
    expect(h.adapter.requests.map((r) => r.method), [
      'GET',
      'POST',
      'GET',
      'GET',
      'GET', // 티켓 페이지가 열리면 개인정보 없는 집계만 조회한다.
    ]);
  });

  testWidgets('게시된 티켓에서 명단을 열어 입금을 확인하면 명단과 상단 수량을 다시 읽는다', (tester) async {
    usePhoneSize(tester);
    var paid = false;
    final h = _Harness(
      ConcertHttpAdapter((request) {
        final info = {
          'amount': paid ? 15000 : 0,
          'canceledAmount': 0,
          'canceledQuantity': 0,
        };
        return switch (request.path.split('/').last) {
          'ticket-page' => concertResponse({
            ..._page(),
            'price': 15000,
            'free': false,
            'paidCount': paid ? 1 : 0,
          }),
          'bookings' => concertResponse({
            'canManagePayment': true,
            'canViewPhone': true,
            'counts': {paid ? 'PAID' : 'PAYMENT_PENDING': 1},
            'bookings': [
              {
                'bookingId': 11,
                'name': '테스트 관객',
                'phoneLast4': '0000',
                'depositorName': '테스트 관객',
                'quantity': 1,
                'status': paid ? 'PAID' : 'PAYMENT_PENDING',
                'payType': 'ONLINE',
                'amount': 15000,
                'appliedAt': '2030-02-12T16:00:00',
              },
            ],
          }),
          'summary' => concertResponse({
            'total': info,
            'none': info,
            'bands': [],
          }),
          'confirm' => (() {
            paid = true;
            return concertResponse({'confirmedCount': 1});
          })(),
          _ => throw StateError('예상하지 않은 요청'),
        };
      }),
    );
    await h.render(tester);
    final toggle = find.byKey(const ValueKey('live_booking_toggle'));
    expect(toggle, findsOneWidget);
    expect(h.adapter.requests.map((r) => r.path), [
      '/api/v1/concerts/7/ticket-page',
      '/api/v1/concerts/7/ticket-page/bookings/summary',
    ]);
    expect(find.byKey(const ValueKey('live_booking_summary')), findsOneWidget);
    expect(find.byKey(const ValueKey('live_booking_search')), findsNothing);
    await capture(tester, 'sales');
    Future<void> tap(String key) async {
      final target = find.byKey(ValueKey(key));
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap('live_booking_toggle');
    await tester.ensureVisible(
      find.byKey(const ValueKey('live_booking_summary')),
    );
    await tester.pumpAndSettle();
    await capture(tester, 'bookings');
    await tap('live_booking_select_11');
    await tap('live_booking_confirm');
    expect(h.adapter.requests.where((r) => r.method == 'POST'), isEmpty);
    // 확인 창이 떠 있는 동안에도 명단이 유지되어 처리 버튼을 누르면 요청한다.
    await tester.tap(
      find
          .descendant(
            of: find.byType(AppDialog),
            matching: find.byType(AppButton),
          )
          .last,
    );
    await tester.pumpAndSettle();
    expect(
      h.adapter.requests.where((r) => r.method == 'POST').single.path,
      '/api/v1/concerts/7/ticket-page/bookings/confirm',
    );
    for (final path in ['ticket-page', 'bookings', 'summary']) {
      expect(
        h.adapter.requests.where((r) => r.path.split('/').last == path),
        hasLength(2),
        reason: path,
      );
    }
    expect(
      find.byKey(const ValueKey('live_booking_revert_11')),
      findsOneWidget,
    );
    expect(h.adapter.requests.where((r) => r.path.endsWith('/phone')), isEmpty);
  });

  testWidgets('판매 권한과 입금 권한은 각각 서버 응답을 따르고 명단을 닫으면 화면에서 제거한다', (tester) async {
    final h = _Harness(
      ConcertHttpAdapter((req) {
        final zero = {'amount': 0, 'canceledAmount': 0, 'canceledQuantity': 0};
        return switch (req.path.split('/').last) {
          'ticket-page' => concertResponse({..._page(), 'canManage': false}),
          'bookings' => concertResponse({
            'canManagePayment': true,
            'canViewPhone': false,
            'bookings': [],
            'counts': {},
          }),
          'summary' => concertResponse({
            'total': zero,
            'none': zero,
            'bands': [],
          }),
          _ => throw StateError('예상하지 않은 요청'),
        };
      }),
    );
    await h.render(tester);
    expect(find.byKey(const ValueKey('liveTicketSales_pause')), findsNothing);
    final toggle = find.byKey(const ValueKey('live_booking_toggle'));
    final summary = find.byKey(const ValueKey('live_booking_summary'));
    for (var i = 0; i < 2; i++) {
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(summary, findsOneWidget);
      expect(
        find.byKey(const ValueKey('live_booking_search')),
        i == 0 ? findsOneWidget : findsNothing,
      );
    }
    expect(h.adapter.requests.map((r) => r.method), ['GET', 'GET', 'GET']);
  });

  testWidgets('집계 오류는 티켓 페이지를 유지하고 관객 명단 없이 다시 조회할 수 있다', (tester) async {
    var attempts = 0;
    final zero = {'amount': 0, 'canceledAmount': 0, 'canceledQuantity': 0};
    final h = _Harness(
      ConcertHttpAdapter((req) {
        if (req.path.endsWith('/summary')) {
          if (++attempts == 1) {
            return concertResponse(null, status: 500, code: 'COMMON_001');
          }
          return concertResponse({'total': zero, 'none': zero, 'bands': []});
        }
        return concertResponse(_page());
      }),
    );
    await h.render(tester);
    final retrySummary = find.byKey(
      const ValueKey('live_booking_summary_retry'),
    );
    expect(published, findsOneWidget);
    await tester.ensureVisible(retrySummary);
    await tester.tap(retrySummary);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('live_booking_summary')), findsOneWidget);
    expect(h.adapter.requests.map((r) => r.path.split('/').last), [
      'ticket-page',
      'summary',
      'summary',
    ]);
  });

  testWidgets('계정 교체 후 이전 판매 변경의 콜백은 새 계정의 명단에 영향을 주지 않는다', (tester) async {
    final first = _Harness(ConcertHttpAdapter((_) => concertResponse(_page())));
    await first.render(tester);
    final previous = tester
        .widget<LiveTicketSalesControls>(find.byType(LiveTicketSalesControls))
        .onManagementChanged!;
    final zero = {'amount': 0, 'canceledAmount': 0, 'canceledQuantity': 0};
    final second = _Harness(
      ConcertHttpAdapter(
        (req) => switch (req.path.split('/').last) {
          'ticket-page' => concertResponse(_page()),
          'summary' => concertResponse({
            'total': zero,
            'none': zero,
            'bands': [],
          }),
          'bookings' => concertResponse({
            'counts': {},
            'canManagePayment': false,
            'canViewPhone': false,
            'bookings': [],
          }),
          _ => throw StateError('예상하지 않은 요청'),
        },
      ),
    );
    await second.render(tester);
    final toggle = find.byKey(const ValueKey('live_booking_toggle'));
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('live_booking_summary')), findsOneWidget);
    final reads = second.adapter.requests.length;
    previous();
    await tester.pumpAndSettle();
    expect(second.adapter.requests, hasLength(reads));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
    previous();
    expect(tester.takeException(), isNull);
  });
}
