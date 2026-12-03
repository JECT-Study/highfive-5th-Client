import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/schedules/data/repositories/schedule_repository.dart';
import 'package:highfive/features/schedules/data/services/schedule_service.dart';
import 'package:highfive/features/schedules/models/concert_schedule.dart';
import 'package:highfive/features/schedules/models/schedule_draft.dart';
import 'package:highfive/features/schedules/models/schedule_failure.dart';
import 'package:highfive/features/schedules/presentation/providers/schedule_providers.dart';
import 'package:highfive/features/schedules/presentation/view_models/schedule_form_view_model.dart';
import 'package:highfive/features/schedules/presentation/view_models/schedule_list_view_model.dart';

/// 저장 요청. [respond]가 저장과 응답을 흉내 낸다.
class _Schedules implements ScheduleRepository {
  _Schedules({this.existing});

  Future<int> Function() respond = () async => 41;
  final ConcertSchedule? existing;
  final created = <(int, ScheduleDraft, List<ScheduleBand>)>[];
  final updated = <(ConcertSchedule, ScheduleDraft)>[];

  @override
  Stream<int> get changes => const Stream.empty();

  @override
  Future<List<ConcertSchedule>> fetchSchedules(int concertId) async => [];

  @override
  Future<ConcertSchedule> fetchSchedule(int concertId, int scheduleId) async =>
      existing!;

  @override
  Future<int> create(
    int concertId,
    ScheduleDraft draft, {
    required List<ScheduleBand> myBands,
  }) {
    created.add((concertId, draft, myBands));
    return respond();
  }

  @override
  Future<void> update(
    ConcertSchedule schedule,
    ScheduleDraft draft, {
    required List<ScheduleBand> myBands,
  }) async {
    updated.add((schedule, draft));
    await respond();
  }

  @override
  Future<void> delete(ConcertSchedule schedule) => throw UnimplementedError();
}

const _soeum = ScheduleBand(bandId: 7, name: '소음공장');
const _offbeat = ScheduleBand(bandId: 8, name: '오프비트');

Future<ProviderContainer> _container(
  _Schedules schedules, {
  List<ScheduleBand> bands = const [_soeum, _offbeat],
}) async {
  final container = ProviderContainer(
    overrides: [
      scheduleRepositoryProvider.overrideWithValue(schedules),
      scheduleMemberProvider.overrideWith(
        (ref, concertId) async => ScheduleMember(bands: bands),
      ),
    ],
  );
  addTearDown(container.dispose);
  container.listen(scheduleMemberProvider(5), (_, _) {});
  await container.read(scheduleMemberProvider(5).future);
  return container;
}

void _fill(ScheduleFormViewModel viewModel) => viewModel
  ..setTitle('합동 리허설')
  ..selectType(ScheduleType.rehearsal)
  ..setDate(DateTime(2026, 10, 28, 15, 30))
  ..selectVisibility(ScheduleVisibility.all);

