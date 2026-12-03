import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/schedules/data/repositories/schedule_repository.dart';
import 'package:highfive/features/schedules/data/services/schedule_service.dart';
import 'package:highfive/features/schedules/models/concert_schedule.dart';
import 'package:highfive/features/schedules/models/schedule_draft.dart';
import 'package:highfive/features/schedules/models/schedule_failure.dart';

class _Service extends ScheduleService {
  _Service(this.respond) : super(Dio());

  final Future<String?> Function() respond;
  var calls = 0;

  @override
  Future<String?> fetchMyNickname() {
    calls++;
    return respond();
  }
}

const _bands = [
  ScheduleBand(bandId: 7, name: '소음공장'),
  ScheduleBand(bandId: 8, name: '오프비트'),
];

ScheduleDraft _draft({
  String title = '합동 리허설',
  ScheduleVisibility visibility = ScheduleVisibility.all,
  Set<int> bandIds = const {},
  DateTime? date,
  ScheduleTime? start,
}) => ScheduleDraft(
  title: '  $title ',
  type: ScheduleType.rehearsal,
  date: date ?? DateTime(2026, 10, 28),
  startTime: start,
  visibility: visibility,
  bandIds: bandIds,
  place: ' ',
  memo: '앰프는 합주실 것',
);

void main() {
  late _Service service;
  late SessionScheduleRepository repository;

  setUp(() {
    service = _Service(() async => '조하은');
    repository = SessionScheduleRepository(
      service,
      clock: () => DateTime(2026, 10, 2, 9),
    );
  });

  test('등록한 일정은 내 일정으로 보이고 빈 선택 항목은 null로 둔다', () async {
    final id = await repository.create(5, _draft(), myBands: _bands);
    final schedule = await repository.fetchSchedule(5, id);
    expect(schedule.title, '합동 리허설');
    expect(schedule.isMine, isTrue);
    expect(schedule.authorName, '조하은');
    expect(schedule.place, isNull);
    expect(schedule.memo, '앰프는 합주실 것');
    expect(schedule.createdAt, DateTime(2026, 10, 2, 9));
    // 전체 공개는 공개 대상 팀이 없고, 등록한 사람의 팀은 내 팀 전부다.
    expect(schedule.bands, isEmpty);
    expect(schedule.authorBands, _bands);
  });

  test('우리 팀 공개는 고른 팀만 공개 대상과 등록 팀으로 둔다', () async {
    final id = await repository.create(
      5,
      _draft(visibility: ScheduleVisibility.team, bandIds: {8}),
      myBands: _bands,
    );
    final schedule = await repository.fetchSchedule(5, id);
    expect(schedule.bands, [_bands[1]]);
    expect(schedule.authorBands, [_bands[1]]);
  });

  test('목록은 날짜·시작 시각 순이고 공연마다 따로다', () async {
    await repository.create(
      5,
      _draft(title: '늦은 회의', start: const ScheduleTime(19, 0)),
      myBands: _bands,
    );
    await repository.create(
      5,
      _draft(title: '이른 합주', start: const ScheduleTime(10, 0)),
      myBands: _bands,
    );
    await repository.create(
      5,
      _draft(title: '앞날', date: DateTime(2026, 10, 3)),
      myBands: _bands,
    );
    await repository.create(6, _draft(title: '다른 공연'), myBands: _bands);
    final titles = [
      for (final schedule in await repository.fetchSchedules(5)) schedule.title,
    ];
    expect(titles, ['앞날', '이른 합주', '늦은 회의']);
  });

  test('수정·삭제하면 바뀐 공연 ID를 알린다', () async {
    final changes = <int>[];
    repository.changes.listen(changes.add);
    final id = await repository.create(5, _draft(), myBands: _bands);
    final schedule = await repository.fetchSchedule(5, id);
    await repository.update(schedule, _draft(title: '수정함'), myBands: _bands);
    expect((await repository.fetchSchedule(5, id)).title, '수정함');
    await repository.delete(schedule);
    await expectLater(
      repository.fetchSchedule(5, id),
      throwsA(
        isA<ScheduleFailure>().having(
          (failure) => failure.reason,
          'reason',
          ScheduleFailureReason.missing,
        ),
      ),
    );
    await pumpEventQueue();
    expect(changes, [5, 5, 5]);
  });

  test('이미 지운 일정을 고치거나 지우면 missing', () async {
    final id = await repository.create(5, _draft(), myBands: _bands);
    final schedule = await repository.fetchSchedule(5, id);
    await repository.delete(schedule);
    expect(() => repository.delete(schedule), throwsA(isA<ScheduleFailure>()));
    expect(
      () => repository.update(schedule, _draft(), myBands: _bands),
      throwsA(isA<ScheduleFailure>()),
    );
  });

  test('예시 일정은 남의 일정이라 고치거나 지울 수 없다', () async {
    final seeded = SessionScheduleRepository(
      service,
      seedSamples: true,
      clock: () => DateTime(2026, 10, 2),
    );
    final samples = await seeded.fetchSchedules(5);
    expect(samples, isNotEmpty);
    expect(samples.every((schedule) => !schedule.isMine), isTrue);
    await expectLater(
      seeded.delete(samples.first),
      throwsA(
        isA<ScheduleFailure>().having(
          (failure) => failure.reason,
          'reason',
          ScheduleFailureReason.forbidden,
        ),
      ),
    );
  });

  test('닉네임은 한 번만 읽고, 못 읽으면 "나"로 두고 다음에 다시 읽는다', () async {
    final failing = _Service(() async => throw Exception('network'));
    final local = SessionScheduleRepository(failing);
    final first = await local.create(5, _draft(), myBands: _bands);
    expect((await local.fetchSchedule(5, first)).authorName, '나');
    await local.create(5, _draft(), myBands: _bands);
    expect(failing.calls, 2);

    await repository.create(5, _draft(), myBands: _bands);
    await repository.create(5, _draft(), myBands: _bands);
    expect(service.calls, 1);
  });
}
