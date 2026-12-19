import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/error/app_exception.dart';
import '../features/entry/models/live_entry.dart';
import '../features/entry/presentation/providers/live_entry_providers.dart';
import '../features/ticketing/models/live_booking.dart';
import '../features/ticketing/presentation/providers/booking_management_providers.dart';

/// 홈에서 현재 보고 있는 당일 공연의 입장 현황만 갱신한다.
final liveHomeDayEntryProvider = NotifierProvider.autoDispose
    .family<LiveHomeDayEntry, AsyncValue<LiveEntryStatus>, int>(
      LiveHomeDayEntry.new,
      dependencies: [liveEntryRepositoryProvider],
    );

class LiveHomeDayEntry extends _DayPoll<LiveEntryStatus> {
  LiveHomeDayEntry(super.concertId);

  @override
  Future<LiveEntryStatus> Function() request() {
    final repository = ref.watch(liveEntryRepositoryProvider);
    return () => repository.status(concertId);
  }
}

/// 입장 현황과 별도로 조회한다. 명단 응답이 늦어져도 QR 스캔은 바로 열 수 있다.
final liveHomePendingQuantityProvider = NotifierProvider.autoDispose
    .family<LiveHomePendingQuantity, AsyncValue<int>, int>(
      LiveHomePendingQuantity.new,
      dependencies: [
        bookingManagementRepositoryProvider,
        liveHomeDayEntryProvider,
      ],
    );

class LiveHomePendingQuantity extends _DayPoll<int> {
  LiveHomePendingQuantity(super.concertId);

  @override
  Future<int> Function()? request() {
    final blocked = ref.watch(
      liveHomeDayEntryProvider(concertId).select(
        (entry) => switch (entry.error) {
          ApiException(statusCode: 401 || 403 || 404) => true,
          _ => false,
        },
      ),
    );
    if (blocked) return null;
    final repository = ref.watch(bookingManagementRepositoryProvider);
    return () async {
      const pending = LiveBookingStatus.paymentPending;
      final list = await repository.list(concertId, status: pending);
      // counts는 건수다. 필터 결과가 빠진 경우 0명으로 오인하지 않는다.
      if (list.counts[pending] != list.bookings.length) {
        throw const FormatException('입금 대기 명단을 확인해 주세요.');
      }
      var total = 0;
      for (final booking in list.bookings) {
        if (booking.status != pending || booking.quantity <= 0) {
          throw const FormatException('입금 대기 매수를 확인해 주세요.');
        }
        total += booking.quantity;
      }
      return total;
    };
  }
}

abstract class _DayPoll<T> extends Notifier<AsyncValue<T>> {
  _DayPoll(this.concertId);

  final int concertId;

  Future<T> Function()? request();

  Future<void> Function()? _poll;

  // 수동 갱신도 주기 조회와 같은 중복 방지·세션 검사를 사용한다.
  Future<void> refresh() => _poll?.call() ?? Future.value();

  @override
  AsyncValue<T> build() {
    _poll = null;
    final scope = ref;
    final load = request();
    if (load == null) return const AsyncLoading();
    Timer? timer;
    var active = false;
    var reading = false;
    var generation = 0;

    // 백그라운드에서는 다음 프레임이 없어 위젯의 구독이 아직 살아 있을 수 있다.
    // 복귀 시 홈이 목록·권한을 새로 검증한 뒤 다시 구독한다.
    bool canPoll() {
      if (!scope.mounted || !active) return false;
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if (lifecycle == null || lifecycle == AppLifecycleState.resumed) {
        return true;
      }
      timer?.cancel();
      return false;
    }

    Future<void> poll() async {
      if (!canPoll() || reading) return;
      final observed = generation;
      reading = true;
      final next = await AsyncValue.guard(load);
      reading = false;
      if (!canPoll()) return;
      if (observed != generation) {
        // 다시 보일 때도 이전 조회가 끝나야 새 조회를 시작한다.
        unawaited(poll());
        return;
      }
      // 조회 중에는 기존 카드와 수치를 유지한다. 실패 응답은 이전 수치를 즉시 대체한다.
      if (next.error case ApiException(statusCode: 401 || 403 || 404)) {
        timer?.cancel();
      }
      state = next;
    }

    void schedule() {
      timer?.cancel();
      timer = Timer.periodic(
        const Duration(seconds: 30),
        (_) => unawaited(poll()),
      );
    }

    void start() {
      active = true;
      generation++;
      schedule();
    }

    void stop() {
      active = false;
      timer?.cancel();
    }

    _poll = () async {
      if (!canPoll()) return;
      if (timer?.isActive != true) schedule();
      await poll();
    };
    ref.onCancel(stop);
    ref.onResume(start);
    ref.onDispose(stop);
    start();
    scheduleMicrotask(poll);
    return const AsyncLoading();
  }
}
