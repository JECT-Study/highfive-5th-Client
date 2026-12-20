import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/live_home_carousel.dart';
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
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_skeleton.dart';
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
  Completer<MyConcertPage>? pendingPage;
  final requests = <(MyConcertType, int)>[];

  @override
  Future<MyConcertPage> fetchPage(
    MyConcertType type, {
    required int page,
  }) async {
    requests.add((type, page));
    if (pendingPage case final request?) return request.future;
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
  VoidCallback? onCreate,
  Widget Function(Widget?, RefreshCallback)? homeBuilder,
  bool settle = true,
  double textScale = 1,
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
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: ListView(
            children: [
              ValueListenableBuilder<bool>(
                valueListenable: active,
                builder: (_, visible, _) => LiveHomeOperationsSection(
                  isActive: visible,
                  onCreate: onCreate,
                  homeBuilder: homeBuilder,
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
  // 스켈레톤은 계속 움직이므로 읽는 중인 화면은 pumpAndSettle로 기다리지 않는다.
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump();
  }
}

Finder _key(String value) => find.byKey(ValueKey(value));
LiveHomeConcertCard _card(WidgetTester tester) =>
    tester.widget<LiveHomeConcertCard>(find.byType(LiveHomeConcertCard));

Future<void> _nextCard(WidgetTester tester) async {
  final strip = _key('home_concertCarousel');
  await tester.drag(strip, Offset(-tester.getSize(strip).width * .8, 0));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('내 공연을 읽는 동안 로딩 카드는 가로 여백을 지킨다', (tester) async {
    final concerts = _Concerts([_concert(7)]);
    final page = concerts.pendingPage = Completer<MyConcertPage>();
    await _start(
      tester,
      concerts: concerts,
      load: (_) => _operations(7),
      settle: false,
    );

    final list = tester.getRect(find.byType(ListView));
    expect(find.byType(AppSkeleton), findsOneWidget);
    final box = tester.getRect(_key('home_concertSkeleton'));
    expect(box.left - list.left, AppSpacing.x5);
    expect(list.right - box.right, AppSpacing.x5);

    page.complete((items: [_concert(7)], hasNext: false));
    await tester.pumpAndSettle();
    expect(find.byType(AppSkeletonBox), findsNothing);
    expect(_key('home_concertSkeleton'), findsNothing);
    expect(find.byType(LiveHomeConcertCard), findsOneWidget);
  });

  testWidgets('개설 전에는 실제 팀 수와 모집 여부를 표시하고 개설 권한을 잃으면 버튼을 지운다', (tester) async {
    final concert = _concert(14)
        .copyWith(isHost: true, status: ConcertStatus.preparing);
    final concerts = _Concerts([concert]);
    var leader = true;
    final received = <int>[];
    late RefreshCallback refresh;
    await _start(
      tester,
      concerts: concerts,
      clock: () => DateTime.utc(2026, 12, 7),
      onTickets: received.add,
      homeBuilder: (content, reload) {
        refresh = reload;
        return content ?? const SizedBox.shrink();
      },
      load: (_) => LiveHomeOperations(
        type: HomeShowCardType.ticket,
        statusLabel: '상태',
        teamCount: 2,
        bands: const [(name: '팀A', image: null), (name: '팀B', image: null)],
        recruiting: leader,
        canOpenTickets: leader,
      ),
    );
    final first = _card(tester);
    expect(first.details.last, contains('2'));
    expect(first.bands, hasLength(2));
    expect(first.recruiting, isTrue);
    final create = first.onOpenTickets!;
    create();
    expect(received, [concert.concertId]);
    leader = false;
    await refresh();
    await tester.pumpAndSettle();
    expect(_card(tester).onOpenTickets, isNull);
    expect(_card(tester).recruiting, isFalse);
    expect(
      tester.widget<HomeShowCard>(find.byType(HomeShowCard)).primaryLabel,
      isNull,
    );
    create();
    expect(received, [concert.concertId]);
  });

  testWidgets('같은 날 공연과 다음 날 공연의 남은 날짜가 전환되고 옆 카드 데이터는 선택 후에만 읽는다', (
    tester,
  ) async {
    final calls = <int>[];
    await _start(
      tester,
      concerts: _Concerts([
        _concert(4),
        _concert(6).copyWith(performDate: '2026-12-10'),
      ]),
      clock: () => DateTime.utc(2026, 12, 8, 15),
      load: (query) {
        calls.add(query.concert.concertId);
        return query.concert.concertId == 4
            ? _operations(4)
            : const LiveHomeOperations(
                type: HomeShowCardType.summary,
                statusLabel: '상태',
                teamCount: 3,
              );
      },
    );
    expect(find.textContaining('D-day'), findsOneWidget);
    expect(calls, [4]);
    final previews = tester
        .widgetList<HomeShowCard>(find.byType(HomeShowCard))
        .where((card) => card.onTap == null);
    expect(previews.single.title, _concert(6).title);
    expect(previews.single.stats, isEmpty);
    await _nextCard(tester);
    expect(find.textContaining('D-1'), findsOneWidget);
    expect(_card(tester).details.last, contains('3'));
    expect(calls, [4, 6]);
  });

  testWidgets('목록과 집계가 차례로 갱신돼도 기존 카드와 수치를 유지하고 새 수치만 반영한다', (tester) async {
    final concerts = _Concerts([_concert(7)]);
    final response = Completer<LiveHomeOperations>();
    late RefreshCallback refresh;
    var calls = 0;
    await _start(
      tester,
      concerts: concerts,
      load: (_) => ++calls == 1 ? _operations(3) : response.future,
      homeBuilder: (card, reload) {
        refresh = reload;
        return card ?? const SizedBox.shrink();
      },
    );
    final card = find.byType(LiveHomeConcertCard);
    final element = tester.element(card);
    final before = _card(tester).stats;
    final page = concerts.pendingPage = Completer<MyConcertPage>();
    final completed = refresh();
    await tester.pump();
    expect(tester.element(card), same(element));
    expect(_card(tester).stats, before);
    page.complete((items: [_concert(7)], hasNext: false));
    await tester.pump();
    await tester.pump();
    expect(calls, 2);
    final secondRefresh = refresh();
    await tester.pump();
    expect(concerts.requests, hasLength(2));
    expect(tester.element(card), same(element));
    expect(_card(tester).stats, before);
    response.complete(_operations(7));
    await Future.wait([completed, secondRefresh]);
    await tester.pumpAndSettle();
    expect(tester.element(card), same(element));
    expect(_card(tester).stats, _operations(7).stats);
    expect(concerts.requests, hasLength(2));
    expect(calls, 2);
  });

  testWidgets('마지막 공연을 넘기면 같은 폭의 공연 생성 카드가 열리고 되돌아올 수 있다', (tester) async {
    var created = 0;
    await _start(
      tester,
      concerts: _Concerts([_concert(7)]),
      load: (_) => _operations(7),
      onCreate: () => created++,
    );
    final card = find.byType(LiveHomeConcertCard);
    final bounds = tester.getRect(card);
    await _nextCard(tester);
    final add = find.byType(HomeShowAddCard).hitTestable();
    expect(tester.getRect(add).width, closeTo(bounds.width, 0.1));
    expect(tester.getRect(add).left, closeTo(bounds.left, 0.1));
    await tester.tap(add);
    expect(created, 1);
    final strip = _key('home_concertCarousel');
    await tester.drag(strip, Offset(tester.getSize(strip).width * .8, 0));
    await tester.pumpAndSettle();
    expect(tester.getRect(card).left, closeTo(bounds.left, 0.1));
    expect(_card(tester).stats, _operations(7).stats);
  });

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

    await _nextCard(tester);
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

    await _nextCard(tester);
    // 교체된 카드에 남은 콜백은 이전 공연으로 이동하지 않는다.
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
    await _nextCard(tester);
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
    // 뒤 화면의 카드와 스크롤은 유지하되 가려진 동안 탭과 실시간 조회는 중지한다.
    expect(find.text(title).hitTestable(), findsNothing);
    expect(find.text(title), findsOneWidget);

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

  for (final width in [382.0, 320.0]) {
    testWidgets('$width 폭에서 선택·드래그·추가 카드는 같은 위치와 크기를 지키고 뒤 위젯이 움직이지 않는다', (
      tester,
    ) async {
      tester.view
        ..physicalSize = Size(width, 1600)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _start(
        tester,
        concerts: _Concerts([_concert(7), _concert(9)]),
        clock: () => DateTime.utc(2026, 12, 9),
        load: (_) => _dayOperations,
        onCreate: () {},
        homeBuilder: _withAfterMarker,
      );
      final base = tester.getRect(find.byType(LiveHomeConcertCard));
      final markerTop = tester.getRect(_after).top;
      expect(base.left, AppSpacing.x5);
      expect(base.right, width - AppSpacing.x5);

      void same(Rect rect, String state, {bool settled = true}) =>
          _sameSurface(tester, rect, base, markerTop, state, settled: settled);

      final active = find.byType(LiveHomeConcertCard);
      final add = find.byType(HomeShowAddCard);
      await _swipe(
        tester,
        -1,
        (entering) => same(entering, '다음 공연 미리보기', settled: false),
      );
      same(tester.getRect(active), '두 번째 공연');
      await _swipe(
        tester,
        -1,
        (entering) => same(entering, '드래그 중 추가 카드', settled: false),
      );
      same(tester.getRect(add.hitTestable()), '선택된 추가 카드');
      // 추가 카드에서 되돌릴 때는 이전 공연 미리보기만 만들어진다.
      await _swipe(
        tester,
        1,
        (entering) => same(entering, '돌아오는 공연 미리보기', settled: false),
      );
      same(tester.getRect(active), '되돌아온 두 번째 공연');
      await _swipe(
        tester,
        1,
        (entering) => same(entering, '첫 공연 미리보기', settled: false),
      );
      same(tester.getRect(active), '되돌아온 첫 공연');
    });

    testWidgets(
      '$width 폭 2배 글자에서 당일·요약·개설 전 카드는 같은 크기를 지키고 조회와 동작은 한 번씩만 일어난다',
      (tester) async {
        tester.view
          ..physicalSize = Size(width, 1600)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final fetched = <int>[];
        final details = <int>[];
        final tickets = <int>[];
        final entries = <int>[];
        await _start(
          tester,
          concerts: _Concerts([
            _concert(7),
            _concert(9),
            _concert(11)
                .copyWith(isHost: true, status: ConcertStatus.preparing),
          ]),
          clock: () => DateTime.utc(2026, 12, 9),
          textScale: 2,
          onCreate: () {},
          onDetail: details.add,
          onTickets: tickets.add,
          onEntry: entries.add,
          homeBuilder: _withAfterMarker,
          load: (selection) {
            final id = selection.concert.concertId;
            fetched.add(id);
            return switch (id) {
              7 => _dayOperations,
              9 => LiveHomeOperations(
                type: HomeShowCardType.summary,
                statusLabel: '상태',
                teamCount: 3,
                nextSchedule: (label: '일정', value: _longSchedule),
              ),
              _ => LiveHomeOperations(
                type: HomeShowCardType.ticket,
                statusLabel: '상태',
                teamCount: 8,
                bands: [
                  for (var i = 1; i <= 8; i++) (name: '팀$i', image: null),
                ],
                recruiting: true,
                canOpenTickets: true,
              ),
            };
          },
        );
        final active = find.byType(LiveHomeConcertCard);
        final base = tester.getRect(active);
        final markerTop = tester.getRect(_after).top;
        void same(Rect rect, String state, {bool settled = true}) =>
            _sameSurface(
              tester,
              rect,
              base,
              markerTop,
              state,
              settled: settled,
            );

        _card(tester).onOpenEntry!();
        expect(entries, [7]);
        for (final id in [9, 11]) {
          await _swipe(
            tester,
            -1,
            (entering) => same(entering, '$id 미리보기', settled: false),
          );
          same(tester.getRect(active), '$id 카드');
          // 좁은 칸에서 생략된 긴 일정도 길게 누르면 전체를 읽을 수 있다.
          expect(
            find.byTooltip(_longSchedule),
            id == 9 ? findsOneWidget : findsNothing,
          );
        }
        expect(fetched, [7, 9, 11]);
        _card(tester).onOpenDetail();
        _card(tester).onOpenTickets!();
        expect(details, [11]);
        expect(tickets, [11]);

        await _swipe(
          tester,
          -1,
          (entering) => same(entering, '추가 카드', settled: false),
        );
        same(
          tester.getRect(find.byType(HomeShowAddCard).hitTestable()),
          '추가 카드',
        );
        expect(fetched, [7, 9, 11]);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final (width, scale) in [
    (382.0, 1.0),
    (320.0, 1.0),
    (382.0, 2.0),
    (320.0, 2.0),
  ]) {
    testWidgets(
      '$width 폭 글자 $scale배에서 로딩 스켈레톤은 제목 영역을 포함해 로딩이 끝난 카드와 같은 자리와 크기를 차지한다',
      (tester) async {
        tester.view
          ..physicalSize = Size(width, 1600)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final concerts = _Concerts([_concert(7)]);
        final page = concerts.pendingPage = Completer<MyConcertPage>();
        await _start(
          tester,
          concerts: concerts,
          clock: () => DateTime.utc(2026, 12, 9),
          load: (_) => _dayOperations,
          homeBuilder: _withAfterMarker,
          settle: false,
          textScale: scale,
        );
        expect(find.byType(AppSkeleton), findsOneWidget);
        final skeleton = tester.getRect(_key('home_concertSkeleton'));
        final markerTop = tester.getRect(_after).top;

        page.complete((items: [_concert(7)], hasNext: false));
        await tester.pumpAndSettle();
        expect(_key('home_concertSkeleton'), findsNothing);
        _sameSurface(
          tester,
          skeleton,
          tester.getRect(find.byType(LiveHomeConcertCard)),
          markerTop,
          '로딩 스켈레톤',
        );
      },
    );
  }
  for (final (width, scale, teams) in [
    (320.0, 2.0, 1),
    (320.0, 2.0, 8),
    (382.0, 1.0, 8),
  ]) {
    testWidgets(
      '$width 폭 글자 $scale배에서 밴드 $teams팀인 개설 전 카드는 세로 드래그가 바깥 페이지를 움직이고 팀 수가 맞는다',
      (tester) async {
        tester.view
          ..physicalSize = Size(width, 1600)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final names = [for (var i = 1; i <= teams; i++) '팀$i'];
        final tickets = <int>[];
        final details = <int>[];
        await _start(
          tester,
          concerts: _Concerts([
            _concert(11)
                .copyWith(isHost: true, status: ConcertStatus.preparing),
          ]),
          clock: () => DateTime.utc(2026, 12, 7),
          textScale: scale,
          onTickets: tickets.add,
          onDetail: details.add,
          homeBuilder: (content, _) => Column(
            children: [
              content ?? const SizedBox.shrink(),
              const SizedBox(height: 2000),
            ],
          ),
          load: (_) => LiveHomeOperations(
            type: HomeShowCardType.ticket,
            statusLabel: '티켓 미개설',
            teamCount: teams,
            bands: [for (final name in names) (name: name, image: null)],
            recruiting: true,
            canOpenTickets: true,
          ),
        );
        final card = tester.widget<HomeShowCard>(find.byType(HomeShowCard));
        final shown = names.where((n) => find.text(n).evaluate().isNotEmpty);
        final remainder = [
          for (final text in tester.widgetList<Text>(find.byType(Text)))
            if (RegExp(r'^\+(\d+)$').firstMatch(text.data ?? '') case final m?)
              int.parse(m[1]!),
        ];
        // 보이는 팀과 남은 팀의 합이 실제 팀 수이고, 모집 칸은 팀 수에 들어가지 않는다.
        expect(shown.length + remainder.fold(0, (a, b) => a + b), teams);
        expect(remainder, hasLength(teams > 1 ? 1 : 0));
        expect(find.text(card.openSlotLabel!), findsOneWidget);

        final outer = tester.state<ScrollableState>(
          find.byType(Scrollable).first,
        );
        expect(outer.position.pixels, 0);
        // 드래그를 시작하는 팀 칸이 실제로 눌리는 자리인지 확인한 뒤 세로로 끈다.
        final origin = find.text(shown.first);
        expect(origin.hitTestable(), findsOneWidget);
        await tester.drag(origin, const Offset(0, -100));
        await tester.pumpAndSettle();
        expect(outer.position.pixels, greaterThan(0));

        if (remainder.isNotEmpty) {
          final more = find.text('+${remainder.single}');
          await tester.ensureVisible(more);
          await tester.tap(more);
          expect(details, [11]);
        }
        await tester.ensureVisible(find.text(card.primaryLabel!));
        await tester.tap(find.text(card.primaryLabel!));
        expect(tickets, [11]);
        expect(tester.takeException(), isNull);
      },
    );
  }

  // IMG_2573 기기(논리 382×678, 픽셀 비율 3)와 실제 Pretendard로 선택한 카드의 칠해진 집계 칸,
  // 카드 면, 다음 위젯 위치를 잰다.
  group('실제 Pretendard 판매 단계 카드', () {
    setUpAll(() async {
      final loader = FontLoader('Pretendard');
      for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
        loader.addFont(
          rootBundle.load('assets/fonts/pretendard/Pretendard-$weight.otf'),
        );
      }
      await loader.load();
    });

    void useDevice(WidgetTester tester, double width) {
      tester.view
        ..physicalSize = Size(width * 3, 678 * 3)
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);
    }

    // 이 날 _concert는 D-1이다.
    DateTime clock() => DateTime.utc(2026, 12, 8);
    double roomyHeight(WidgetTester tester) => LiveHomeCarousel.cardHeight(
      tester.element(find.byType(LiveHomeCarousel)),
    );

    for (final (width, scale) in const [
      (382.0, 1.0),
      (320.0, 1.0),
      (382.0, 2.0),
      (320.0, 2.0),
    ]) {
      testWidgets(
        '$width 폭 글자 $scale배에서 판매 중 한 건과 추가 카드는 요약 카드 높이를 같이 쓰고 집계 칸은 글자만큼만 그린다',
        (tester) async {
          useDevice(tester, width);
          await _start(
            tester,
            concerts: _Concerts([_concert(1)]),
            clock: clock,
            load: (_) => _sellingOperations,
            onCreate: () {},
            homeBuilder: _withAfterMarker,
            textScale: scale,
          );
          final (:card, :tiles) = _selectedSurface(tester);
          expect(tiles, hasLength(3));
          for (final (:tile, :value) in tiles) {
            // 값 아래에는 칸 안쪽 여백만 남는다.
            expect(
              tile.bottom - value.bottom,
              lessThanOrEqualTo(AppSpacing.x3),
            );
          }
          // 판매 단계만 있는 목록은 공연 당일·개설 전 카드의 높이를 비워 두지 않는다.
          expect(card.height, lessThan(roomyHeight(tester)));
          if (scale == 1) {
            for (final (:tile, value: _) in tiles) {
              expect(tile.height, closeTo(67, .5)); // Figma 기본형 집계 칸
            }
            expect(
              card.height,
              inInclusiveRange(
                HomeShowCard.summaryHeight,
                HomeShowAddCard.minHeight,
              ),
            );
            expect(
              card.bottom - tiles.last.tile.bottom,
              lessThanOrEqualTo(
                AppSpacing.x4 +
                    HomeShowAddCard.minHeight -
                    HomeShowCard.summaryHeight,
              ),
            );
          }
          final markerTop = tester.getRect(_after).top;
          expect(markerTop, closeTo(card.bottom, .1));
          void same(Rect rect, String state, {bool settled = true}) =>
              _sameSurface(
                tester,
                rect,
                card,
                markerTop,
                state,
                settled: settled,
              );

          await _swipe(
            tester,
            -1,
            (entering) => same(entering, '추가 카드 미리보기', settled: false),
          );
          same(
            tester.getRect(find.byType(HomeShowAddCard).hitTestable()),
            '선택된 추가 카드',
          );
          await _swipe(
            tester,
            1,
            (entering) => same(entering, '돌아오는 공연 미리보기', settled: false),
          );
          same(_selectedSurface(tester).card, '되돌아온 공연');
          expect(tester.takeException(), isNull);
        },
      );
    }

    for (final (width, scale) in const [(382.0, 1.0), (320.0, 2.0)]) {
      testWidgets(
        '$width 폭 글자 $scale배에서 공연 당일이 섞인 목록은 넓은 같은 면을 쓰고 요약 집계 칸은 머리 바로 아래에 글자만큼만 그린다',
        (tester) async {
          useDevice(tester, width);
          await _start(
            tester,
            concerts: _Concerts([
              _concert(1),
              _concert(2).copyWith(performDate: '2026-12-08'),
            ]),
            clock: clock,
            load: (selection) => selection.concert.concertId == 1
                ? _sellingOperations
                : _dayOperations,
            onCreate: () {},
            homeBuilder: _withAfterMarker,
            textScale: scale,
          );
          final (:card, :tiles) = _selectedSurface(tester);
          expect(card.height, closeTo(roomyHeight(tester), .1));
          final header = tester.getRect(
            find
                .ancestor(
                  of: find.descendant(
                    of: find.byType(LiveHomeConcertCard),
                    matching: find.byKey(const ValueKey('homeShowCard_poster')),
                  ),
                  matching: find.byType(Row),
                )
                .first,
          );
          for (final (:tile, :value) in tiles) {
            // 남는 자리는 집계 아래에 두고 집계는 머리와 시안 간격만큼 떨어진다.
            expect(tile.top, closeTo(header.bottom + AppSpacing.x4, .1));
            expect(
              tile.bottom - value.bottom,
              lessThanOrEqualTo(AppSpacing.x3),
            );
            if (scale == 1) expect(tile.height, closeTo(67, .5));
          }
          final markerTop = tester.getRect(_after).top;
          expect(markerTop, closeTo(card.bottom, .1));
          void same(Rect rect, String state, {bool settled = true}) =>
              _sameSurface(
                tester,
                rect,
                card,
                markerTop,
                state,
                settled: settled,
              );

          await _swipe(
            tester,
            -1,
            (entering) => same(entering, '공연 당일 미리보기', settled: false),
          );
          same(_selectedSurface(tester).card, '공연 당일 카드');
          await _swipe(
            tester,
            -1,
            (entering) => same(entering, '추가 카드 미리보기', settled: false),
          );
          same(
            tester.getRect(find.byType(HomeShowAddCard).hitTestable()),
            '선택된 추가 카드',
          );
          expect(tester.takeException(), isNull);
        },
      );
    }

    for (final (width, scale) in const [(382.0, 1.0), (320.0, 2.0)]) {
      testWidgets(
        '$width 폭 글자 $scale배에서 목록은 판매 중이어도 응답이 개설 전이면 개설 버튼이 카드 안에서 눌린다',
        (tester) async {
          useDevice(tester, width);
          final tickets = <int>[];
          await _start(
            tester,
            concerts: _Concerts([_concert(1).copyWith(isHost: true)]),
            clock: clock,
            load: (_) => _beforeSaleOperations,
            onCreate: () {},
            onTickets: tickets.add,
            homeBuilder: _withAfterMarker,
            textScale: scale,
          );
          final card = _selectedSurface(tester).card;
          final create = find.descendant(
            of: find.byType(LiveHomeConcertCard),
            matching: find.byType(AppButton),
          );
          expect(create.hitTestable(), findsOneWidget);
          final button = tester.getRect(create);
          expect(card.intersect(button), button);
          expect(
            tester.getRect(_after).top,
            greaterThanOrEqualTo(card.bottom - .1),
          );
          await tester.tap(create);
          expect(tickets, [1]);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('응답 전 선택 카드와 옆 카드는 판매 중이라고 단정하지 않고 날짜·일시중지 배지는 유지한다', (
      tester,
    ) async {
      useDevice(tester, 382);
      final response = Completer<LiveHomeOperations>();
      await _start(
        tester,
        concerts: _Concerts([
          _concert(1),
          _concert(2).copyWith(status: ConcertStatus.salePaused),
          _concert(3).copyWith(performDate: '2026-12-08'),
        ]),
        clock: clock,
        load: (selection) =>
            selection.concert.concertId == 1 ? response.future : _dayOperations,
        homeBuilder: _withAfterMarker,
      );
      final unknown = _card(tester).statusLabel;
      expect(unknown, isNot(contains('판매 중')));
      final previews = tester
          .widgetList<HomeShowCard>(find.byType(HomeShowCard))
          .where((card) => card.onTap == null)
          .toList();
      expect(previews, hasLength(2));
      for (final preview in previews) {
        expect(preview.statusLabel, isNot(contains('판매 중')));
        // 공연 당일(날짜)과 일시중지는 판매 중이라고 말하지 않으므로 확인 중 문구로 바꾸지 않는다.
        expect(preview.statusLabel, isNot(unknown));
      }

      response.complete(_beforeSaleOperations);
      await tester.pumpAndSettle();
      expect(_card(tester).statusLabel, _beforeSaleOperations.statusLabel);
      expect(tester.takeException(), isNull);
    });

    // 목록을 기다리는 자리표시를 띄운 뒤 [finish]로 결과를 돌려주고 결과의 첫 프레임까지 그린다.
    Future<({Rect skeleton, double marker})> firstResult(
      WidgetTester tester,
      void Function(Completer<MyConcertPage> page) finish, {
      double width = 382,
      FutureOr<LiveHomeOperations> Function(_Selection)? load,
      ValueChanged<int>? onDetail,
    }) async {
      useDevice(tester, width);
      final concerts = _Concerts([]);
      final page = concerts.pendingPage = Completer<MyConcertPage>();
      await _start(
        tester,
        concerts: concerts,
        clock: clock,
        load: load ?? (_) => _sellingOperations,
        onCreate: () {},
        onDetail: onDetail,
        homeBuilder: _withAfterMarker,
        settle: false,
      );
      final skeleton = tester.getRect(_key('home_concertSkeleton'));
      final marker = tester.getRect(_after).top;
      finish(page);
      await tester.idle();
      await tester.pump();
      expect(_key('home_concertSkeleton'), findsNothing);
      return (skeleton: skeleton, marker: marker);
    }

    // 지금 프레임부터 짧은 전환 시간 동안 같은 간격으로 다음 위젯의 위쪽 위치를 잰다.
    Future<List<double>> markersOverTransition(WidgetTester tester) async {
      final markers = [tester.getRect(_after).top];
      for (var i = 0; i < 4; i++) {
        await tester.pump(kThemeAnimationDuration ~/ 4);
        markers.add(tester.getRect(_after).top);
      }
      printOnFailure('marker tops $markers');
      return markers;
    }

    for (final width in const [382.0, 320.0]) {
      testWidgets(
        '$width 폭 첫 목록이 판매 단계뿐이면 카드는 바로 눌리고 다음 위젯은 자리표시 위치에서 짧게 따라 올라온다',
        (tester) async {
          final details = <int>[];
          final (:skeleton, :marker) = await firstResult(
            tester,
            (page) => page.complete((items: [_concert(1)], hasNext: false)),
            width: width,
            onDetail: details.add,
          );
          final card = _selectedSurface(tester).card;
          expect(card.top, closeTo(skeleton.top, .1));
          await tester.tap(find.text(_concert(1).title));
          expect(details, [1]);

          final markers = await markersOverTransition(tester);
          await tester.pumpAndSettle();
          final end = tester.getRect(_after).top;
          // 결과 첫 프레임에는 자리표시 때와 같은 자리에서 시작해 카드 바로 아래에서 멈춘다.
          expect(markers.first, closeTo(marker, .1));
          expect(end, closeTo(_selectedSurface(tester).card.bottom, .1));
          expect(marker - end, closeTo(skeleton.height - card.height, .1));
          // 중간 프레임은 두 위치 사이에 있고 한 방향으로만 움직인다.
          expect(markers[2], allOf(lessThan(marker - 1), greaterThan(end + 1)));
          for (var i = 1; i < markers.length; i++) {
            expect(markers[i], lessThanOrEqualTo(markers[i - 1] + .1));
          }
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('동작 줄이기를 켜면 첫 목록의 다음 위젯은 바로 카드 아래에 온다', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await firstResult(
        tester,
        (page) => page.complete((items: [_concert(1)], hasNext: false)),
      );
      final markers = await markersOverTransition(tester);
      expect(
        markers,
        everyElement(closeTo(_selectedSurface(tester).card.bottom, .1)),
      );
    });

    testWidgets('첫 목록에 공연 당일이 있으면 자리표시와 높이가 같아 다음 위젯이 움직이지 않는다', (
      tester,
    ) async {
      final (skeleton: _, :marker) = await firstResult(
        tester,
        (page) => page.complete((
          items: [_concert(1).copyWith(performDate: '2026-12-08')],
          hasNext: false,
        )),
        load: (_) => _dayOperations,
      );
      final markers = await markersOverTransition(tester);
      expect(markers, everyElement(closeTo(marker, .1)));
    });

    for (final empty in [true, false]) {
      testWidgets('첫 결과가 ${empty ? '빈 목록' : '오류'}이면 기다리지 않고 바로 그 높이가 된다', (
        tester,
      ) async {
        await firstResult(tester, (page) {
          if (empty) {
            page.complete((items: <MyConcert>[], hasNext: false));
          } else {
            page.completeError(const NetworkException());
          }
        });
        expect(find.byType(AppNotice), empty ? findsNothing : findsOneWidget);
        expect(find.byType(LiveHomeConcertCard), findsNothing);
        final markers = await markersOverTransition(tester);
        expect(markers, everyElement(closeTo(markers.first, .1)));
      });
    }

    testWidgets('첫 목록 뒤 새로고침으로 바뀐 목록은 이전 카드를 남기지 않고 바로 바뀌며 높이를 다시 줄이지 않는다', (
      tester,
    ) async {
      useDevice(tester, 382);
      late RefreshCallback refresh;
      final concerts = _Concerts([_concert(1)]);
      await _start(
        tester,
        concerts: concerts,
        clock: clock,
        load: (_) => _sellingOperations,
        onCreate: () {},
        homeBuilder: (content, reload) {
          refresh = reload;
          return _withAfterMarker(content, reload);
        },
      );
      final marker = tester.getRect(_after).top;
      final page = concerts.pendingPage = Completer<MyConcertPage>();
      final refreshed = refresh();
      await tester.pump();
      // 새 목록을 받는 동안에는 지금 카드를 그대로 둔다.
      expect(_key('home_live_1'), findsOneWidget);
      page.complete((items: [_concert(2)], hasNext: false));
      await tester.idle();
      await tester.pump();
      expect(_key('home_live_1'), findsNothing);
      expect(_key('home_live_2'), findsOneWidget);
      final markers = await markersOverTransition(tester);
      expect(markers, everyElement(closeTo(marker, .1)));
      await tester.pumpAndSettle();
      await refreshed;
    });
  });
}

const _afterKey = ValueKey('test_after_section');
final _after = find.byKey(_afterKey);

// 일정 칸에서 생략될 만큼 긴 실제 형태의 다음 일정 값.
final _longSchedule = '12.09 ${'가' * 50}';

// 신청 3명·판매 마감·입장 가능한 실제 당일 공연의 대표 응답.
const _dayOperations = LiveHomeOperations(
  type: HomeShowCardType.dDay,
  statusLabel: '공연 당일',
  stats: [
    (label: '신청', value: '3명'),
    (label: '대기', value: '0명'),
    (label: '입장', value: '9명'),
  ],
  canOpenTickets: true,
  canOpenEntry: true,
  salesStatus: TicketSalesStatus.closed,
);

// IMG_2573의 하루 전 판매 중 운영 카드: 신청·입금 대기 건수와 다음 일정.
const _sellingOperations = LiveHomeOperations(
  type: HomeShowCardType.summary,
  statusLabel: '티켓 판매 중',
  teamCount: 3,
  stats: [(label: '신청', value: '31건'), (label: '입금 대기', value: '4건')],
  nextSchedule: (label: '다음 일정', value: '12.09 리허설'),
  canOpenTickets: true,
);

// 목록은 판매 중인데 티켓 페이지 조회가 미개설(TICKET_001)로 끝난 경우의 응답. 주최 측에는 개설 버튼이 붙는다.
const _beforeSaleOperations = LiveHomeOperations(
  type: HomeShowCardType.ticket,
  statusLabel: '티켓 판매 전',
  teamCount: 2,
  bands: [(name: '팀A', image: null), (name: '팀B', image: null)],
  recruiting: true,
  canOpenTickets: true,
);

// 선택한 카드의 면과, 칸마다 실제로 칠해진 회색 상자(DecoratedBox)·값 글자의 위치.
({Rect card, List<({Rect tile, Rect value})> tiles}) _selectedSurface(
  WidgetTester tester,
) {
  final card = find.descendant(
    of: find.byType(LiveHomeConcertCard),
    matching: find.byType(HomeShowCard),
  );
  Finder inCard(String text) =>
      find.descendant(of: card, matching: find.text(text));
  final surface = (
    card: tester.getRect(card),
    tiles: [
      for (final stat in tester.widget<HomeShowCard>(card).stats)
        (
          tile: tester.getRect(
            find
                .ancestor(
                  of: inCard(stat.label),
                  matching: find.byType(DecoratedBox),
                )
                .first,
          ),
          value: tester.getRect(inCard(stat.value)),
        ),
    ],
  );
  printOnFailure('selected surface $surface marker ${tester.getRect(_after)}');
  return surface;
}

Widget _withAfterMarker(Widget? content, RefreshCallback refresh) => Column(
  mainAxisSize: MainAxisSize.min,
  children: [
    content ?? const SizedBox.shrink(),
    const SizedBox(key: _afterKey, height: 8),
  ],
);

void _sameSurface(
  WidgetTester tester,
  Rect rect,
  Rect base,
  double markerTop,
  String state, {
  bool settled = true,
}) {
  expect(rect.top, closeTo(base.top, .1), reason: '$state top');
  expect(rect.height, closeTo(base.height, .1), reason: '$state height');
  expect(rect.width, closeTo(base.width, .1), reason: '$state width');
  if (settled) {
    expect(rect.left, closeTo(base.left, .1), reason: '$state left');
  }
  expect(
    tester.getRect(_after).top,
    closeTo(markerTop, .1),
    reason: '$state following widget top',
  );
}

// 지금 그려진 공연 카드(미리보기 포함)와 추가 카드의 면이다.
List<Rect> _surfaces(WidgetTester tester) => [
  for (final finder in [
    find.byType(HomeShowCard),
    find.byType(HomeShowAddCard),
  ])
    for (var i = 0; i < finder.evaluate().length; i++)
      tester.getRect(finder.at(i)),
];

// 손가락을 떼기 전에 [whileDragging]으로 들어오는 카드의 배치를 검사한다.
// 폭의 60%를 끌면 들어오는 카드가 중앙에 가장 가깝고, 떠나는 카드는 그 반대쪽에 있다.
Future<void> _swipe(
  WidgetTester tester,
  int direction,
  void Function(Rect entering) whileDragging,
) async {
  final strip = _key('home_concertCarousel');
  final center = tester.getCenter(strip);
  final width = tester.getSize(strip).width;
  final gesture = await tester.startGesture(center);
  // 첫 이동은 터치 슬롭 판정에 쓰이고 버려지므로 슬롭을 넘긴 뒤 실제로 끈다.
  await gesture.moveBy(Offset(direction * width * .12, 0));
  await tester.pump();
  await gesture.moveBy(Offset(direction * width * .6, 0));
  await tester.pump();
  final entering = _surfaces(tester).reduce(
    (a, b) => (a.center.dx - center.dx).abs() <= (b.center.dx - center.dx).abs()
        ? a
        : b,
  );
  expect(
    (entering.center.dx - center.dx) * -direction,
    greaterThan(1),
    reason: '드래그로 들어오는 카드가 진행 방향 쪽에서 중앙으로 움직여야 한다',
  );
  whileDragging(entering);
  await gesture.up();
  await tester.pumpAndSettle();
}
