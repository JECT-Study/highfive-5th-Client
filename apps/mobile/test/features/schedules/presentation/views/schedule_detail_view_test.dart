import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/schedules/data/repositories/schedule_repository.dart';
import 'package:highfive/features/schedules/data/services/schedule_service.dart';
import 'package:highfive/features/schedules/models/concert_schedule.dart';
import 'package:highfive/features/schedules/models/schedule_draft.dart';
import 'package:highfive/features/schedules/presentation/providers/schedule_providers.dart';
import 'package:highfive/features/schedules/presentation/views/schedule_detail_view.dart';
import 'package:highfive/features/schedules/presentation/widgets/schedule_delete_sheet.dart';
import 'package:highfive/shared/theme/app_theme.dart';

class _Service extends ScheduleService {
  _Service() : super(Dio());

  @override
  Future<String?> fetchMyNickname() async => '조하은';
}

const _bands = [ScheduleBand(bandId: 7, name: '소음공장')];

Future<int> _create(
  SessionScheduleRepository repository, {
  String memo = '',
  String address = '',
}) => repository.create(
  5,
  ScheduleDraft(
    title: '합동 리허설',
    type: ScheduleType.rehearsal,
    date: DateTime(2026, 10, 28),
    startTime: const ScheduleTime(14, 0),
    endTime: const ScheduleTime(17, 0),
    visibility: ScheduleVisibility.all,
    place: '홍대 합주실 A룸',
    address: address,
    memo: memo,
  ),
  myBands: _bands,
);

Future<List<String>> _pump(
  WidgetTester tester,
  SessionScheduleRepository repository, {
  required int? scheduleId,
  bool canEdit = true,
}) async {
  final events = <String>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [scheduleRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(
        theme: AppTheme.light,
        home: ScheduleDetailView(
          concertId: 5,
          scheduleId: scheduleId,
          onBack: () => events.add('back'),
          onEdit: canEdit
              ? (id) async {
                  events.add('edit $id');
                }
              : null,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return events;
}

SessionScheduleRepository _repository({bool seedSamples = false}) =>
    SessionScheduleRepository(
      _Service(),
      seedSamples: seedSamples,
      clock: () => DateTime(2026, 10, 2),
    );

void main() {
  testWidgets('내 일정은 메모·주소와 삭제하기·수정하기를 보인다', (tester) async {
    final repository = _repository();
    final id = await _create(
      repository,
      memo: '앰프는 합주실 것',
      address: '서울 마포구 와우산로 00',
    );
    final events = await _pump(tester, repository, scheduleId: id);

    expect(find.byKey(ScheduleDetailView.memoKey), findsOneWidget);
    expect(find.byKey(ScheduleDetailView.addressKey), findsOneWidget);
    expect(find.byKey(ScheduleDetailView.closeKey), findsNothing);
    await tester.tap(find.byKey(ScheduleDetailView.editKey));
    await tester.pumpAndSettle();
    expect(events, ['edit $id']);
  });

  testWidgets('메모·주소가 없으면 그 칸을 보이지 않는다', (tester) async {
    final repository = _repository();
    final id = await _create(repository);
    await _pump(tester, repository, scheduleId: id);
    expect(find.byKey(ScheduleDetailView.memoKey), findsNothing);
    expect(find.byKey(ScheduleDetailView.addressKey), findsNothing);
  });

  testWidgets('남의 일정은 닫기만 보인다', (tester) async {
    final repository = _repository(seedSamples: true);
    final sample = (await repository.fetchSchedules(5)).first;
    final events = await _pump(
      tester,
      repository,
      scheduleId: sample.scheduleId,
    );
    expect(find.byKey(ScheduleDetailView.editKey), findsNothing);
    expect(find.byKey(ScheduleDetailView.deleteKey), findsNothing);
    await tester.tap(find.byKey(ScheduleDetailView.closeKey));
    expect(events, ['back']);
  });

  testWidgets('삭제는 확인 시트에서 취소하면 남고, 삭제하기면 지우고 닫는다', (tester) async {
    final repository = _repository();
    final id = await _create(repository);
    final events = await _pump(tester, repository, scheduleId: id);

    await tester.tap(find.byKey(ScheduleDetailView.deleteKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ScheduleDeleteSheet.cancelKey));
    await tester.pumpAndSettle();
    expect(await repository.fetchSchedules(5), hasLength(1));
    expect(events, isEmpty);

    await tester.tap(find.byKey(ScheduleDetailView.deleteKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ScheduleDeleteSheet.confirmKey));
    await tester.pumpAndSettle();
    expect(await repository.fetchSchedules(5), isEmpty);
    expect(events, ['back']);
    expect(find.byKey(ScheduleDetailView.unavailableKey), findsNothing);
  });

  testWidgets('수정하면 상세가 바뀐 내용을 다시 읽는다', (tester) async {
    final repository = _repository();
    final id = await _create(repository);
    await _pump(tester, repository, scheduleId: id);
    final before = await repository.fetchSchedule(5, id);
    await repository.update(
      before,
      ScheduleDraft.of(before).copyWith(memo: '새 메모'),
      myBands: _bands,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(ScheduleDetailView.memoKey), findsOneWidget);
  });

  testWidgets('없는 일정·잘못된 주소는 찾을 수 없다고 안내한다', (tester) async {
    final repository = _repository();
    await _pump(tester, repository, scheduleId: 999);
    expect(find.byKey(ScheduleDetailView.unavailableKey), findsOneWidget);
    await _pump(tester, repository, scheduleId: null);
    expect(find.byKey(ScheduleDetailView.unavailableKey), findsOneWidget);
  });
}
