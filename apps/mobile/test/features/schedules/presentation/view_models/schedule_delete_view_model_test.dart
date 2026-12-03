import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/schedules/data/repositories/schedule_repository.dart';
import 'package:highfive/features/schedules/models/concert_schedule.dart';
import 'package:highfive/features/schedules/models/schedule_draft.dart';
import 'package:highfive/features/schedules/models/schedule_failure.dart';
import 'package:highfive/features/schedules/presentation/providers/schedule_providers.dart';
import 'package:highfive/features/schedules/presentation/view_models/schedule_delete_view_model.dart';

class _Schedules implements ScheduleRepository {
  Future<void> Function() respond = () async {};
  final deleted = <ConcertSchedule>[];

  @override
  Stream<int> get changes => const Stream.empty();

  @override
  Future<List<ConcertSchedule>> fetchSchedules(int concertId) async => [];

  @override
  Future<ConcertSchedule> fetchSchedule(int concertId, int scheduleId) =>
      throw UnimplementedError();

  @override
  Future<int> create(
    int concertId,
    ScheduleDraft draft, {
    required List<ScheduleBand> myBands,
  }) => throw UnimplementedError();

  @override
  Future<void> update(
    ConcertSchedule schedule,
    ScheduleDraft draft, {
    required List<ScheduleBand> myBands,
  }) => throw UnimplementedError();

  @override
  Future<void> delete(ConcertSchedule schedule) {
    deleted.add(schedule);
    return respond();
  }
}

final _schedule = ConcertSchedule(
  scheduleId: 3,
  concertId: 5,
  title: '합동 리허설',
  type: ScheduleType.rehearsal,
  date: DateTime(2026, 10, 28),
  visibility: ScheduleVisibility.all,
  authorName: '조하은',
  isMine: true,
  createdAt: DateTime(2026, 10, 2),
);

const _key = (concertId: 5, scheduleId: 3);

ProviderContainer _container(_Schedules schedules) {
  final container = ProviderContainer(
    overrides: [scheduleRepositoryProvider.overrideWithValue(schedules)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('지우면 deleted가 되고, 지우는 중 다시 눌러도 한 번만 보낸다', () async {
    final schedules = _Schedules();
    final pending = Completer<void>();
    schedules.respond = () => pending.future;
    final container = _container(schedules);
    container.listen(scheduleDeleteProvider(_key), (_, _) {});
    final viewModel = container.read(scheduleDeleteProvider(_key).notifier);

    final first = viewModel.delete(_schedule);
    expect(container.read(scheduleDeleteProvider(_key)).deleting, isTrue);
    await viewModel.delete(_schedule);
    pending.complete();
    await first;

    expect(schedules.deleted, hasLength(1));
    expect(container.read(scheduleDeleteProvider(_key)).deleted, isTrue);
    await viewModel.delete(_schedule);
    expect(schedules.deleted, hasLength(1));
  });

  test('실패하면 이유를 알리고, 안내를 닫으면 다시 지울 수 있다', () async {
    final schedules = _Schedules()
      ..respond = () async =>
          throw const ScheduleFailure(ScheduleFailureReason.forbidden);
    final container = _container(schedules);
    container.listen(scheduleDeleteProvider(_key), (_, _) {});
    final viewModel = container.read(scheduleDeleteProvider(_key).notifier);

    await viewModel.delete(_schedule);
    expect(
      container.read(scheduleDeleteProvider(_key)).failure,
      ScheduleFailureReason.forbidden,
    );
    viewModel.dismissFailure();
    schedules.respond = () async => throw Exception('network');
    await viewModel.delete(_schedule);
    expect(
      container.read(scheduleDeleteProvider(_key)).failure,
      ScheduleFailureReason.failed,
    );
    expect(schedules.deleted, hasLength(2));
  });

  test('화면을 닫은 뒤 도착한 응답은 버린다', () async {
    final schedules = _Schedules();
    final pending = Completer<void>();
    schedules.respond = () => pending.future;
    final container = _container(schedules);
    final subscription = container.listen(
      scheduleDeleteProvider(_key),
      (_, _) {},
    );
    final deleting = container
        .read(scheduleDeleteProvider(_key).notifier)
        .delete(_schedule);
    subscription.close();
    await pumpEventQueue();
    pending.complete();
    await deleting;
    container.listen(scheduleDeleteProvider(_key), (_, _) {});
    expect(container.read(scheduleDeleteProvider(_key)).deleted, isFalse);
  });
}
