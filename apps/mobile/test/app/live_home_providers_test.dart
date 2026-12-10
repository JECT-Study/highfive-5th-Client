import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/live_home_providers.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/entry/data/repositories/live_entry_repository.dart';
import 'package:highfive/features/entry/models/live_entry.dart';
import 'package:highfive/features/entry/presentation/providers/live_entry_providers.dart';
import 'package:highfive/features/lineup/data/repositories/lineup_repository.dart';
import 'package:highfive/features/lineup/models/lineup.dart';
import 'package:highfive/features/lineup/presentation/providers/lineup_providers.dart';
import 'package:highfive/features/performances/models/concert_status.dart';
import 'package:highfive/features/performances/models/my_concert.dart';
import 'package:highfive/features/performances/presentation/providers/my_concerts_providers.dart';
import 'package:highfive/features/schedules/data/repositories/schedule_repository.dart';
import 'package:highfive/features/schedules/models/concert_schedule.dart';
import 'package:highfive/features/schedules/models/schedule_failure.dart';
import 'package:highfive/features/schedules/presentation/providers/schedule_providers.dart';
import 'package:highfive/features/ticketing/data/repositories/booking_management_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/live_ticket_page_repository.dart';
import 'package:highfive/features/ticketing/models/live_booking.dart';
import 'package:highfive/features/ticketing/models/live_ticket_page.dart';
import 'package:highfive/features/ticketing/models/ticket_sales_status.dart';
import 'package:highfive/features/ticketing/presentation/providers/booking_management_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/live_ticket_page_providers.dart';
import 'package:highfive/shared/widgets/home/home_show_card.dart';

final _now = DateTime.utc(2026, 12, 7, 15, 30); // KST 12월 8일 00:30
final _today = DateTime(2026, 12, 8);
const _concert = MyConcert(
  concertId: 78,
  title: '공연',
  status: ConcertStatus.preparing,
  performDate: '2026-12-18',
  startTime: '18:00',
  area: null,
  isHost: false,
  posterImageUrl: null,
);

LiveTicketPage _page(TicketSalesStatus status) => LiveTicketPage(
  ticketPageId: 2,
  slug: 'example',
  status: status,
  price: null,
  salesLimit: 100,
  appliedCount: 40,
  paidCount: 35,
  remainingCount: 60,
  canManage: false,
  autoClosesAt: DateTime.utc(2026, 12, 18, 9),
  cancelDeadline: DateTime.utc(2026, 12, 17),
);

ConcertSchedule _schedule(String title, ScheduleTime time) => ConcertSchedule(
  scheduleId: time.minute + 1,
  concertId: _concert.concertId,
  title: title,
  type: ScheduleType.practice,
  date: _today,
  visibility: ScheduleVisibility.all,
  authorName: '',
  isMine: false,
  startTime: time,
);

LiveBooking _booking(int id, int quantity) => LiveBooking(
  bookingId: id,
  name: '신청자',
  phoneLast4: '1234',
  status: LiveBookingStatus.paymentPending,
  quantity: quantity,
  depositorName: '입금자',
  amount: 0,
  payType: LiveBookingPayType.online,
  appliedAt: _now,
);

