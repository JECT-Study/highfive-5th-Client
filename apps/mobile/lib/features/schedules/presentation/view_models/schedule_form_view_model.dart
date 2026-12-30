import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/concert_schedule.dart';
import '../../models/schedule_draft.dart';
import '../../models/schedule_failure.dart';
import '../../models/schedule_place.dart';
import '../providers/schedule_providers.dart';

/// 일정 등록·수정 폼 상태. 입력값([draft])도 여기 둔다. 실패해도 지우지 않아 그대로 다시 보낼 수 있다.
class ScheduleFormState {
  const ScheduleFormState({
    this.draft = const ScheduleDraft(),
    this.submitting = false,
    this.failure,
    this.scheduleId,
  });

  final ScheduleDraft draft;

  /// 보내는 중. 버튼은 로딩으로 보이고 다시 눌리지 않는다.
  final bool submitting;

  /// 마지막 요청이 실패한 이유. 화면은 이 값이 생기면 안내를 띄운다.
  final ScheduleFailureReason? failure;

  /// 저장한 일정 ID. 생기면 화면이 닫힌다.
  final int? scheduleId;

  /// 다시 보낼 수 없다: 보내는 중이거나 이미 저장했다.
  bool get locked => submitting || scheduleId != null;

  /// 저장 버튼을 누를 수 있다. 필수 항목이 비면 누를 수 없다 (명세).
  bool get canSubmit => !locked && draft.canSubmit;
}

/// 일정 폼의 입력과 보내기. 등록과 수정은 처음 값과 [send]만 다르다.
/// 화면을 닫으면(로그아웃 포함) 버리고, 그 뒤에 도착한 응답은 반영하지 않는다.
abstract class ScheduleFormViewModel extends Notifier<ScheduleFormState> {
  ScheduleFormViewModel(this.concertId);

  final int concertId;
  Object? _lifetime;

  @protected
  ScheduleFormState startForm([ScheduleDraft draft = const ScheduleDraft()]) {
    _lifetime = Object();
    ref.onDispose(() => _lifetime = null);
    return ScheduleFormState(draft: draft);
  }

  /// 입력·시트·저장 콜백이 시작된 폼 수명과 저장소 세션을 고정한다.
  bool Function() captureForm() {
    final operation = ref;
    final lifetime = _lifetime;
    final repository = ref.read(scheduleRepositoryProvider);
    return () =>
        operation.mounted &&
        lifetime != null &&
        identical(lifetime, _lifetime) &&
        identical(repository, ref.read(scheduleRepositoryProvider));
  }

  /// 검증을 통과한 [draft]를 저장하고 일정 ID를 돌려준다.
  @protected
  Future<int> send(ScheduleDraft draft);

  /// 날짜 시트의 점 (QA 3216:57205): [month]에 이미 일정이 있는 날. 읽지 못하면 점 없이 둔다.
  Future<Set<DateTime>> scheduledDays(DateTime month) async {
    final repository = ref.read(scheduleRepositoryProvider);
    try {
      final schedules = await repository.fetchSchedules(concertId, month);
      return {for (final schedule in schedules) schedule.date};
    } catch (error) {
      if (kDebugMode) debugPrint('[ScheduleForm] 날짜 점 읽기 실패: $error');
      return const {};
    }
  }

  /// 이 공연의 내 팀. 화면은 [scheduleMemberProvider]를 읽은 뒤에만 폼을 보인다.
  List<ScheduleBand> get _myBands =>
      ref.read(scheduleMemberProvider(concertId)).value?.bands ?? const [];

  void _edit(ScheduleDraft Function(ScheduleDraft draft) change) {
    if (state.locked) return;
    state = ScheduleFormState(draft: change(state.draft));
  }

  void setTitle(String title) => _edit((draft) => draft.copyWith(title: title));

  void selectType(ScheduleType type) =>
      _edit((draft) => draft.copyWith(type: type));

  void setDate(DateTime date) => _edit(
    (draft) => draft.copyWith(date: DateTime(date.year, date.month, date.day)),
  );

  /// 시작 시각. null이면 시간을 지운다 (끝도 함께).
  void setStartTime(ScheduleTime? time) => _edit(
    (draft) => draft.copyWith(
      startTime: () => time,
      endTime: time == null ? () => null : null,
    ),
  );

  /// 끝 시각. null이면 끝만 지운다.
  void setEndTime(ScheduleTime? time) =>
      _edit((draft) => draft.copyWith(endTime: () => time));

