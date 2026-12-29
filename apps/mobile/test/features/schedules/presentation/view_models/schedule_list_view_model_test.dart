import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/schedules/data/repositories/schedule_repository.dart';
import 'package:highfive/features/schedules/models/concert_schedule.dart';
import 'package:highfive/features/schedules/models/schedule_draft.dart';
import 'package:highfive/features/schedules/presentation/providers/schedule_providers.dart';
import 'package:highfive/features/schedules/presentation/view_models/schedule_list_view_model.dart';

/// 목록 읽기를 테스트가 정하는 저장소.
class _Schedules implements ScheduleRepository {
  _Schedules(this.respond);

  Future<List<ConcertSchedule>> Function() respond;
  final _changes = StreamController<int>.broadcast();
  var fetches = 0;
  final months = <DateTime>[];

  void changed(int concertId) => _changes.add(concertId);

  @override
  Stream<int> get changes => _changes.stream;

  @override
  Future<List<ConcertSchedule>> fetchSchedules(int concertId, DateTime month) {
    fetches++;
    months.add(month);
    return respond();
  }

  @override
  Future<ConcertSchedule> fetchSchedule(int concertId, int scheduleId) =>
      throw UnimplementedError();

  @override
  Future<int> create(int concertId, ScheduleDraft draft) =>
      throw UnimplementedError();

  @override
  Future<void> update(ConcertSchedule schedule, ScheduleDraft draft) =>
      throw UnimplementedError();

  @override
  Future<void> delete(ConcertSchedule schedule) => throw UnimplementedError();
}

ConcertSchedule _schedule(
  int id,
  DateTime date, {
  ScheduleVisibility visibility = ScheduleVisibility.all,
  ScheduleTime? start,
}) => ConcertSchedule(
  scheduleId: id,
  concertId: 5,
  title: '일정 $id',
  type: ScheduleType.practice,
  date: date,
  startTime: start,
  visibility: visibility,
  bands: visibility == ScheduleVisibility.team
      ? const [ScheduleBand(bandId: 7, name: '소음공장')]
      : const [],
  authorName: '조하은',
  isMine: true,
);

final _concertDay = ConcertDay(
  title: '소음공장 합동공연',
  date: DateTime(2026, 10, 12),
  startTime: const ScheduleTime(18, 0),
);

