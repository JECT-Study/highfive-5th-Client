import 'dart:async';

import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/error/app_exception.dart';
import '../features/entry/models/live_entry.dart';
import '../features/lineup/presentation/providers/lineup_providers.dart';
import '../features/performances/models/concert_access.dart';
import '../features/performances/models/concert_status.dart';
import '../features/performances/models/my_concert.dart';
import '../features/performances/models/recruitment_status.dart';
import '../features/performances/presentation/providers/concert_detail_providers.dart';
import '../features/performances/presentation/providers/my_concerts_providers.dart';
import '../features/schedules/models/concert_schedule.dart';
import '../features/schedules/models/schedule_failure.dart';
import '../features/schedules/presentation/providers/schedule_providers.dart';
import '../features/ticketing/models/live_booking.dart';
import '../features/ticketing/models/ticket_sales_status.dart';
import '../features/ticketing/presentation/providers/booking_management_providers.dart';
import '../features/ticketing/presentation/providers/live_ticket_page_providers.dart';
import '../shared/utils/date_format.dart';
import '../shared/widgets/home/home_show_card.dart';

export 'live_home_day_entry.dart'
    show liveHomeDayEntryProvider, liveHomePendingQuantityProvider;

/// 홈에 표시할 정보만 남긴다. 명단·계좌·전화번호와 티켓 공유용 slug는 보관하지 않는다.
class LiveHomeOperations {
  const LiveHomeOperations({
    required this.type,
    required this.statusLabel,
    this.bands = const [],
    this.teamCount,
    this.recruiting = false,
    this.stats = const [],
    this.nextSchedule,
    this.canOpenTickets = false,
    this.canOpenEntry = false,
    this.needsDayEntry = false,
    this.highlightSales = false,
    this.salesStatus,
    this.accessLost = false,
    this.exceededSalesLimit,
    this.notice,
  });

  final HomeShowCardType type;
  final String statusLabel;
  final List<HomeShowBand> bands;
  final int? teamCount;
  final bool recruiting;
  final List<HomeShowStat> stats;
  final HomeShowStat? nextSchedule;
  final bool canOpenTickets;
  final bool canOpenEntry;
  final bool needsDayEntry;
  // 요약 카드의 판매 강조와 공연 당일의 QR 사용 조건은 다르다.
  final bool highlightSales;
  final TicketSalesStatus? salesStatus;
  final bool accessLost;
  final int? exceededSalesLimit;
  final String? notice;

  LiveHomeOperations withDayEntry(
    AsyncValue<LiveEntryStatus> entry,
    AsyncValue<int> pending,
  ) {
    if (!needsDayEntry) return this;
    if (_lostAccess(entry.error) || _concertUnavailable(pending.error)) {
      return _unavailable;
    }
    if (_ticketMissing(entry.error) || _ticketMissing(pending.error)) {
      return _dayWithoutTickets;
    }
    final verified = entry.asData?.value;
    final expected = verified == null
        ? null
        : verified.confirmedCount - verified.enteredCount;
    final notices = [
      if (entry.hasError)
        '입장 현황을 불러오지 못했어요.'
      else if (expected != null && expected < 0)
        '입장 예정 인원을 확인할 수 없어요.',
      if (pending.hasError)
        switch (pending.error) {
          ApiException(statusCode: 403) => '입금 대기를 조회할 권한이 없어요.',
          _ => '입금 대기 인원을 불러오지 못했어요.',
        },
    ];
    return LiveHomeOperations(
      type: type,
      statusLabel: statusLabel,
      needsDayEntry: true,
      salesStatus: salesStatus,
      canOpenTickets: canOpenTickets,
      canOpenEntry: verified != null,
      stats: [
        (label: '입장 예정', value: _headcount(expected, loading: entry.isLoading)),
        (
          label: '입금 대기',
          value: _headcount(pending.asData?.value, loading: pending.isLoading),
        ),
        (
          label: '입장 완료',
          value: _headcount(verified?.enteredCount, loading: entry.isLoading),
        ),
      ],
      exceededSalesLimit: verified?.overLimit == true
          ? verified!.salesLimit
          : null,
      notice: notices.isEmpty ? null : notices.join(' '),
    );
  }
}

String _headcount(int? value, {required bool loading}) {
  if (value != null && value >= 0) return '$value명';
  return loading ? '확인 중' : '미확인';
}

typedef LiveHomeQuery = ({MyConcert concert, DateTime today});

