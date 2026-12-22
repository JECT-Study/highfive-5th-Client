import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/error/app_exception.dart';
import '../features/performances/models/my_concert.dart';
import '../features/performances/presentation/providers/my_concerts_providers.dart';
import '../features/ticketing/models/live_booking.dart';
import '../features/ticketing/presentation/providers/booking_management_providers.dart';
import '../shared/widgets/app_icon.dart';
import '../shared/widgets/app_top_bar.dart';
import '../shared/widgets/error_view.dart';
import '../shared/widgets/loading_view.dart';

/// 티켓 신청 ID가 속한 내 공연. 없으면 null.
///
/// 티켓 취소·환불 알림은 신청 ID만 주고 서버에 신청 ID로 공연을 찾는 API가 없다.
/// 두 알림은 취소된 신청에만 오므로 내 공연의 취소 명단에서 찾는다.
/// 서버가 알림에 공연 ID를 함께 주면 이 조회와 화면을 지운다.
final _bookingConcertProvider = FutureProvider.autoDispose.family<int?, int>(
  (ref, bookingId) async {
    final concerts = ref.watch(myConcertsRepositoryProvider);
    final bookings = ref.watch(bookingManagementRepositoryProvider);
    Future<bool> hasBooking(MyConcert concert) async {
      try {
        final canceled = await bookings.list(
          concert.concertId,
          status: LiveBookingStatus.canceled,
        );
        return canceled.bookings.any((item) => item.bookingId == bookingId);
      } on ApiException catch (error) {
        // 티켓 페이지가 없거나 그사이 빠진 공연이다.
        if (error.statusCode == 403 || error.statusCode == 404) return false;
        rethrow;
      }
    }

    for (final type in MyConcertType.values) {
      for (var page = 1, more = true; more && ref.mounted; page++) {
        final result = await concerts.fetchPage(type, page: page);
        final found = (await Future.wait(result.items.map(hasBooking)))
            .indexOf(true);
        if (found >= 0) return result.items[found].concertId;
        more = result.hasNext;
      }
    }
    return null;
  },
  dependencies: [
    myConcertsRepositoryProvider,
    bookingManagementRepositoryProvider,
  ],
  retry: (_, _) => null,
);

/// 티켓 취소·환불 알림을 누르면 잠깐 보이는 화면. 공연을 찾으면 [onFound]로 그 공연을 연다.
class TicketBookingRedirect extends ConsumerWidget {
  const TicketBookingRedirect({
    super.key,
    required this.bookingId,
    required this.onFound,
    required this.onBack,
  });

  /// 주소의 신청 ID. null이면 주소가 잘못된 것으로 보고 요청 없이 안내한다.
  final int? bookingId;
  final ValueChanged<int> onFound;
  final VoidCallback onBack;

  static const missingKey = ValueKey('ticketBooking_missing');
  static const failureKey = ValueKey('ticketBooking_failure');

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppTopBar(
      title: '티켓 관리',
      leading: AppIconButton(
        icon: const AppIcon(AppIcons.arrowBack),
        tooltip: '뒤로',
        onPressed: onBack,
      ),
    ),
    body: SafeArea(
      top: false,
      child: switch (bookingId) {
        final id? => _body(context, ref, _bookingConcertProvider(id)),
        null => _missing(),
      },
    ),
  );

  Widget _body(
    BuildContext context,
    WidgetRef ref,
    FutureProvider<int?> provider,
  ) {
    ref.listen(provider, (_, next) {
      if (next.value case final concertId?
          when !next.isLoading && ModalRoute.isCurrentOf(context) != false) {
        onFound(concertId);
      }
    });
    return switch (ref.watch(provider)) {
      AsyncValue(isLoading: true) => const LoadingView(),
      AsyncValue(hasError: true) => ErrorView(
        key: failureKey,
        message: '신청이 있는 공연을 불러오지 못했어요. 다시 시도해 주세요.',
        actionLabel: '다시 시도',
        onAction: () => ref.invalidate(provider),
      ),
      AsyncValue(value: null) => _missing(),
      _ => const LoadingView(),
    };
  }

  Widget _missing() => ErrorView(
    key: missingKey,
    message: '이 신청이 있는 공연을 찾지 못했어요. 공연이 삭제됐거나 신청 페이지가 다시 만들어졌을 수 있어요.',
    actionLabel: '이전 화면으로',
    onAction: onBack,
  );
}
