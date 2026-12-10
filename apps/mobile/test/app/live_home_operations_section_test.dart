import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/live_home_operations_section.dart';
import 'package:highfive/app/live_home_providers.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/entry/data/repositories/live_entry_repository.dart';
import 'package:highfive/features/entry/models/live_entry.dart';
import 'package:highfive/features/entry/presentation/providers/live_entry_providers.dart';
import 'package:highfive/features/home/presentation/widgets/live_home_concert_card.dart';
import 'package:highfive/features/performances/data/repositories/my_concerts_repository.dart';
import 'package:highfive/features/performances/models/concert_status.dart';
import 'package:highfive/features/performances/models/my_concert.dart';
import 'package:highfive/features/performances/presentation/providers/my_concerts_providers.dart';
import 'package:highfive/features/ticketing/data/repositories/booking_management_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/live_ticket_page_repository.dart';
import 'package:highfive/features/ticketing/models/live_booking.dart';
import 'package:highfive/features/ticketing/presentation/providers/booking_management_providers.dart';
import 'package:highfive/features/ticketing/models/live_ticket_page.dart';
import 'package:highfive/features/ticketing/models/ticket_sales_status.dart';
import 'package:highfive/features/ticketing/presentation/providers/live_ticket_page_providers.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_notice.dart';
import 'package:highfive/shared/widgets/home/home_show_card.dart';

MyConcert _concert(int id) => MyConcert(
  concertId: id,
  title: '공연 $id',
  status: ConcertStatus.selling,
  performDate: '2026-12-09',
  startTime: '19:00',
  area: '서울',
  isHost: false,
  posterImageUrl: null,
);

class _Concerts implements MyConcertsRepository {
  _Concerts(List<MyConcert> firstPage)
    : pages = {1: (items: firstPage, hasNext: false)};

  final Map<int, MyConcertPage> pages;
  final requests = <(MyConcertType, int)>[];

  @override
  Future<MyConcertPage> fetchPage(
    MyConcertType type, {
    required int page,
  }) async {
    requests.add((type, page));
    return pages[page]!;
  }
}

class _DayReads extends Fake
    implements
        LiveTicketPageRepository,
        LiveEntryRepository,
        BookingManagementRepository {
  final ticketIds = <int>[];
  final entryIds = <int>[];
  final denied = <int, ApiException>{};
  Completer<LiveEntryStatus>? pending;

  Completer<LiveBookingList>? pendingBookings;
  final pendingIds = <int>[];

  @override
  Future<LiveBookingList> list(
    int concertId, {
    LiveBookingStatus? status,
    String keyword = '',
  }) async {
    pendingIds.add(concertId);
    expect(status, LiveBookingStatus.paymentPending);
    if (pendingBookings case final request?) return request.future;
    return const LiveBookingList(
      counts: {LiveBookingStatus.paymentPending: 0},
      canManagePayment: false,
      canViewPhone: false,
      bookings: [],
    );
  }

  @override
  Future<LiveTicketPage> fetch(int concertId) async {
    ticketIds.add(concertId);
    if (denied[concertId] case final failure?) throw failure;
    return LiveTicketPage(
      ticketPageId: 1,
      slug: 'concert',
      status: TicketSalesStatus.open,
      price: null,
      salesLimit: 10,
      appliedCount: 0,
      paidCount: 0,
      remainingCount: 10,
      canManage: false,
      autoClosesAt: DateTime.utc(2026, 12, 9, 10),
      cancelDeadline: DateTime.utc(2026, 12, 9),
    );
  }

  @override
  Future<LiveEntryStatus> status(int concertId) async {
    entryIds.add(concertId);
    if (pending case final request?) return request.future;
    return const LiveEntryStatus(
      confirmedCount: 12,
      enteredCount: 9,
      salesLimit: 10,
      overLimit: true,
    );
  }
}

LiveHomeOperations _operations(int id) => LiveHomeOperations(
  type: HomeShowCardType.dDay,
  statusLabel: '공연 당일',
  stats: [(label: '입장', value: '${id * 2}명')],
  canOpenTickets: true,
  canOpenEntry: true,
);

typedef _Selection = ({MyConcert concert, DateTime today});