/// 선택된 공연 하나만 읽는다. [LiveHomeQuery.today]는 KST 달력 날짜다.
final liveHomeOperationsProvider = FutureProvider.autoDispose
    .family<LiveHomeOperations, LiveHomeQuery>(
      _load,
      retry: (_, _) => null,
      dependencies: [
        liveTicketPageRepositoryProvider,
        lineupRepositoryProvider,
        concertRepositoryProvider,
        bookingManagementRepositoryProvider,
        scheduleRepositoryProvider,
        myConcertsClockProvider,
      ],
    );

const _unavailable = LiveHomeOperations(
  type: HomeShowCardType.summary,
  statusLabel: '운영 정보 확인 필요',
  accessLost: true,
  notice: '이 공연의 운영 정보를 열 수 없어요.',
);

const _dayWithoutTickets = LiveHomeOperations(
  type: HomeShowCardType.dDay,
  statusLabel: '공연 당일 · 티켓 미개설',
  canOpenTickets: true,
);

bool _lostAccess(Object? error) =>
    _concertUnavailable(error) ||
    (error is ApiException && error.statusCode == 403);

// 명단의 403은 명단 접근 거절만 확정한다. 입장 권한은 입장 현황 응답을 따른다.
bool _concertUnavailable(Object? error) => switch (error) {
  ApiException(statusCode: 401) ||
  ApiException(statusCode: 404, code: 'CONCERT_001') => true,
  _ => false,
};

// 월간 GET은 빈 달에 200을 반환한다. 이 호출의 missing은 CONCERT_001(공연 삭제)이다.
// CONCERT_006(일정 한 건 삭제)은 개별 일정 조회에서만 발생한다.
bool _lostMonthlyAccess(Object? error) =>
    error is ScheduleFailure && error.reason != ScheduleFailureReason.failed;

bool _ticketMissing(Object? error) =>
    error is ApiException &&
    error.statusCode == 404 &&
    error.code == 'TICKET_001';