  /// 공개 범위를 고른다. 우리 팀이고 내 팀이 하나면 그 팀을 고른 것으로 둔다.
  /// 두 팀이면 어느 팀 일정인지 화면에서 고른다 (명세). 전체 공개는 팀 선택을 지운다.
  void selectVisibility(ScheduleVisibility visibility) => _edit((draft) {
    final bands = _myBands;
    final mine = {for (final band in bands) band.bandId};
    return draft.copyWith(
      visibility: visibility,
      bandIds: switch (visibility) {
        ScheduleVisibility.all => const {},
        ScheduleVisibility.team when bands.length == 1 => mine,
        ScheduleVisibility.team => draft.bandIds.intersection(mine),
      },
    );
  });

  /// 우리 팀 공개의 팀을 켜거나 끈다. 둘 다 고를 수 있다.
  void toggleBand(int bandId) => _edit((draft) {
    final ids = {...draft.bandIds};
    if (!ids.remove(bandId)) ids.add(bandId);
    return draft.copyWith(bandIds: ids);
  });

  void setPlace(String place) =>
      _edit((draft) => draft.copyWith(place: place, selectedPlace: () => null));

  void selectPlace(SchedulePlace place) {
    if (place.coordinates == null || place.name.trim().isEmpty) return;
    _edit(
      (draft) =>
          draft.copyWith(place: place.name.trim(), selectedPlace: () => place),
    );
  }

  /// Notifier 객체가 재사용되는 invalidate도 새 폼 수명으로 구분한다.
  Future<bool> pickPlace(Future<SchedulePlace?> Function() pick) async {
    if (state.locked) return false;
    final current = captureForm();
    final previousPlace = state.draft.place;
    final selected = await pick();
    if (!current() ||
        state.locked ||
        state.draft.place != previousPlace ||
        selected == null ||
        selected.coordinates == null ||
        selected.name.trim().isEmpty) {
      return false;
    }
    selectPlace(selected);
    return true;
  }

  void setMemo(String memo) => _edit((draft) => draft.copyWith(memo: memo));

  /// 저장한다. 필수 항목이 비었거나 보내는 중이면 무시한다.
  Future<void> submit() async {
    if (!state.canSubmit) return;
    final current = captureForm();
    final draft = state.draft;
    state = ScheduleFormState(draft: draft, submitting: true);
    try {
      final scheduleId = await send(draft);
      // 화면을 닫았으면(로그아웃 포함) 늦은 응답은 버린다.
      if (!current()) return;
      state = ScheduleFormState(draft: draft, scheduleId: scheduleId);
    } on ScheduleFailure catch (failure) {
      if (!current()) return;
      if (kDebugMode) {
        debugPrint('[ScheduleForm] 저장 실패: ${failure.reason.name}');
      }
      state = ScheduleFormState(draft: draft, failure: failure.reason);
    } catch (_) {
      if (!current()) return;
      if (kDebugMode) debugPrint('[ScheduleForm] 저장 실패');
      state = ScheduleFormState(
        draft: draft,
        failure: ScheduleFailureReason.failed,
      );
    }
  }

  /// 실패 안내를 닫았다. 같은 실패로 안내를 다시 띄우지 않는다.
  void dismissFailure() {
    if (state.failure == null) return;
    state = ScheduleFormState(draft: state.draft);
  }
}

/// 공연 ID별 일정 등록.
final scheduleCreateProvider = NotifierProvider.autoDispose
    .family<ScheduleCreateViewModel, ScheduleFormState, int>(
      ScheduleCreateViewModel.new,
      dependencies: [scheduleRepositoryProvider, scheduleMemberProvider],
    );

class ScheduleCreateViewModel extends ScheduleFormViewModel {
  ScheduleCreateViewModel(super.concertId);

  @override
  ScheduleFormState build() => startForm();

  @override
  Future<int> send(ScheduleDraft draft) =>
      ref.read(scheduleRepositoryProvider).create(concertId, draft);
}

/// 일정별 수정. 처음 값은 [scheduleDetailProvider]가 읽은 일정이다.
/// 화면은 일정을 읽은 뒤에만 이 Provider를 쓴다.
final scheduleEditProvider = NotifierProvider.autoDispose
    .family<ScheduleEditViewModel, ScheduleFormState, ScheduleKey>(
      ScheduleEditViewModel.new,
      dependencies: [
        scheduleRepositoryProvider,
        scheduleMemberProvider,
        scheduleDetailProvider,
      ],
    );

class ScheduleEditViewModel extends ScheduleFormViewModel {
  ScheduleEditViewModel(this.key) : super(key.concertId);

  final ScheduleKey key;

  /// 처음 읽은 일정. 저장할 때 이 일정을 바꾼다.
  late ConcertSchedule _original;

  @override
  ScheduleFormState build() {
    _original = ref.read(scheduleDetailProvider(key)).requireValue;
    return startForm(ScheduleDraft.of(_original));
  }

  @override
  Future<int> send(ScheduleDraft draft) async {
    await ref.read(scheduleRepositoryProvider).update(_original, draft);
    return _original.scheduleId;
  }
}
