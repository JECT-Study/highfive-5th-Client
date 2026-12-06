import 'dart:async';

import '../../../../core/error/app_exception.dart';
import '../../models/concert_schedule.dart';
import '../../models/schedule_draft.dart';
import '../../models/schedule_failure.dart';
import '../dto/schedule_dto.dart';
import '../services/schedule_service.dart';

/// 공연 일정 읽기·쓰기 계약. 실패는 [ScheduleFailure]로 던진다.
abstract interface class ScheduleRepository {
  /// 일정이 바뀐 공연 ID. 목록·상세 화면이 듣고 다시 읽는다.
  Stream<int> get changes;

  /// [month]가 속한 달의 내가 볼 수 있는 일정 (날짜 → 시작 시각(없으면 그날 맨 앞) → 등록 순).
  Future<List<ConcertSchedule>> fetchSchedules(int concertId, DateTime month);

  /// 일정 한 건. 없으면 [ScheduleFailureReason.missing].
  Future<ConcertSchedule> fetchSchedule(int concertId, int scheduleId);

  /// [draft]로 일정을 등록하고 새 일정 ID를 돌려준다. 날짜는 오늘 이후만 된다.
  Future<int> create(int concertId, ScheduleDraft draft);

  /// 내 일정을 [draft]로 통째로 바꾼다 (안 넣은 시간·장소·메모는 지워진다).
  Future<void> update(ConcertSchedule schedule, ScheduleDraft draft);

  /// 내 일정을 지운다.
  Future<void> delete(ConcertSchedule schedule);
}

/// 공연 일정 API (docs/api/concert-schedule.md). 서버 오류는 [ScheduleFailure]로 바꿔 던진다.
///
/// 캐시는 두지 않는다. 등록·수정·삭제가 끝나면 [changes]로 알려 열린 목록·상세가 다시 읽는다.
class RemoteScheduleRepository implements ScheduleRepository {
  RemoteScheduleRepository(this._service);

  final ScheduleService _service;
  final _changes = StreamController<int>.broadcast();

  @override
  Stream<int> get changes => _changes.stream;

  @override
  Future<List<ConcertSchedule>> fetchSchedules(int concertId, DateTime month) =>
      _guard(() async {
        final response = await _service.fetchMonth(
          concertId,
          scheduleYearMonth(month),
        );
        return List.unmodifiable([
          for (final schedule in response.schedules)
            schedule.toModel(concertId),
        ]);
      });

  @override
  Future<ConcertSchedule> fetchSchedule(int concertId, int scheduleId) =>
      _guard(() async => (await _service.fetch(scheduleId)).toModel(concertId));

  @override
  Future<int> create(int concertId, ScheduleDraft draft) => _guard(() async {
    final scheduleId = await _service.create(
      concertId,
      ScheduleWriteRequestDto.of(draft),
    );
    _emit(concertId);
    return scheduleId;
  });

  @override
  Future<void> update(ConcertSchedule schedule, ScheduleDraft draft) =>
      _guard(() async {
        await _service.update(
          schedule.scheduleId,
          ScheduleWriteRequestDto.of(draft),
        );
        _emit(schedule.concertId);
      });

  @override
  Future<void> delete(ConcertSchedule schedule) => _guard(() async {
    await _service.delete(schedule.scheduleId);
    _emit(schedule.concertId);
  });

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on AppException catch (error) {
      throw ScheduleFailure(_reasonOf(error));
    } on FormatException {
      throw const ScheduleFailure(ScheduleFailureReason.failed);
    }
  }

  /// 서버 오류 코드 → 실패 이유 (docs/api/concert-schedule.md "에러").
  /// 공연이 없어진 것(CONCERT_001)도 일정이 없는 것으로 본다. 화면은 안내 뒤 닫는다.
  static ScheduleFailureReason _reasonOf(AppException error) => switch (error) {
    ApiException(code: 'CONCERT_006' || 'CONCERT_001') =>
      ScheduleFailureReason.missing,
    ApiException(code: 'AUTH_005') => ScheduleFailureReason.forbidden,
    _ => ScheduleFailureReason.failed,
  };

  void _emit(int concertId) {
    if (!_changes.isClosed) _changes.add(concertId);
  }
}