void main() {
  test('필수 항목을 다 채워야 저장할 수 있고, 비었을 때 누르면 보내지 않는다', () async {
    final schedules = _Schedules();
    final container = await _container(schedules);
    container.listen(scheduleCreateProvider(5), (_, _) {});
    final viewModel = container.read(scheduleCreateProvider(5).notifier);

    viewModel.setTitle('합동 리허설');
    await viewModel.submit();
    expect(schedules.created, isEmpty);
    expect(container.read(scheduleCreateProvider(5)).canSubmit, isFalse);

    _fill(viewModel);
    expect(container.read(scheduleCreateProvider(5)).canSubmit, isTrue);
    // 날짜는 시각을 버린다.
    expect(
      container.read(scheduleCreateProvider(5)).draft.date,
      DateTime(2026, 10, 28),
    );
  });

  test('저장하면 일정 ID를 남기고 다시 보내지 않는다 (연타)', () async {
    final schedules = _Schedules();
    final pending = Completer<int>();
    schedules.respond = () => pending.future;
    final container = await _container(schedules);
    container.listen(scheduleCreateProvider(5), (_, _) {});
    final viewModel = container.read(scheduleCreateProvider(5).notifier);
    _fill(viewModel);

    final first = viewModel.submit();
    expect(container.read(scheduleCreateProvider(5)).submitting, isTrue);
    await viewModel.submit();
    viewModel.setTitle('바꿈');
    pending.complete(41);
    await first;

    final state = container.read(scheduleCreateProvider(5));
    expect(schedules.created, hasLength(1));
    expect(schedules.created.single.$3, [_soeum, _offbeat]);
    expect(state.scheduleId, 41);
    expect(state.draft.title, '합동 리허설');
    await viewModel.submit();
    expect(schedules.created, hasLength(1));
  });

  test('실패하면 입력을 남기고 이유를 알린 뒤 다시 보낼 수 있다', () async {
    final schedules = _Schedules();
    schedules.respond = () async => throw Exception('fail');
    final container = await _container(schedules);
    container.listen(scheduleCreateProvider(5), (_, _) {});
    final viewModel = container.read(scheduleCreateProvider(5).notifier);
    _fill(viewModel);

    await viewModel.submit();
    var state = container.read(scheduleCreateProvider(5));
    expect(state.failure, ScheduleFailureReason.failed);
    expect(state.draft.title, '합동 리허설');
    viewModel.dismissFailure();
    expect(container.read(scheduleCreateProvider(5)).failure, isNull);

    schedules.respond = () async => 42;
    await viewModel.submit();
    state = container.read(scheduleCreateProvider(5));
    expect(state.scheduleId, 42);
    expect(schedules.created, hasLength(2));
  });

  test('우리 팀 공개: 한 팀이면 그 팀이 골라지고, 두 팀이면 직접 고른다', () async {
    final single = await _container(_Schedules(), bands: const [_soeum]);
    single.listen(scheduleCreateProvider(5), (_, _) {});
    single
        .read(scheduleCreateProvider(5).notifier)
        .selectVisibility(ScheduleVisibility.team);
    expect(single.read(scheduleCreateProvider(5)).draft.bandIds, {7});

    final both = await _container(_Schedules());
    both.listen(scheduleCreateProvider(5), (_, _) {});
    final viewModel = both.read(scheduleCreateProvider(5).notifier);
    _fill(viewModel);
    viewModel.selectVisibility(ScheduleVisibility.team);
    expect(both.read(scheduleCreateProvider(5)).draft.bandIds, isEmpty);
    expect(both.read(scheduleCreateProvider(5)).canSubmit, isFalse);
    viewModel
      ..toggleBand(7)
      ..toggleBand(8);
    expect(both.read(scheduleCreateProvider(5)).draft.bandIds, {7, 8});
    viewModel.toggleBand(8);
    expect(both.read(scheduleCreateProvider(5)).canSubmit, isTrue);
    viewModel.selectVisibility(ScheduleVisibility.all);
    expect(both.read(scheduleCreateProvider(5)).draft.bandIds, isEmpty);
  });

  test('시작 시각을 지우면 끝 시각도 지운다', () async {
    final container = await _container(_Schedules());
    container.listen(scheduleCreateProvider(5), (_, _) {});
    final viewModel = container.read(scheduleCreateProvider(5).notifier)
      ..setStartTime(const ScheduleTime(14, 0))
      ..setEndTime(const ScheduleTime(17, 0));
    expect(
      container.read(scheduleCreateProvider(5)).draft.endTime,
      const ScheduleTime(17, 0),
    );
    viewModel.setStartTime(null);
    final draft = container.read(scheduleCreateProvider(5)).draft;
    expect(draft.startTime, isNull);
    expect(draft.endTime, isNull);
  });

  test('수정은 읽은 일정으로 시작하고 그 일정을 바꾼다', () async {
    final original = ConcertSchedule(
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
    final schedules = _Schedules(existing: original);
    final container = await _container(schedules);
    const key = (concertId: 5, scheduleId: 3);
    container.listen(scheduleDetailProvider(key), (_, _) {});
    await container.read(scheduleDetailProvider(key).future);
    container.listen(scheduleEditProvider(key), (_, _) {});
    final viewModel = container.read(scheduleEditProvider(key).notifier);

    expect(container.read(scheduleEditProvider(key)).draft.title, '합동 리허설');
    viewModel.setTitle('최종 리허설');
    await viewModel.submit();
    expect(schedules.updated.single.$1, same(original));
    expect(schedules.updated.single.$2.title, '최종 리허설');
    expect(container.read(scheduleEditProvider(key)).scheduleId, 3);
  });

  test('화면을 닫은 뒤 도착한 응답은 버린다', () async {
    final schedules = _Schedules();
    final pending = Completer<int>();
    schedules.respond = () => pending.future;
    final container = await _container(schedules);
    final subscription = container.listen(scheduleCreateProvider(5), (_, _) {});
    final viewModel = container.read(scheduleCreateProvider(5).notifier);
    _fill(viewModel);
    final submitting = viewModel.submit();
    subscription.close();
    await pumpEventQueue();
    pending.complete(41);
    await submitting;
    container.listen(scheduleCreateProvider(5), (_, _) {});
    expect(container.read(scheduleCreateProvider(5)).scheduleId, isNull);
  });

  test('등록 중 폼을 닫아도 저장된 일정은 열린 목록에 보인다', () async {
    final nickname = Completer<String?>();
    final repository = SessionScheduleRepository(_SlowService(nickname));
    final container = ProviderContainer(
      overrides: [
        scheduleRepositoryProvider.overrideWithValue(repository),
        scheduleMemberProvider.overrideWith(
          (ref, concertId) async => const ScheduleMember(bands: [_soeum]),
        ),
        scheduleClockProvider.overrideWithValue(() => DateTime(2026, 10, 2)),
      ],
    );
    addTearDown(container.dispose);
    container.listen(scheduleListProvider(5), (_, _) {});
    await container.read(scheduleMemberProvider(5).future);
    final form = container.listen(scheduleCreateProvider(5), (_, _) {});
    final viewModel = container.read(scheduleCreateProvider(5).notifier);
    _fill(viewModel);

    final submitting = viewModel.submit();
    form.close();
    await pumpEventQueue();
    nickname.complete('조하은');
    await submitting;
    await pumpEventQueue();

    expect(container.read(scheduleListProvider(5)).entries, hasLength(1));
  });
}

class _SlowService extends ScheduleService {
  _SlowService(this.nickname) : super(Dio());

  final Completer<String?> nickname;

  @override
  Future<String?> fetchMyNickname() => nickname.future;
}
