import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/concert_schedule.dart';
import '../../models/schedule_draft.dart';
import '../../models/schedule_failure.dart';
import '../services/schedule_service.dart';

/// 공연 일정 읽기·쓰기 계약. 실패는 [ScheduleFailure]로 던진다.
abstract interface class ScheduleRepository {
  /// 일정이 바뀐 공연 ID. 목록·상세 화면이 듣고 다시 읽는다.
  Stream<int> get changes;

  /// 공연의 일정 전부 (날짜·시작 시각 순).
  Future<List<ConcertSchedule>> fetchSchedules(int concertId);

  /// 일정 한 건. 없으면 [ScheduleFailureReason.missing].
  Future<ConcertSchedule> fetchSchedule(int concertId, int scheduleId);

  /// [draft]로 일정을 등록하고 새 일정 ID를 돌려준다.
  /// [myBands]는 이 공연에서의 내 팀으로, 공개 대상·등록한 사람의 팀 이름을 보이는 데 쓴다.
  Future<int> create(
    int concertId,
    ScheduleDraft draft, {
    required List<ScheduleBand> myBands,
  });

  /// 내 일정을 [draft]로 통째로 바꾼다.
  Future<void> update(
    ConcertSchedule schedule,
    ScheduleDraft draft, {
    required List<ScheduleBand> myBands,
  });

  /// 내 일정을 지운다.
  Future<void> delete(ConcertSchedule schedule);
}

/// 일정을 이 로그인 세션 동안 앱이 기억한다. 일정 API가 아직 없어서다 (docs/api/concert-schedule.md).
///
/// 앱에서 등록한 일정만 보이고, [seedSamples]면 공연마다 처음 읽을 때 다른 사람 예시 일정을 넣는다(개발 빌드).
/// 서버 API가 생기면 이 클래스를 서버 호출로 바꾼다. 세션이 바뀌면 이 객체를 버린다.
class SessionScheduleRepository implements ScheduleRepository {
  SessionScheduleRepository(
    this._service, {
    this.seedSamples = false,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final ScheduleService _service;

  /// 다른 사람 예시 일정을 넣는다. 개발 빌드에서만 켠다.
  final bool seedSamples;
  final DateTime Function() _clock;

  final _schedules = <int, List<ConcertSchedule>>{};
  final _changes = StreamController<int>.broadcast();
  Future<String?>? _nickname;
  var _nextId = 1;

  @override
  Stream<int> get changes => _changes.stream;

  /// 세션이 끝나 버릴 때 부른다.
  void close() => _changes.close();

  @override
  Future<List<ConcertSchedule>> fetchSchedules(int concertId) async =>
      List.unmodifiable(_sorted(_of(concertId)));

  @override
  Future<ConcertSchedule> fetchSchedule(int concertId, int scheduleId) async =>
      _find(concertId, scheduleId) ??
      (throw const ScheduleFailure(ScheduleFailureReason.missing));

  @override
  Future<int> create(
    int concertId,
    ScheduleDraft draft, {
    required List<ScheduleBand> myBands,
  }) async {
    final authorName = await _authorName();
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
          authorBands: const [],
          isMine: true,
          createdAt: _clock(),
        ),
        draft,
        myBands,
      ),
    );
    _emit(concertId);
    return scheduleId;
  }

  @override
  Future<void> update(
    ConcertSchedule schedule,
    ScheduleDraft draft, {
    required List<ScheduleBand> myBands,
  }) async {
    final current = _mine(schedule);
    final list = _of(schedule.concertId);
    list[list.indexOf(current)] = _apply(current, draft, myBands);
    _emit(schedule.concertId);
  }

  @override
  Future<void> delete(ConcertSchedule schedule) async {
    _of(schedule.concertId).remove(_mine(schedule));
    _emit(schedule.concertId);
  }

  /// [draft]의 값으로 바꾼 일정. 우리 팀 공개면 고른 내 팀을, 아니면 빈 목록을 공개 대상으로 둔다.
  /// 등록한 사람의 팀은 우리 팀 공개면 고른 팀, 전체 공개면 이 공연의 내 팀 전부다.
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
      createdAt: schedule.createdAt,
      place: text(draft.place),
      address: text(draft.address),
      memo: text(draft.memo),
    );
  }

  /// 지금 남아 있는 내 일정. 없으면 missing, 남의 일정이면 forbidden.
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

  /// 닉네임은 세션에 한 번만 읽는다. 못 읽으면 "나"로 보이고 다음 등록 때 다시 읽는다.
  Future<String> _authorName() async {
    final pending = _nickname ??= _service.fetchMyNickname();
    try {
      return await pending ?? '나';
    } catch (error) {
      if (identical(_nickname, pending)) _nickname = null;
      if (kDebugMode) debugPrint('[ScheduleRepository] 닉네임 읽기 실패: $error');
      return '나';
    }
  }

  void _emit(int concertId) {
    if (!_changes.isClosed) _changes.add(concertId);
  }

  /// 이번 달의 다른 사람 예시 일정 (전체 공개). 상세에서 남의 일정(닫기만)을 확인할 때 쓴다.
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
        createdAt: day(1),
        place: '홍대 합주실 A룸',
        address: '서울 마포구 와우산로 00 지하 2층',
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
        createdAt: day(1),
      ),
    ];
  }
}

/// 날짜 → 시작 시각(없으면 그날 맨 앞) → 등록 순.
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