ProviderContainer _container(
  _Schedules schedules, {
  ScheduleMember member = const ScheduleMember(bands: []),
}) {
  final container = ProviderContainer(
    overrides: [
      scheduleRepositoryProvider.overrideWithValue(schedules),
      scheduleClockProvider.overrideWithValue(() => DateTime(2026, 10, 2)),
      scheduleMemberProvider.overrideWith((ref, concertId) async => member),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

List<int?> _ids(ScheduleListState state) => [
  for (final entry in state.entries) entry.schedule?.scheduleId,
];

void main() {
  test('지금 달부터 읽고, 공연 날을 날짜·시각 순으로 끼우며 달을 옮기면 그 달을 읽는다', () async {
    final schedules = _Schedules(
      () async => [
        _schedule(1, DateTime(2026, 10, 12), start: const ScheduleTime(19, 0)),
        _schedule(2, DateTime(2026, 10, 12), start: const ScheduleTime(10, 0)),
        _schedule(3, DateTime(2026, 10, 28)),
        _schedule(4, DateTime(2026, 11, 3)),
      ],
    );
    final container = _container(
      schedules,
      member: ScheduleMember(
        bands: const [ScheduleBand(bandId: 7, name: '소음공장')],
        concertDay: _concertDay,
      ),
    );
    container.listen(scheduleListProvider(5), (_, _) {});
    await container.read(scheduleMemberProvider(5).future);
    await pumpEventQueue();

    final state = container.read(scheduleListProvider(5));
    expect(state.month, DateTime(2026, 10));
    // null = 공연 날.
    expect(_ids(state), [2, null, 1, 3]);
    expect(state.bandCount, 1);

    container.read(scheduleListProvider(5).notifier).nextMonth();
    // 읽는 동안 이전 달 일정을 보이지 않는다.
    expect(container.read(scheduleListProvider(5)).schedules, isNull);
    await pumpEventQueue();
    expect(_ids(container.read(scheduleListProvider(5))), [4]);
    container.read(scheduleListProvider(5).notifier)
      ..previousMonth()
      ..previousMonth();
    await pumpEventQueue();
    final september = container.read(scheduleListProvider(5));
    expect(september.month, DateTime(2026, 9));
    expect(september.entries, isEmpty);
    expect(schedules.months, [
      DateTime(2026, 10),
      DateTime(2026, 11),
      DateTime(2026, 10),
      DateTime(2026, 9),
    ]);
  });

  test('우리 팀 칩은 우리 팀 공개 일정과 공연 날을 보인다', () async {
    final schedules = _Schedules(
      () async => [
        _schedule(1, DateTime(2026, 10, 5)),
        _schedule(
          2,
          DateTime(2026, 10, 6),
          visibility: ScheduleVisibility.team,
        ),
      ],
    );
    final container = _container(
      schedules,
      member: ScheduleMember(bands: const [], concertDay: _concertDay),
    );
    container.listen(scheduleListProvider(5), (_, _) {});
    await pumpEventQueue();
    container
        .read(scheduleListProvider(5).notifier)
        .selectScope(ScheduleScope.team);
    // null = 공연 날 (10.12).
    expect(_ids(container.read(scheduleListProvider(5))), [2, null]);
  });

  test('저장소가 이 공연이 바뀌었다고 알리면 다시 읽고, 다른 공연은 무시한다', () async {
    var rows = [_schedule(1, DateTime(2026, 10, 5))];
    final schedules = _Schedules(() async => rows);
    final container = _container(schedules);
    container.listen(scheduleListProvider(5), (_, _) {});
    await pumpEventQueue();
    expect(schedules.fetches, 1);

    rows = [...rows, _schedule(2, DateTime(2026, 10, 6))];
    schedules.changed(6);
    await pumpEventQueue();
    expect(schedules.fetches, 1);
    schedules.changed(5);
    await pumpEventQueue();
    expect(_ids(container.read(scheduleListProvider(5))), [1, 2]);
  });

  test('읽기에 실패하면 알리고, 다시 시도로 읽는다', () async {
    final schedules = _Schedules(() async => throw Exception('fail'));
    final container = _container(schedules);
    container.listen(scheduleListProvider(5), (_, _) {});
    await pumpEventQueue();
    expect(container.read(scheduleListProvider(5)).loadFailed, isTrue);
    expect(container.read(scheduleListProvider(5)).schedules, isNull);

    schedules.respond = () async => [_schedule(1, DateTime(2026, 10, 5))];
    await container.read(scheduleListProvider(5).notifier).reload();
    final state = container.read(scheduleListProvider(5));
    expect(state.loadFailed, isFalse);
    expect(_ids(state), [1]);
  });

  test('화면을 닫은 뒤 도착한 응답은 버린다', () async {
    final pending = Completer<List<ConcertSchedule>>();
    final schedules = _Schedules(() => pending.future);
    final container = _container(schedules);
    final subscription = container.listen(scheduleListProvider(5), (_, _) {});
    await pumpEventQueue();
    subscription.close();
    await pumpEventQueue();
    pending.complete([_schedule(1, DateTime(2026, 10, 5))]);
    await pumpEventQueue();
    // 다시 열면 새로 읽는다 (이전 응답이 새 상태에 섞이지 않는다).
    schedules.respond = () async => [];
    container.listen(scheduleListProvider(5), (_, _) {});
    await pumpEventQueue();
    expect(container.read(scheduleListProvider(5)).schedules, isEmpty);
  });
}