/// 예상한 GET만 구현한다. 다른 조회나 쓰기는 테스트에서 실패한다.
class _Reads
    implements
        LiveTicketPageRepository,
        LiveEntryRepository,
        BookingManagementRepository,
        ScheduleRepository,
        LineupRepository {
  final calls = <String>[];
  LiveTicketPage? page;
  Completer<LiveEntryStatus>? pendingStatus;
  Object? entryFailure;
  Object? ticketFailure;
  Object? bookingFailure;
  Object? scheduleFailure;
  final pendingBookings = [_booking(1, 2), _booking(2, 3)];
  final counts = {
    LiveBookingStatus.paymentPending: 2,
    LiveBookingStatus.paid: 3,
    LiveBookingStatus.onsite: 1,
    LiveBookingStatus.entered: 1,
    LiveBookingStatus.canceled: 8,
  };
  Completer<LiveTicketPage?>? pendingPage;

  @override
  Future<LiveTicketPage?> fetch(int concertId) async {
    calls.add('ticket/$concertId');
    if (ticketFailure case final error?) throw error;
    if (pendingPage case final pending?) return pending.future;
    return page;
  }

  @override
  Future<LiveBookingList> list(
    int concertId, {
    LiveBookingStatus? status,
    String keyword = '',
  }) async {
    calls.add('bookings/$concertId/${status?.code}');
    if (bookingFailure case final error?) throw error;
    return LiveBookingList(
      counts: counts,
      canManagePayment: false,
      canViewPhone: false,
      bookings: pendingBookings,
    );
  }

  @override
  Future<LiveEntryStatus> status(int concertId) async {
    calls.add('entry/$concertId');
    if (entryFailure case final error?) throw error;
    if (pendingStatus case final pending?) return pending.future;
    return const LiveEntryStatus(
      confirmedCount: 17,
      enteredCount: 4,
      salesLimit: 100,
      overLimit: false,
    );
  }

  @override
  Future<Lineup> getLineup(int concertId) async {
    calls.add('lineup/$concertId');
    return const Lineup(
      teams: [
        LineupTeam(
          concertTeamId: 12,
          lineupOrder: null,
          isHost: true,
          band: LineupBand(
            bandId: 6,
            name: '서버 밴드',
            profileImageUrl: null,
            genres: [],
            memberCount: 3,
          ),
          setlistPreview: [],
          setlistTotalCount: 0,
        ),
      ],
      emptySlotCount: 1,
    );
  }

  @override
  Future<List<ConcertSchedule>> fetchSchedules(
    int concertId,
    DateTime month,
  ) async {
    calls.add('schedule/$concertId/${month.month}');
    if (scheduleFailure case final error?) throw error;
    return [
      _schedule('지난 일정', const ScheduleTime(0, 10)),
      _schedule('남은 일정', const ScheduleTime(1, 30)),
    ];
  }

  @override
  Never create(int concertId, Object draft) => throw StateError('홈에서는 쓰지 않는다.');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late DateTime now;
  late _Reads reads;
  late ProviderContainer container;
  setUp(() {
    reads = _Reads();
    now = _now;
    container = ProviderContainer(
      overrides: [
        liveTicketPageRepositoryProvider.overrideWithValue(reads),
        liveEntryRepositoryProvider.overrideWithValue(reads),
        lineupRepositoryProvider.overrideWithValue(reads),
        bookingManagementRepositoryProvider.overrideWithValue(reads),
        scheduleRepositoryProvider.overrideWithValue(reads),
        myConcertsClockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(container.dispose);
  });
  Future<LiveHomeOperations> read(MyConcert concert) {
    final provider = liveHomeOperationsProvider((
      concert: concert,
      today: _today,
    ));
    container.listen(provider, (_, _) {});
    return container.read(provider.future);
  }

  test('미개설 공연에서는 라인업을 읽고 신청·입장 수치를 만들지 않는다', () async {
    final result = await read(_concert);
    expect(reads.calls, ['ticket/78', 'lineup/78']);
    expect(result.type, HomeShowCardType.ticket);
    expect(result.bands.single.name, '서버 밴드');
    expect(result.canOpenTickets, isTrue);
    expect(result.canOpenEntry, isFalse);
    expect(result.stats, isEmpty);
  });
  test('취소를 뺀 신청 건수와 대기 건수, 한국 시각 기준 이달의 다음 일정을 표시한다', () async {
    reads.page = _page(TicketSalesStatus.paused);
    final result = await read(_concert);
    expect(reads.calls, [
      'ticket/78',
      'bookings/78/PAYMENT_PENDING',
      'schedule/78/12',
    ]);
    expect(result.type, HomeShowCardType.summary);
    expect(result.statusLabel, contains('일시중지'));
    expect(result.stats.map((value) => value.value), ['7건', '2건']);
    expect(result.nextSchedule?.value, contains('남은 일정'));
    expect(result.notice, isNull);
    expect(result.canOpenEntry, isFalse);
  });
  test('통계 필드 누락을 0으로 간주하지 않고 읽은 일정은 유지한다', () async {
    reads.page = _page(TicketSalesStatus.open);
    reads.counts.remove(LiveBookingStatus.onsite);
    final result = await read(_concert);
    expect(result.stats, isEmpty);
    expect(result.notice, isNotNull);
    expect(result.nextSchedule, isNotNull);
  });
  test('월간 일정의 일시적 오류는 검증된 신청 수치·접근 권한을 지우지 않는다', () async {
    reads.page = _page(TicketSalesStatus.open);
    reads.scheduleFailure = const ScheduleFailure(ScheduleFailureReason.failed);
    final result = await read(_concert);
    expect(result.canOpenTickets, isTrue);
    expect(result.stats.map((value) => value.value), ['7건', '2건']);
    expect(result.nextSchedule, isNull);
    expect(result.notice, isNotNull);
  });

  test('월간 GET이 공연 삭제를 받으면 같은 공연의 집계와 동작을 버린다', () async {
    reads.page = _page(TicketSalesStatus.open);
    reads.scheduleFailure = const ScheduleFailure(
      ScheduleFailureReason.missing,
    );
    final result = await read(_concert);
    expect(result.canOpenTickets, isFalse);
    expect(result.stats, isEmpty);
    expect(result.nextSchedule, isNull);
  });

  test('후속 명단 조회에서 페이지 미개설을 확인하면 이전 판매 상태를 지우고 일정을 유지한다', () async {
    reads.page = _page(TicketSalesStatus.open);
    reads.bookingFailure = const ApiException(
      statusCode: 404,
      code: 'TICKET_001',
    );
    final result = await read(_concert);
    expect(result.canOpenTickets, isTrue);
    expect(result.stats, isEmpty);
    expect(result.statusLabel, contains('미개설'));
    expect(result.nextSchedule, isNotNull);
  });

  test('판매 마감이어도 당일 현황 권한을 확인하고 실제 입장 버튼을 연다', () async {
    reads.page = _page(TicketSalesStatus.closed);
    final base = await read(_concert.copyWith(performDate: '2026-12-08'));
    expect(reads.calls, ['ticket/78']);
    expect(base.needsDayEntry, isTrue);
    expect(base.canOpenEntry, isFalse);
    final provider = liveHomeDayEntryProvider(_concert.concertId);
    final ready = Completer<AsyncValue<LiveEntryStatus>>();
    container.listen(provider, (_, next) {
      if (!next.isLoading && !ready.isCompleted) ready.complete(next);
    });
    final pendingProvider = liveHomePendingQuantityProvider(_concert.concertId);
    final loaded = Completer<AsyncValue<int>>();
    container.listen(pendingProvider, (_, next) {
      if (!next.isLoading && !loaded.isCompleted) loaded.complete(next);
    });
    final result = base.withDayEntry(await ready.future, await loaded.future);
    expect(
      reads.calls,
      containsAll(['ticket/78', 'entry/78', 'bookings/78/PAYMENT_PENDING']),
    );
    expect(result.type, HomeShowCardType.dDay);
    expect(result.statusLabel, contains('마감'));
    expect(result.stats.first, (label: '입장 예정', value: '13명'));
    expect(result.stats[1], (label: '입금 대기', value: '5명'));
    expect(result.stats.last, (label: '입장 완료', value: '4명'));
    expect(result.canOpenEntry, isTrue);
  });
  testWidgets('30초마다 입장만 읽고 늦은 응답을 기다리는 동안 중복 요청과 로딩 전환을 막는다', (tester) async {
    reads.page = _page(TicketSalesStatus.open);
    final base = await read(_concert.copyWith(performDate: '2026-12-08'));
    final provider = liveHomeDayEntryProvider(_concert.concertId);
    final subscription = container.listen(provider, (_, _) {});
    await tester.pump();
    final initial = container.read(provider);
    final pending = reads.pendingStatus = Completer<LiveEntryStatus>();
    await tester.pump(const Duration(seconds: 30));
    await tester.pump(const Duration(seconds: 60));
    expect(reads.calls, ['ticket/78', 'entry/78', 'entry/78']);
    expect(container.read(provider), same(initial));
    pending.complete(
      const LiveEntryStatus(
        confirmedCount: 20,
        enteredCount: 15,
        salesLimit: 12,
        overLimit: true,
      ),
    );
    await tester.pump();
    final exceeded = base.withDayEntry(
      container.read(provider),
      const AsyncData(5),
    );
    expect(exceeded.exceededSalesLimit, 12);
    expect(exceeded.notice, isNull);
    reads.pendingStatus = null;
    await tester.pump(const Duration(seconds: 30));
    final recovered = base.withDayEntry(
      container.read(provider),
      const AsyncData(5),
    );
    expect(recovered.exceededSalesLimit, isNull);
    expect(recovered.stats.first.value, '13명');
    subscription.close();
    container.dispose();
    await tester.pump();
  });
  testWidgets('입장 권한 회수와 일시적 오류를 구분하고 서버 거절 뒤에는 자동 조회를 멈춘다', (tester) async {
    reads.page = _page(TicketSalesStatus.open);
    final base = await read(_concert.copyWith(performDate: '2026-12-08'));
    final provider = liveHomeDayEntryProvider(_concert.concertId);
    final subscription = container.listen(provider, (_, _) {});
    await tester.pump();
    reads.entryFailure = const NetworkException();
    await tester.pump(const Duration(seconds: 30));
    final temporary = base.withDayEntry(
      container.read(provider),
      const AsyncData(5),
    );
    expect(temporary.stats.map((stat) => stat.value), ['미확인', '5명', '미확인']);
    expect(temporary.canOpenEntry, isFalse);
    expect(temporary.canOpenTickets, isTrue);
    expect(temporary.notice, isNotNull);
    reads.entryFailure = const ApiException(statusCode: 403, code: 'AUTH_005');
    await tester.pump(const Duration(seconds: 30));
    final denied = base.withDayEntry(
      container.read(provider),
      const AsyncData(5),
    );
    expect(denied.accessLost, isTrue);
    expect(denied.canOpenTickets, isFalse);
    expect(denied.stats, isEmpty);
    await tester.pump(const Duration(minutes: 2));
    expect(reads.calls, ['ticket/78', 'entry/78', 'entry/78', 'entry/78']);
    subscription.close();
    container.dispose();
    await tester.pump();
  });
  for (final (quantities, count, expected) in [
    (<int>[], 0, '0명'),
    (<int>[], 1, '미확인'),
    ([0], 1, '미확인'),
    ([2, 4], 2, '6명'),
  ]) {
    testWidgets(
      '대기 신청 ${quantities.length}건, 수량 $quantities, 서버 $count건을 검증한다',
      (tester) async {
        reads.page = _page(TicketSalesStatus.open);
        reads.counts[LiveBookingStatus.paymentPending] = count;
        reads.pendingBookings
          ..clear()
          ..addAll([
            for (var i = 0; i < quantities.length; i++)
              _booking(i + 1, quantities[i]),
          ]);
        final base = await read(_concert.copyWith(performDate: '2026-12-08'));
        final provider = liveHomePendingQuantityProvider(_concert.concertId);
        final subscription = container.listen(provider, (_, _) {});
        await tester.pump();
        final operations = base.withDayEntry(
          container.read(liveHomeDayEntryProvider(_concert.concertId)),
          container.read(provider),
        );
        expect(operations.stats[1].value, expected);
        expect(operations.canOpenEntry, isTrue);
        expect(operations.notice != null, expected == '미확인');
        subscription.close();
        container.dispose();
        await tester.pump();
      },
    );
  }

  test('입장 완료가 확인 인원보다 큰 응답은 예정 인원만 미확인으로 표시한다', () async {
    reads.page = _page(TicketSalesStatus.open);
    final base = await read(_concert.copyWith(performDate: '2026-12-08'));
    final operations = base.withDayEntry(
      const AsyncData(
        LiveEntryStatus(
          confirmedCount: 2,
          enteredCount: 3,
          salesLimit: 10,
          overLimit: false,
        ),
      ),
      const AsyncData(0),
    );
    expect(operations.stats.map((stat) => stat.value), ['미확인', '0명', '3명']);
    expect(operations.canOpenEntry, isTrue);
    expect(operations.notice, isNotNull);
  });
  test('참여 권한을 잃으면 먼저 성공한 조회의 동작·수치도 노출하지 않는다', () async {
    reads.page = _page(TicketSalesStatus.open);
    reads.bookingFailure = const ApiException(
      statusCode: 403,
      code: 'AUTH_005',
    );
    final result = await read(_concert);
    expect(result.canOpenTickets, isFalse);
    expect(result.canOpenEntry, isFalse);
    expect(result.stats, isEmpty);
    expect(result.nextSchedule, isNull);
  });
  testWidgets('보이는 카드의 일정이 시작하면 해당 월에서 다음 일정을 다시 찾는다', (tester) async {
    reads.page = _page(TicketSalesStatus.open);
    final provider = liveHomeOperationsProvider((
      concert: _concert,
      today: _today,
    ));
    final subscription = container.listen(provider, (_, _) {});
    await tester.pump();
    expect(
      container.read(provider).requireValue.nextSchedule?.value,
      contains('남은 일정'),
    );
    now = now.add(const Duration(hours: 1));
    await tester.pump(const Duration(hours: 1));
    await tester.pump();
    expect(
      container.read(provider).requireValue.nextSchedule?.value,
      isNot(contains('남은 일정')),
    );
    expect(
      reads.calls.where((call) => call.startsWith('ticket/')),
      hasLength(2),
    );
    subscription.close();
    container.dispose();
    await tester.pump();
  });

  test('세션 폐기 후 늦은 티켓 응답으로 관객 명단을 추가 요청하지 않는다', () async {
    final pending = reads.pendingPage = Completer<LiveTicketPage?>();
    final provider = liveHomeOperationsProvider((
      concert: _concert,
      today: _today,
    ));
    final sub = container.listen(provider, (_, _) {});
    await container.pump();
    sub.close();
    await container.pump();
    pending.complete(_page(TicketSalesStatus.open));
    await container.pump();
    expect(reads.calls, ['ticket/78']);
  });
}
