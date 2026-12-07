import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/error/app_exception.dart';
import '../features/entry/models/live_entry.dart';
import '../features/entry/presentation/providers/live_entry_providers.dart';

/// 홈에서 현재 보고 있는 당일 공연의 입장 현황만 갱신한다.
final liveHomeDayEntryProvider = NotifierProvider.autoDispose
    .family<LiveHomeDayEntry, AsyncValue<LiveEntryStatus>, int>(
      LiveHomeDayEntry.new,
      dependencies: [liveEntryRepositoryProvider],
    );

class LiveHomeDayEntry extends Notifier<AsyncValue<LiveEntryStatus>> {
  LiveHomeDayEntry(this.concertId);

  final int concertId;

  @override
  AsyncValue<LiveEntryStatus> build() {
    final scope = ref;
    final repository = ref.watch(liveEntryRepositoryProvider);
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
      final next = await AsyncValue.guard(() => repository.status(concertId));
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

    void start() {
      active = true;
      generation++;
      timer?.cancel();
      timer = Timer.periodic(
        const Duration(seconds: 30),
        (_) => unawaited(poll()),
      );
      scheduleMicrotask(poll);
    }

    void stop() {
      active = false;
      timer?.cancel();
    }

    ref.onCancel(stop);
    ref.onResume(start);
    ref.onDispose(stop);
    start();
    return const AsyncLoading();
  }
}
