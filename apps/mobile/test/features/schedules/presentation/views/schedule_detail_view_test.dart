import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/schedules/models/concert_schedule.dart';
import 'package:highfive/features/schedules/models/schedule_draft.dart';
import 'package:highfive/features/schedules/models/schedule_place.dart';
import 'package:highfive/features/schedules/presentation/providers/schedule_providers.dart';
import 'package:highfive/features/schedules/presentation/views/schedule_detail_view.dart';
import 'package:highfive/features/schedules/presentation/widgets/schedule_delete_sheet.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';

import '../../fake_schedule_repository.dart';

const _bands = [ScheduleBand(bandId: 7, name: '소음공장')];

Future<int> _create(
  FakeScheduleRepository repository, {
  String memo = '',
  String place = '',
  SchedulePlace? selectedPlace,
}) => repository.create(
  5,
  ScheduleDraft(
    title: '합동 리허설',
    type: ScheduleType.rehearsal,
    date: DateTime(2026, 10, 28),
    startTime: const ScheduleTime(14, 0),
    endTime: const ScheduleTime(17, 0),
    visibility: ScheduleVisibility.all,
    place: place,
    selectedPlace: selectedPlace,
    memo: memo,
  ),
  myBands: _bands,
);

Future<List<String>> _pump(
  WidgetTester tester,
  FakeScheduleRepository repository, {
  required int? scheduleId,
  bool canEdit = true,
  Widget Function(BuildContext, SchedulePlace)? placeMapBuilder,
  Future<bool> Function(SchedulePlace)? onOpenPlace,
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
          placeMapBuilder: placeMapBuilder,
          onOpenPlace: onOpenPlace,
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

FakeScheduleRepository _repository({bool seedSamples = false}) =>
    FakeScheduleRepository(
      seedSamples: seedSamples,
      clock: () => DateTime(2026, 10, 2),
    );

void main() {
  testWidgets('선택한 장소를 저장하면 상세에 이름·주소와 전체 폭 지도 및 실패 안내가 보인다', (tester) async {
    const place = SchedulePlace(
      name: '연습실',
      address: '서울 마포구 테스트로',
      latitude: 37.55,
      longitude: 126.92,
    );
    final repository = _repository();
    final id = await _create(repository, selectedPlace: place);
    SchedulePlace? mapped;
    var launches = 0;
    await _pump(
      tester,
      repository,
      scheduleId: id,
      placeMapBuilder: (_, place) {
        mapped = place;
        return const SizedBox.expand();
      },
      onOpenPlace: (selected) async {
        launches++;
        expect(selected.coordinates, place.coordinates);
        return false;
      },
    );
    expect(find.text(place.name), findsOneWidget);
    expect(find.text(place.address), findsOneWidget);
    expect(find.textContaining('위치:'), findsNothing);
    expect(mapped?.coordinates, place.coordinates);
    final map = tester.getRect(find.byKey(ScheduleDetailView.mapKey));
    expect(map.height, 130);
    expect(map.width, 800 - AppSpacing.x5 * 2);
    final open = find.byKey(ScheduleDetailView.openMapKey);
    expect(tester.getRect(open).right, lessThan(map.right));
    expect(tester.getRect(open).bottom, lessThan(map.bottom));
    await tester.tap(open);
    await tester.pump();
    expect(launches, 1);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('직접 입력 장소는 지도를 만들거나 검색하지 않는다', (tester) async {
    final repository = _repository();
    final id = await _create(repository, place: '직접 적은 연습실 37.55,126.92');
    await _pump(
      tester,
      repository,
      scheduleId: id,
      placeMapBuilder: (_, _) => throw StateError('직접 입력에 지도 생성 금지'),
      onOpenPlace: (_) async => throw StateError('직접 입력에 외부 조회 금지'),
    );
    expect(find.byKey(ScheduleDetailView.mapKey), findsNothing);
    expect(find.byKey(ScheduleDetailView.openMapKey), findsNothing);
    expect(find.text('직접 적은 연습실 37.55,126.92'), findsOneWidget);
  });

  testWidgets('일정 메모와 하단 수정 버튼은 오른쪽 안전 영역 안에서 정렬된다', (tester) async {
    addTearDown(tester.view.reset);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(466, 678)
      ..viewPadding = const FakeViewPadding(right: 84, bottom: 34)
      ..padding = const FakeViewPadding(right: 84, bottom: 34);
    final repository = _repository();
    final id = await _create(repository, memo: '준비물');
    await _pump(tester, repository, scheduleId: id);
    final memo = tester.getRect(find.byKey(ScheduleDetailView.memoKey));
    final edit = tester.getRect(find.byKey(ScheduleDetailView.editKey));
    expect(memo.right, 466 - 84 - AppSpacing.x5);
    expect(edit.right, memo.right);
    expect(edit.bottom, 678 - 34 - AppSpacing.x5);
  });

  testWidgets('내 일정은 메모·장소와 삭제하기·수정하기를 보인다', (tester) async {
    final repository = _repository();
    final id = await _create(repository, memo: '앰프는 합주실 것', place: '홍대 합주실 A룸');
    final events = await _pump(tester, repository, scheduleId: id);

    expect(find.byKey(ScheduleDetailView.memoKey), findsOneWidget);
    expect(find.text('홍대 합주실 A룸'), findsOneWidget);
    expect(find.byKey(ScheduleDetailView.closeKey), findsNothing);
    await tester.tap(find.byKey(ScheduleDetailView.editKey));
    await tester.pumpAndSettle();
    expect(events, ['edit $id']);
  });

  testWidgets('메모·장소가 없으면 그 칸을 보이지 않는다', (tester) async {
    final repository = _repository();
    final id = await _create(repository);
    await _pump(tester, repository, scheduleId: id);
    expect(find.byKey(ScheduleDetailView.memoKey), findsNothing);
    expect(find.text('장소'), findsNothing);
  });

  testWidgets('남의 일정은 닫기만 보인다', (tester) async {
    final repository = _repository(seedSamples: true);
    final sample = (await repository.fetchSchedules(
      5,
      DateTime(2026, 10),
    )).first;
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
    expect(
      await repository.fetchSchedules(5, DateTime(2026, 10)),
      hasLength(1),
    );
    expect(events, isEmpty);

    await tester.tap(find.byKey(ScheduleDetailView.deleteKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ScheduleDeleteSheet.confirmKey));
    await tester.pumpAndSettle();
    expect(await repository.fetchSchedules(5, DateTime(2026, 10)), isEmpty);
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
