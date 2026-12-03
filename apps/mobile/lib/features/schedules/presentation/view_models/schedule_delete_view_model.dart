import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/concert_schedule.dart';
import '../../models/schedule_failure.dart';
import '../providers/schedule_providers.dart';

/// 일정 삭제 상태.
class ScheduleDeleteState {
  const ScheduleDeleteState({
    this.deleting = false,
    this.deleted = false,
    this.failure,
  });

  /// 지우는 중. 버튼은 로딩으로 보이고 다시 눌리지 않는다.
  final bool deleting;

  /// 지웠다. 화면이 닫힌다.
  final bool deleted;

  /// 마지막 요청이 실패한 이유. 화면은 이 값이 생기면 안내를 띄운다.
  final ScheduleFailureReason? failure;
}

/// 일정별 삭제 (Figma 삭제 확인 1702:15553 뒤). 등록한 본인만 지울 수 있고 최종 판단은 저장소(서버)가 한다.
final scheduleDeleteProvider = NotifierProvider.autoDispose
    .family<ScheduleDeleteViewModel, ScheduleDeleteState, ScheduleKey>(
      ScheduleDeleteViewModel.new,
      dependencies: [scheduleRepositoryProvider],
    );

class ScheduleDeleteViewModel extends Notifier<ScheduleDeleteState> {
  ScheduleDeleteViewModel(this.key);

  final ScheduleKey key;

  @override
  ScheduleDeleteState build() => const ScheduleDeleteState();

  /// [schedule]을 지운다. 지우는 중이거나 이미 지웠으면 무시한다.
  Future<void> delete(ConcertSchedule schedule) async {
    if (state.deleting || state.deleted) return;
    state = const ScheduleDeleteState(deleting: true);
    final operation = ref;
    try {
      await ref.read(scheduleRepositoryProvider).delete(schedule);
      // 화면을 닫았으면(로그아웃 포함) 늦은 응답은 버린다.
      if (!operation.mounted) return;
      state = const ScheduleDeleteState(deleted: true);
    } on ScheduleFailure catch (failure) {
      if (!operation.mounted) return;
      if (kDebugMode) debugPrint('[ScheduleDelete] 삭제 실패: $failure');
      state = ScheduleDeleteState(failure: failure.reason);
    } catch (error) {
      if (!operation.mounted) return;
      if (kDebugMode) debugPrint('[ScheduleDelete] 삭제 실패: $error');
      state = const ScheduleDeleteState(failure: ScheduleFailureReason.failed);
    }
  }

  /// 실패 안내를 닫았다.
  void dismissFailure() {
    if (state.failure == null) return;
    state = const ScheduleDeleteState();
  }
}