Future<LiveHomeOperations> _load(Ref ref, LiveHomeQuery query) async {
  final id = query.concert.concertId;
  final day = daysUntilLocalDate(query.concert.performDate, query.today) == 0;
  final clock = ref.watch(myConcertsClockProvider);
  final tickets = ref.watch(liveTicketPageRepositoryProvider);
  final requestedAt = clock();
  final ticket = await AsyncValue.guard(() => tickets.fetch(id));
  // 이전 계정·선택에서 끝난 첫 GET으로 후속 요청을 시작하지 않는다.
  if (!ref.mounted || _lostAccess(ticket.error)) return _unavailable;
  final page = ticket.requireValue;
  if (page == null) {
    if (day) {
      return _dayWithoutTickets;
    }
    final lineups = ref.watch(lineupRepositoryProvider);
    final concerts = ref.watch(concertRepositoryProvider);
    final (lineup, detail) = await (
      AsyncValue.guard(() => lineups.getLineup(id)),
      AsyncValue.guard(() => concerts.fetchDetail(id)),
    ).wait;
    final concert = detail.value;
    if (!ref.mounted ||
        _lostAccess(lineup.error) ||
        _lostAccess(detail.error) ||
        (concert != null &&
            (concert.concertId != id || concert.myBandIds.isEmpty))) {
      return _unavailable;
    }
    // 주최 밴드 소속만으로 개설 권한을 추정하지 않는다. 빈자리는 서버가 계산한다.
    return LiveHomeOperations(
      type: HomeShowCardType.ticket,
      // 티켓 페이지가 없으면 판매 이력이 없다. 목록 상태가 판매 중이어도 판매 전으로 표시한다.
      statusLabel: '티켓 판매 전',
      canOpenTickets: concert != null && ConcertAccess(concert).canManage,
      teamCount: lineup.value?.teams.length,
      recruiting:
          (lineup.value?.emptySlotCount ?? 0) > 0 &&
          (concert?.status == ConcertStatus.recruiting ||
              concert?.status == ConcertStatus.preparing) &&
          concert?.recruitment?.status == RecruitmentStatus.recruiting,
      bands: [
        if (lineup.value case final result?)
          for (final team in result.teams)
            (
              name: team.band.name,
              image: switch (team.band.profileImageUrl) {
                final String url when url.trim().isNotEmpty => NetworkImage(
                  url,
                ),
                _ => null,
              },
            ),
      ],
      notice: detail.hasError
          ? '운영 정보를 불러오지 못했어요.'
          : lineup.hasError
          ? '참여 밴드를 불러오지 못했어요.'
          : null,
    );
  }

  final status = switch (page.status) {
    TicketSalesStatus.open => '티켓 판매 중',
    TicketSalesStatus.paused => '판매 일시중지',
    TicketSalesStatus.closed => '판매 마감',
  };
  if (page.status != TicketSalesStatus.closed) {
    // 조회 도중 마감 시각을 넘었으면 곧바로 서버 상태를 다시 확인한다.
    if (page.autoClosesAt.isAfter(requestedAt)) {
      _refreshAt(ref, page.autoClosesAt, clock());
    }
  }
  if (day) {
    return LiveHomeOperations(
      type: HomeShowCardType.dDay,
      statusLabel: '공연 당일',
      canOpenTickets: true,
      needsDayEntry: true,
      salesStatus: page.status,
    );
  }

  final bookings = ref.watch(bookingManagementRepositoryProvider);
  final schedules = ref.watch(scheduleRepositoryProvider);
  final lineups = ref.watch(lineupRepositoryProvider);
  final (counts, month, lineup) = await (
    AsyncValue.guard(() async {
      // 필터와 관계없이 counts는 전체 상태별 건수다. 전체 관객 명단은 요청하지 않는다.
      final list = await bookings.list(
        id,
        status: LiveBookingStatus.paymentPending,
      );
      return _bookingStats(list.counts);
    }),
    AsyncValue.guard(() => schedules.fetchSchedules(id, query.today)),
    AsyncValue.guard(() => lineups.getLineup(id)),
  ).wait;
  if (!ref.mounted ||
      _lostAccess(counts.error) ||
      _lostAccess(lineup.error) ||
      _lostMonthlyAccess(month.error)) {
    return _unavailable;
  }
  final now = clock();
  final schedule = _nextSchedule(month.value ?? [], now);
  if (schedule != null) _refreshAt(ref, _scheduleStart(schedule), now);
  return LiveHomeOperations(
    type: HomeShowCardType.summary,
    statusLabel: _ticketMissing(counts.error) ? '티켓 미개설' : status,
    highlightSales:
        !_ticketMissing(counts.error) && page.status == TicketSalesStatus.open,
    canOpenTickets: true,
    teamCount: lineup.value?.teams.length,
    stats: counts.value ?? const [],
    nextSchedule: month.hasError
        ? null
        : (
            label: '다음 일정',
            value: schedule == null
                ? '일정 없음'
                : '${schedule.date.month.toString().padLeft(2, '0')}.'
                      '${schedule.date.day.toString().padLeft(2, '0')} ${schedule.title}',
          ),
    notice: switch ((counts.hasError, month.hasError)) {
      (true, true) => '신청 현황과 일정을 불러오지 못했어요.',
      (true, false) => '신청 현황을 불러오지 못했어요.',
      (false, true) => '일정을 불러오지 못했어요.',
      (false, false) => null,
    },
  );
}

List<HomeShowStat> _bookingStats(Map<LiveBookingStatus, int> counts) {
  // 서버는 신청이 없는 상태도 0으로 내려준다. 누락·음수는 조회 실패로 처리한다.
  var applications = 0;
  for (final status in LiveBookingStatus.values) {
    if (status == LiveBookingStatus.canceled) continue;
    final count = counts[status];
    if (count == null || count < 0) throw const FormatException('신청 건수 누락');
    applications += count;
  }
  return [
    (label: '신청', value: '$applications'),
    (label: '입금 대기', value: '${counts[LiveBookingStatus.paymentPending]}'),
  ];
}

const _koreaOffset = Duration(hours: 9);

DateTime? _scheduleStart(ConcertSchedule item) {
  final date = item.date;
  final time = item.startTime;
  if (time == null) return null;
  return DateTime.utc(
    date.year,
    date.month,
    date.day,
    time.hour,
    time.minute,
  ).subtract(_koreaOffset);
}

ConcertSchedule? _nextSchedule(List<ConcertSchedule> month, DateTime now) {
  final local = now.toUtc().add(_koreaOffset);
  final today = DateTime.utc(local.year, local.month, local.day);
  // API 순서는 날짜, 시작 시각, 등록 순서다. 시각 미정인 일정은 그날까지 보인다.
  for (final item in month) {
    final date = item.date;
    final start = _scheduleStart(item);
    if (start != null) {
      if (start.isAfter(now)) return item;
    } else if (!DateTime.utc(date.year, date.month, date.day).isBefore(today)) {
      return item;
    }
  }
  return null;
}

void _refreshAt(Ref ref, DateTime? time, DateTime now) {
  if (time == null) return;
  final timer = Timer(time.difference(now), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
}