Future<void> _start(
  WidgetTester tester, {
  required _Concerts concerts,
  FutureOr<LiveHomeOperations> Function(_Selection)? load,
  _DayReads? dayReads,
  ValueNotifier<bool>? visibility,
  DateTime Function()? clock,
  ValueChanged<int>? onDetail,
  ValueChanged<int>? onTickets,
  ValueChanged<int>? onEntry,
}) async {
  final active = visibility ?? ValueNotifier(true);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    active.dispose();
  });
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        myConcertsRepositoryProvider.overrideWithValue(concerts),
        myConcertsClockProvider.overrideWithValue(
          clock ?? () => DateTime.utc(2026, 12, 7),
        ),
        if (load != null)
          liveHomeOperationsProvider.overrideWith(
            (ref, selection) => load(selection),
          ),
        if (dayReads != null) ...[
          liveTicketPageRepositoryProvider.overrideWithValue(dayReads),
          liveEntryRepositoryProvider.overrideWithValue(dayReads),
          bookingManagementRepositoryProvider.overrideWithValue(dayReads),
        ],
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ListView(
            children: [
              ValueListenableBuilder<bool>(
                valueListenable: active,
                builder: (_, visible, _) => LiveHomeOperationsSection(
                  isActive: visible,
                  onOpenDetail: onDetail ?? (_) {},
                  onOpenTickets: onTickets ?? (_) {},
                  onOpenEntry: onEntry ?? (_) {},
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _key(String value) => find.byKey(ValueKey(value));
LiveHomeConcertCard _card(WidgetTester tester) =>
    tester.widget<LiveHomeConcertCard>(find.byType(LiveHomeConcertCard));

void main() {
  testWidgets('선택한 공연 한 건만 조회하고 이전 선택의 늦은 응답은 표시하지 않는다', (tester) async {
    final concerts = _Concerts([_concert(7), _concert(9), _concert(11)]);
    final pending = <int, Completer<LiveHomeOperations>>{};
    final details = <int>[];
    final tickets = <int>[];
    final entries = <int>[];
    await _start(
      tester,
      concerts: concerts,
      load: (selection) {
        final response = Completer<LiveHomeOperations>();
        pending[selection.concert.concertId] = response;
        return response.future;
      },
      onDetail: details.add,
      onTickets: tickets.add,
      onEntry: entries.add,
    );
    expect(concerts.requests, [(MyConcertType.ongoing, 1)]);
    expect(pending.keys, [7]);
    expect(_card(tester).stats, isEmpty);
    expect(_card(tester).onOpenEntry, isNull);

    await tester.tap(_key('home_select_9'));
    await tester.pumpAndSettle();
    expect(pending.keys, [7, 9]);
    pending[9]!.complete(_operations(9));
    await tester.pumpAndSettle();
    pending[7]!.complete(_operations(7));
    await tester.pumpAndSettle();

    final selected = _card(tester);
    expect(selected.title, concerts.pages[1]!.items[1].title);
    expect(selected.stats, _operations(9).stats);
    selected.onOpenDetail();
    selected.onOpenTickets!();
    selected.onOpenEntry!();
    expect(details, [9]);
    expect(tickets, [9]);
    expect(entries, [9]);

    await tester.tap(_key('home_select_11'));
    // 선택 이벤트가 들어오고 다음 화면이 그려지기 전에도 이전 카드로 이동하지 않는다.
    selected.onOpenDetail();
    selected.onOpenTickets!();
    selected.onOpenEntry!();
    await tester.pumpAndSettle();
    expect(details, [9]);
    expect(tickets, [9]);
    expect(entries, [9]);
  });

  testWidgets('가려진 홈은 조회하지 않고 돌아오면 고른 공연의 최신 상태를 읽는다', (tester) async {
    final concerts = _Concerts([_concert(3), _concert(5)]);
    final active = ValueNotifier(false);
    final requested = <int>[];
    var stateRevision = 1;
    await _start(
      tester,
      concerts: concerts,
      visibility: active,
      load: (selection) {
        requested.add(selection.concert.concertId);
        return _operations(stateRevision);
      },
    );
    expect(concerts.requests, isEmpty);
    expect(requested, isEmpty);

    active.value = true;
    await tester.pumpAndSettle();
    await tester.tap(_key('home_select_5'));
    await tester.pumpAndSettle();
    expect(requested, [3, 5]);
    active.value = false;
    await tester.pumpAndSettle();

    stateRevision++;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(concerts.requests, [(MyConcertType.ongoing, 1)]);
    expect(requested, [3, 5]);

    active.value = true;
    await tester.pumpAndSettle();
    expect(concerts.requests, [
      (MyConcertType.ongoing, 1),
      (MyConcertType.ongoing, 1),
    ]);
    expect(requested, [3, 5, 5]);
    expect(_card(tester).stats, _operations(stateRevision).stats);
  });

  testWidgets('백그라운드에서 프레임이 그려지지 않아도 앱 복귀 시 운영 수치를 갱신한다', (tester) async {
    final concerts = _Concerts([_concert(8)]);
    final requested = <int>[];
    var revision = 1;
    await _start(
      tester,
      concerts: concerts,
      load: (selection) {
        requested.add(selection.concert.concertId);
        return _operations(revision);
      },
    );

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    revision++;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(concerts.requests, [
      (MyConcertType.ongoing, 1),
      (MyConcertType.ongoing, 1),
    ]);
    expect(requested, [8, 8]);
    expect(_card(tester).stats, _operations(revision).stats);
  });

  testWidgets('한국 자정에 서버가 이력으로 옮긴 공연은 현재 카드에서 사라진다', (tester) async {
    var now = DateTime.utc(2026, 12, 7, 14, 59, 59);
    final concerts = _Concerts([_concert(3), _concert(5)]);
    final requests = <(int, DateTime)>[];
    await _start(
      tester,
      concerts: concerts,
      clock: () => now,
      load: (selection) {
        requests.add((selection.concert.concertId, selection.today));
        return _operations(selection.concert.concertId);
      },
    );
    expect(requests, [(3, DateTime(2026, 12, 7))]);
    concerts.pages[1] = (items: [_concert(5)], hasNext: false);
    now = now.add(const Duration(seconds: 1));

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(concerts.requests, [
      (MyConcertType.ongoing, 1),
      (MyConcertType.ongoing, 1),
    ]);
    expect(requests.last, (5, DateTime(2026, 12, 8)));
    expect(_key('home_live_3'), findsNothing);
    expect(_key('home_live_5'), findsOneWidget);
  });

  for (final (failure, replacement) in [
    (const ApiException(statusCode: 403, code: 'AUTH_005'), true),
    (const ApiException(statusCode: 404, code: 'CONCERT_001'), false),
  ]) {
    testWidgets('${failure.code} 뒤 다시 시도하면 내 공연을 다시 읽어 제목과 동작을 갱신한다', (
      tester,
    ) async {
      final concerts = _Concerts([_concert(13)]);
      final reads = _DayReads()..denied[13] = failure;
      await _start(
        tester,
        concerts: concerts,
        dayReads: reads,
        clock: () => DateTime.utc(2026, 12, 9),
      );
      final notice = tester.widget<AppNotice>(find.byType(AppNotice));
      expect(notice.onAction, isNotNull);
      expect(reads.entryIds, isEmpty);

      concerts.pages[1] = (
        items: [if (replacement) _concert(25)],
        hasNext: false,
      );
      await tester.tap(find.text(notice.actionLabel!));
      await tester.pumpAndSettle();

      expect(concerts.requests, [
        (MyConcertType.ongoing, 1),
        (MyConcertType.ongoing, 1),
      ]);
      expect(reads.ticketIds, [13, if (replacement) 25]);
      expect(_key('home_live_13'), findsNothing);
      expect(find.text(_concert(13).title), findsNothing);
      expect(_key('home_live_25'), replacement ? findsOneWidget : findsNothing);
      expect(
        find.byType(LiveHomeConcertCard),
        replacement ? findsOneWidget : findsNothing,
      );
    });
  }

  testWidgets('권한 복구 후 같은 공연이 목록에 남으면 그 공연의 운영 정보도 다시 읽는다', (tester) async {
    final concerts = _Concerts([_concert(13)]);
    final reads = _DayReads()
      ..denied[13] = const ApiException(statusCode: 403, code: 'AUTH_005');
    await _start(
      tester,
      concerts: concerts,
      dayReads: reads,
      clock: () => DateTime.utc(2026, 12, 9),
    );
    reads.denied.clear();
    final notice = tester.widget<AppNotice>(find.byType(AppNotice));
    await tester.tap(find.text(notice.actionLabel!));
    await tester.pumpAndSettle();
    expect(concerts.requests, [
      (MyConcertType.ongoing, 1),
      (MyConcertType.ongoing, 1),
    ]);
    expect(reads.ticketIds, [13, 13]);
    expect(reads.entryIds, [13]);
    expect(_card(tester).onOpenEntry, isNotNull);
  });

  testWidgets('30초 갱신은 당일 입장 현황만 바꾸고 카드와 초점을 유지하며 홈이 가려지면 멈춘다', (tester) async {
    final concerts = _Concerts([_concert(17)]);
    final active = ValueNotifier(true);
    final reads = _DayReads();
    await _start(
      tester,
      concerts: concerts,
      dayReads: reads,
      visibility: active,
      clock: () => DateTime.utc(2026, 12, 9),
    );
    final title = _concert(17).title;
    final card = _card(tester);
    final initial = card.stats;
    final warning = find.byWidgetPredicate(
      (widget) => widget is AppNotice && widget.type == AppNoticeType.warning,
    );
    expect(warning, findsOneWidget);
    expect(reads.ticketIds, [17]);
    expect(reads.entryIds, [17]);
    expect(reads.pendingIds, [17]);
    final showCard = tester.widget<HomeShowCard>(find.byType(HomeShowCard));
    final focus = Focus.of(tester.element(find.text(showCard.primaryLabel!)));
    focus.requestFocus();
    await tester.pump();
    expect(focus.hasPrimaryFocus, isTrue);

    final request = Completer<LiveEntryStatus>();
    reads.pending = request;
    await tester.pump(const Duration(seconds: 30));
    expect(concerts.requests, [(MyConcertType.ongoing, 1)]);
    expect(reads.ticketIds, [17]);
    expect(reads.entryIds, [17, 17]);
    expect(find.text(title), findsOneWidget);
    expect(_card(tester).stats, initial);
    expect(warning, findsOneWidget);
    expect(focus.hasPrimaryFocus, isTrue);
    await tester.pump(const Duration(seconds: 30));
    expect(reads.entryIds, [17, 17]);

    request.complete(
      const LiveEntryStatus(
        confirmedCount: 15,
        enteredCount: 14,
        salesLimit: 20,
        overLimit: false,
      ),
    );
    await tester.pumpAndSettle();
    expect(_card(tester).stats.map((stat) => stat.value), ['1명', '0명', '14명']);
    expect(warning, findsNothing);
    expect(focus.hasPrimaryFocus, isTrue);
    active.value = false;
    await tester.pumpAndSettle();
    await tester.pump(const Duration(minutes: 1));
    expect(reads.entryIds, [17, 17]);
    expect(find.text(title), findsNothing);

    active.value = true;
    await tester.pumpAndSettle();
    final beforeBackground = List<int>.of(reads.entryIds);
    expect(beforeBackground.length, greaterThan(2));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    // 앱이 비활성화되어 다음 프레임이 없는 동안에도 타이머는 새 요청을 보내지 않아야 한다.
    await tester.pump(const Duration(minutes: 1));
    expect(reads.entryIds, beforeBackground);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text(title), findsOneWidget);
  });

  for (final failure in [
    const ApiException(statusCode: 403, code: 'AUTH_005'),
    const NetworkException(),
  ]) {
    testWidgets('대기 명단의 지연과 ${failure.runtimeType} 중에도 확인된 입장 현황과 스캔을 유지한다', (
      tester,
    ) async {
      final reads = _DayReads();
      final request = reads.pendingBookings = Completer<LiveBookingList>();
      final entries = <int>[];
      await _start(
        tester,
        concerts: _Concerts([_concert(17)]),
        dayReads: reads,
        clock: () => DateTime.utc(2026, 12, 9),
        onEntry: entries.add,
      );
      expect(_card(tester).stats.map((stat) => stat.value), [
        '3명',
        '확인 중',
        '9명',
      ]);
      _card(tester).onOpenEntry!();
      request.completeError(failure);
      await tester.pumpAndSettle();
      final card = _card(tester);
      expect(card.stats.map((stat) => stat.value), ['3명', '미확인', '9명']);
      expect(card.notice, isNotNull);
      card.onOpenEntry!();
      expect(entries, [17, 17]);
      reads.pendingBookings = null;
      final retry = find.byKey(LiveHomeConcertCard.retryKey);
      await tester.ensureVisible(retry);
      await tester.tap(retry);
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(LiveHomeOperationsSection)),
      );
      expect(
        container.read(liveHomePendingQuantityProvider(17)),
        const AsyncData<int>(0),
      );
      expect(reads.pendingIds, [17, 17]);
      expect(_card(tester).stats[1].value, '0명');
      expect(reads.entryIds, [17]);
    });
  }

  testWidgets('현재 쪽에 보일 공연이 없어도 다음 쪽의 공연을 선택할 수 있다', (tester) async {
    final concerts = _Concerts([])
      ..pages[1] = (items: [], hasNext: true)
      ..pages[2] = (items: [_concert(21)], hasNext: false);
    final requested = <int>[];
    await _start(
      tester,
      concerts: concerts,
      load: (selection) {
        requested.add(selection.concert.concertId);
        return _operations(selection.concert.concertId);
      },
    );
    expect(requested, isEmpty);
    await tester.tap(_key('home_next_page'));
    await tester.pumpAndSettle();
    expect(_key('home_live_21'), findsOneWidget);
    expect(requested, [21]);
    expect(concerts.requests, [
      (MyConcertType.ongoing, 1),
      (MyConcertType.ongoing, 2),
    ]);

    await tester.tap(_key('home_previous_page'));
    await tester.pumpAndSettle();
    expect(find.byType(LiveHomeConcertCard), findsNothing);
    expect(_key('home_next_page'), findsOneWidget);
  });
}
