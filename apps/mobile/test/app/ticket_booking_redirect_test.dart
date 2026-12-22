import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/app/ticket_booking_redirect.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/notifications/models/app_notification.dart';
import 'package:highfive/features/performances/data/repositories/my_concerts_repository.dart';
import 'package:highfive/features/performances/models/concert_status.dart';
import 'package:highfive/features/performances/models/my_concert.dart';
import 'package:highfive/features/performances/presentation/providers/my_concerts_providers.dart';
import 'package:highfive/features/ticketing/data/repositories/booking_management_repository.dart';
import 'package:highfive/features/ticketing/models/live_booking.dart';
import 'package:highfive/features/ticketing/presentation/providers/booking_management_providers.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/error_view.dart';

/// 분류별 공연 ID를 한 페이지에 하나씩 준다.
class _Concerts implements MyConcertsRepository {
  _Concerts(this.pages);

  final Map<MyConcertType, List<int>> pages;
  Object? error;

  @override
  Future<MyConcertPage> fetchPage(
    MyConcertType type, {
    required int page,
  }) async {
    if (error case final error?) throw error;
    final ids = pages[type] ?? const [];
    return (
      items: [
        for (final id in ids.skip(page - 1).take(1))
          MyConcert(
            concertId: id,
            title: '공연 $id',
            status: ConcertStatus.selling,
            performDate: null,
            startTime: null,
            area: null,
            isHost: true,
            posterImageUrl: null,
          ),
      ],
      hasNext: ids.length > page,
    );
  }
}

/// 공연 ID → 취소된 신청 ID. 표에 없는 공연은 티켓 페이지가 없다(404).
class _Bookings implements BookingManagementRepository {
  _Bookings(this.canceled);

  final Map<int, List<int>> canceled;
  final requests = <(int, LiveBookingStatus?)>[];

  @override
  Future<LiveBookingList> list(
    int concertId, {
    LiveBookingStatus? status,
    String keyword = '',
  }) async {
    requests.add((concertId, status));
    final ids = canceled[concertId];
    if (ids == null) {
      throw const ApiException(statusCode: 404, code: 'TICKET_001');
    }
    return LiveBookingList(
      counts: const {},
      canManagePayment: true,
      canViewPhone: false,
      bookings: [
        for (final id in ids)
          LiveBooking(
            bookingId: id,
            name: '관객',
            phoneLast4: '0000',
            status: LiveBookingStatus.canceled,
            quantity: 1,
            depositorName: '관객',
            amount: 0,
            payType: LiveBookingPayType.online,
            appliedAt: DateTime.utc(2026, 12),
          ),
      ],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Concerts concerts;
  late _Bookings bookings;
  late List<int> opened;
  late int backs;

  setUp(() {
    concerts = _Concerts({
      MyConcertType.ongoing: [11, 12],
      MyConcertType.past: [13],
    });
    bookings = _Bookings({
      12: [70],
      13: [71, 72],
    });
    opened = [];
    backs = 0;
  });

  Future<void> open(WidgetTester tester, int? bookingId) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          myConcertsRepositoryProvider.overrideWithValue(concerts),
          bookingManagementRepositoryProvider.overrideWithValue(bookings),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: TicketBookingRedirect(
            bookingId: bookingId,
            onFound: opened.add,
            onBack: () => backs++,
          ),
        ),
      ),
    );
    // 공연을 찾은 뒤에는 화면이 바뀔 때까지 로딩을 그려 pumpAndSettle이 끝나지 않는다.
    for (var i = 0; i < 12; i++) {
      await tester.pump();
    }
  }

  for (final (bookingId, concertId) in [(70, 12), (72, 13)]) {
    testWidgets('신청 $bookingId가 취소된 공연 $concertId를 한 번만 연다', (tester) async {
      await open(tester, bookingId);
      expect(opened, [concertId]);
      // 관객 정보를 필요 이상 받지 않게 취소된 신청만 묻는다.
      expect(bookings.requests.map((request) => request.$2).toSet(), {
        LiveBookingStatus.canceled,
      });
      if (concertId == 12) {
        expect(
          bookings.requests.map((request) => request.$1),
          isNot(contains(13)),
          reason: '찾은 뒤에는 지난 공연을 더 묻지 않는다',
        );
      }
    });
  }

  testWidgets('어느 공연에도 없으면 안내하고 이전 화면으로 돌아갈 수 있다', (tester) async {
    await open(tester, 99);
    expect(opened, isEmpty);
    final missing = find.byKey(TicketBookingRedirect.missingKey);
    expect(missing, findsOneWidget);
    tester.widget<ErrorView>(missing).onAction();
    expect(backs, 1);
  });

  testWidgets('조회가 실패하면 공연이 없다고 하지 않고 다시 시도하게 한다', (tester) async {
    concerts.error = const NetworkException();
    await open(tester, 70);
    final failure = find.byKey(TicketBookingRedirect.failureKey);
    expect(failure, findsOneWidget);
    expect(find.byKey(TicketBookingRedirect.missingKey), findsNothing);

    concerts.error = null;
    tester.widget<ErrorView>(failure).onAction();
    for (var i = 0; i < 12; i++) {
      await tester.pump();
    }
    expect(opened, [12]);
  });

  testWidgets('주소의 신청 ID가 잘못됐으면 요청 없이 안내한다', (tester) async {
    await open(tester, null);
    expect(find.byKey(TicketBookingRedirect.missingKey), findsOneWidget);
    expect(bookings.requests, isEmpty);
  });

  test('알림 대상은 종류마다 맞는 화면을 연다', () {
    expect(
      {
        for (final type in NotificationTargetType.values)
          type: notificationTargetPath((type: type, id: 7)),
      },
      {
        NotificationTargetType.band: AppRoutes.bandOf('7'),
        NotificationTargetType.chatRoom: AppRoutes.chatRoomOf('7'),
        NotificationTargetType.concert: AppRoutes.showOf('7'),
        NotificationTargetType.concertFeed: '/shows/7?tab=feed',
        NotificationTargetType.concertSchedule: '/shows/7?tab=schedule',
        NotificationTargetType.concertTickets: '/shows/7?tab=tickets',
        NotificationTargetType.ticketApplication: AppRoutes.ticketBookingOf(
          '7',
        ),
      },
    );
  });
}
