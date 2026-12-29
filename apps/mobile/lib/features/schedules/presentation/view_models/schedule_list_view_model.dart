import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/concert_schedule.dart';
import '../providers/schedule_providers.dart';

/// 일정 탭 칩 (Figma 1372:5818 `전체`, 1742:17971 `우리 팀`).
enum ScheduleScope {
  /// 내가 볼 수 있는 일정 전부와 공연 날.
  all('전체'),

  /// 우리 팀에만 공개한 일정과 공연 날. 두 팀에 속하면 두 팀 것을 함께 보인다.
  team('우리 팀');

  const ScheduleScope(this.label);

  final String label;
}

/// 목록 한 줄: 일정 또는 공연 날.
class ScheduleListEntry {
  const ScheduleListEntry.schedule(ConcertSchedule this.schedule)
    : concertDay = null;

  const ScheduleListEntry.concertDay(ConcertDay this.concertDay)
    : schedule = null;

  final ConcertSchedule? schedule;
  final ConcertDay? concertDay;

  DateTime get date => schedule?.date ?? concertDay!.date;
  ScheduleTime? get startTime => schedule?.startTime ?? concertDay?.startTime;
}

class ScheduleListState {
  const ScheduleListState({
    required this.month,
    this.scope = ScheduleScope.all,
    this.schedules,
    this.loadFailed = false,
    this.concertDay,
    this.bands = const [],
  });

  /// 보고 있는 달의 1일.
  final DateTime month;
  final ScheduleScope scope;

  /// [month]의 일정. 그 달을 읽기 전에는 null.
  final List<ConcertSchedule>? schedules;

  /// 읽지 못했다. 화면은 다시 시도를 보인다.
  final bool loadFailed;
  final ConcertDay? concertDay;

  /// 이 공연에서 내가 속한 팀. 우리 팀 칩에서 공연 날 카드의 팀 태그로 쓴다.
  final List<ScheduleBand> bands;

  /// 두 팀이면 우리 팀 칩 아래 안내를 보인다.
  int get bandCount => bands.length;

  /// 이 달·칩에 보일 줄. 날짜 → 시작 시각(없으면 그날 맨 앞) 순.
  List<ScheduleListEntry> get entries {
    bool inMonth(DateTime date) =>
        date.year == month.year && date.month == month.month;
    final day = concertDay;
    final result = [
      // 공연 날은 두 칩 모두에 보인다 (QA 3216:56444·3216:56782).
      if (day != null && inMonth(day.date)) ScheduleListEntry.concertDay(day),
      for (final schedule in schedules ?? const <ConcertSchedule>[])
        if (inMonth(schedule.date) &&
            (scope == ScheduleScope.all ||
                schedule.visibility == ScheduleVisibility.team))
          ScheduleListEntry.schedule(schedule),
    ];
    // 공연 날은 같은 날·같은 시각의 일정보다 앞에 둔다 (sort는 같은 값의 순서를 지킨다).
    mergeSort(result, compare: _compare);
    return result;
  }

  ScheduleListState copyWith({
    DateTime? month,
    ScheduleScope? scope,
    List<ConcertSchedule>? Function()? schedules,
    bool? loadFailed,
    ConcertDay? Function()? concertDay,
    List<ScheduleBand>? bands,
  }) => ScheduleListState(
    month: month ?? this.month,
    scope: scope ?? this.scope,
    schedules: schedules == null ? this.schedules : schedules(),
    loadFailed: loadFailed ?? this.loadFailed,
    concertDay: concertDay == null ? this.concertDay : concertDay(),
    bands: bands ?? this.bands,
  );
}

int _compare(ScheduleListEntry a, ScheduleListEntry b) {
  final byDate = a.date.compareTo(b.date);
  if (byDate != 0) return byDate;
  return switch ((a.startTime, b.startTime)) {
    (null, null) => 0,
    (null, _) => -1,
    (_, null) => 1,
    (final x?, final y?) => x.compareTo(y),
  };
}

/// 공연 ID별 일정 탭. 탭을 떠나도(공연 페이지 안) 칩·달을 기억하고, 공연 페이지를 닫으면 버린다.
final scheduleListProvider = NotifierProvider.autoDispose
    .family<ScheduleListViewModel, ScheduleListState, int>(
      ScheduleListViewModel.new,
      dependencies: [
        scheduleRepositoryProvider,
        scheduleMemberProvider,
        scheduleClockProvider,
      ],
    );

/// 일정 탭의 칩·달 이동과 목록 읽기. 달마다 서버에서 읽고, 저장소가 바뀌었다고 알리면(등록·수정·삭제) 다시 읽는다.
/// 우리 팀 칩은 같은 목록에서 우리 팀 공개 일정만 고른다 (서버 `scope=TEAM`과 같은 결과라 요청을 더 보내지 않는다).
class ScheduleListViewModel extends Notifier<ScheduleListState> {
  ScheduleListViewModel(this.concertId);

  final int concertId;

  /// 마지막으로 보낸 읽기. 늦게 끝난 이전 읽기는 버린다.
  var _request = 0;

  @override
  ScheduleListState build() {
    final changes = ref
        .watch(scheduleRepositoryProvider)
        .changes
        .where((id) => id == concertId)
        .listen((_) => _load());
    ref.onDispose(changes.cancel);
    ref.listen(scheduleMemberProvider(concertId), (_, next) {
      if (next.value case final member?) {
        state = state.copyWith(
          concertDay: () => member.concertDay,
          bands: member.bands,
        );
      }
    });
    final now = ref.read(scheduleClockProvider)();
    final member = ref.read(scheduleMemberProvider(concertId)).value;
    Future.microtask(_load);
    return ScheduleListState(
      month: DateTime(now.year, now.month),
      concertDay: member?.concertDay,
      bands: member?.bands ?? const [],
    );
  }

  void selectScope(ScheduleScope scope) {
    if (state.scope == scope) return;
    state = state.copyWith(scope: scope);
  }

  void previousMonth() => _moveMonth(-1);

  void nextMonth() => _moveMonth(1);

  /// 달을 옮기고 그 달 일정을 읽는다. 읽는 동안은 이전 달 일정을 보이지 않는다.
  void _moveMonth(int delta) {
    state = state.copyWith(
      month: DateTime(state.month.year, state.month.month + delta),
      schedules: () => null,
      loadFailed: false,
    );
    _load();
  }

  /// 읽기 실패 뒤 다시 시도.
  Future<void> reload() {
    state = state.copyWith(loadFailed: false);
    return _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    final operation = ref;
    try {
      final schedules = await ref
          .read(scheduleRepositoryProvider)
          .fetchSchedules(concertId, state.month);
      if (!operation.mounted || request != _request) return;
      state = state.copyWith(schedules: () => schedules, loadFailed: false);
    } catch (error) {
      if (!operation.mounted || request != _request) return;
      if (kDebugMode) debugPrint('[ScheduleList] 읽기 실패: $error');
      state = state.copyWith(loadFailed: true);
    }
  }
}
