import 'dart:async';

import 'package:highfive/features/schedules/data/repositories/schedule_repository.dart';
import 'package:highfive/features/schedules/models/concert_schedule.dart';
import 'package:highfive/features/schedules/models/schedule_draft.dart';
import 'package:highfive/features/schedules/models/schedule_failure.dart';
import 'package:highfive/features/schedules/models/schedule_place.dart';

/// 메모리에 일정을 두는 테스트용 저장소. 서버처럼 달마다 읽고, 등록·수정·삭제하면 [changes]로 알린다.
///
/// [myBands]는 서버가 채우는 내 참여 밴드다 (전체 공개 일정의 등록한 사람 팀).
/// 호출마다 다른 팀을 쓰려면 [create]·[update]에 `myBands`를 넘긴다.
class FakeScheduleRepository implements ScheduleRepository {
  FakeScheduleRepository({
    this.authorName = '조하은',
    this.myBands = const [],
    this.seedSamples = false,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final String authorName;
  final List<ScheduleBand> myBands;

  /// 공연마다 처음 읽을 때 다른 사람 예시 일정(이번 달 20일·25일)을 넣는다.
  final bool seedSamples;
  final DateTime Function() _clock;

  /// 읽은 달 (`fetchSchedules`의 month).
  final fetchedMonths = <DateTime>[];

  final _schedules = <int, List<ConcertSchedule>>{};
  final _changes = StreamController<int>.broadcast();
  var _nextId = 1;

  @override
  Stream<int> get changes => _changes.stream;

  @override
  Future<List<ConcertSchedule>> fetchSchedules(
    int concertId,
    DateTime month,
  ) async {
    fetchedMonths.add(month);
    return List.unmodifiable(
      _sorted([
        for (final schedule in _of(concertId))
          if (schedule.date.year == month.year &&
              schedule.date.month == month.month)
            schedule,
      ]),
    );
  }

  @override
  Future<ConcertSchedule> fetchSchedule(int concertId, int scheduleId) async =>
      _find(concertId, scheduleId) ??
      (throw const ScheduleFailure(ScheduleFailureReason.missing));

  @override
  Future<int> create(
    int concertId,
    ScheduleDraft draft, {
    List<ScheduleBand>? myBands,
  }) async {
    final scheduleId = _nextId++;
    _of(concertId).add(
      _apply(
        ConcertSchedule(
          scheduleId: scheduleId,
          concertId: concertId,
          title: '',
          type: draft.type!,
          date: draft.date!,
          visibility: draft.visibility!,
          authorName: authorName,
          isMine: true,
        ),
        draft,
        myBands ?? this.myBands,
      ),
    );
    _emit(concertId);
    return scheduleId;
  }

  @override
  Future<void> update(
    ConcertSchedule schedule,
    ScheduleDraft draft, {
    List<ScheduleBand>? myBands,
  }) async {
    final current = _mine(schedule);
    final list = _of(schedule.concertId);
    list[list.indexOf(current)] = _apply(
      current,
      draft,
      myBands ?? this.myBands,
    );
    _emit(schedule.concertId);
  }

  @override
  Future<void> delete(ConcertSchedule schedule) async {
    _of(schedule.concertId).remove(_mine(schedule));
    _emit(schedule.concertId);
  }

  void close() => _changes.close();

  /// 서버처럼 우리 팀 공개면 고른 내 팀을, 전체 공개면 내 참여 팀 전부를 등록한 사람 팀으로 둔다.
  ConcertSchedule _apply(
    ConcertSchedule schedule,
    ScheduleDraft draft,
    List<ScheduleBand> myBands,
  ) {
    final visibility = draft.visibility!;
    final chosen = [
      for (final band in myBands)
        if (draft.bandIds.contains(band.bandId)) band,
    ];
    final bands = visibility == ScheduleVisibility.team
        ? chosen
        : const <ScheduleBand>[];
    String? text(String value) => value.trim().isEmpty ? null : value.trim();
    return ConcertSchedule(
      scheduleId: schedule.scheduleId,
      concertId: schedule.concertId,
      title: draft.title.trim(),
      type: draft.type!,
      date: draft.date!,
      startTime: draft.startTime,
      endTime: draft.startTime == null ? null : draft.endTime,
      visibility: visibility,
      bands: bands,
      authorName: schedule.authorName,
      authorBands: visibility == ScheduleVisibility.team ? bands : myBands,
      isMine: schedule.isMine,
      place: text(draft.storedPlace),
      selectedPlace: SchedulePlace.fromStoredText(text(draft.storedPlace)),
      memo: text(draft.memo),
    );
  }

  ConcertSchedule _mine(ConcertSchedule schedule) {
    final current = _find(schedule.concertId, schedule.scheduleId);
    if (current == null) {
      throw const ScheduleFailure(ScheduleFailureReason.missing);
    }
    if (!current.isMine) {
      throw const ScheduleFailure(ScheduleFailureReason.forbidden);
    }
    return current;
  }

  ConcertSchedule? _find(int concertId, int scheduleId) =>
      _of(concertId)
          .where((schedule) => schedule.scheduleId == scheduleId)
          .firstOrNull;

  List<ConcertSchedule> _of(int concertId) => _schedules.putIfAbsent(
    concertId,
    () => seedSamples ? _samples(concertId) : [],
  );

  void _emit(int concertId) {
    if (!_changes.isClosed) _changes.add(concertId);
  }

  List<ConcertSchedule> _samples(int concertId) {
    final now = _clock();
    DateTime day(int value) => DateTime(now.year, now.month, value);
    return [
      ConcertSchedule(
        scheduleId: _nextId++,
        concertId: concertId,
        title: '[예시] 합동 리허설',
        type: ScheduleType.rehearsal,
        date: day(20),
        startTime: const ScheduleTime(14, 0),
        endTime: const ScheduleTime(17, 0),
        visibility: ScheduleVisibility.all,
        authorName: '다른 팀원',
        authorBands: const [ScheduleBand(bandId: 0, name: '오프비트')],
        isMine: false,
        place: '홍대 합주실 A룸',
        memo: '각 팀 셋리스트 순서대로 30분씩 맞춰봐요.\n앰프는 합주실 것 사용해요.',
      ),
      ConcertSchedule(
        scheduleId: _nextId++,
        concertId: concertId,
        title: '[예시] 포스터 시안 회의',
        type: ScheduleType.meeting,
        date: day(25),
        visibility: ScheduleVisibility.all,
        authorName: '다른 팀원',
        authorBands: const [ScheduleBand(bandId: 0, name: '오프비트')],
        isMine: false,
      ),
    ];
  }
}

/// 날짜 → 시작 시각(없으면 그날 맨 앞) → 등록 순 (서버 정렬과 같다).
List<ConcertSchedule> _sorted(List<ConcertSchedule> schedules) {
  int compare(ConcertSchedule a, ConcertSchedule b) {
    final byDate = a.date.compareTo(b.date);
    if (byDate != 0) return byDate;
    final byTime = switch ((a.startTime, b.startTime)) {
      (null, null) => 0,
      (null, _) => -1,
      (_, null) => 1,
      (final x?, final y?) => x.compareTo(y),
    };
    if (byTime != 0) return byTime;
    return a.scheduleId.compareTo(b.scheduleId);
  }

  return [...schedules]..sort(compare);
}
