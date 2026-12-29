import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/schedules/models/concert_schedule.dart';
import 'package:highfive/features/schedules/models/schedule_draft.dart';
import 'package:highfive/features/schedules/models/schedule_place.dart';
import 'package:highfive/features/schedules/presentation/providers/schedule_providers.dart';
import 'package:highfive/features/schedules/presentation/widgets/schedule_labels.dart';
import 'package:highfive/features/schedules/presentation/widgets/schedule_tab.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_skeleton.dart';
import 'package:highfive/shared/widgets/error_view.dart';
import 'package:highfive/shared/widgets/loading_view.dart';

import '../../fake_schedule_repository.dart';

const _bands = [
  ScheduleBand(bandId: 7, name: '소음공장'),
  ScheduleBand(bandId: 8, name: '오프비트'),
];

/// [gate]를 완료하기 전까지 달 일정 읽기를 붙잡아 두는 저장소.
class _GatedSchedules extends FakeScheduleRepository {
  _GatedSchedules() : super(clock: () => DateTime(2026, 10, 2));

  final gate = Completer<void>();

  @override
  Future<List<ConcertSchedule>> fetchSchedules(
    int concertId,
    DateTime month,
  ) async {
    final schedules = await super.fetchSchedules(concertId, month);
    await gate.future;
    return schedules;
  }
}

Future<FakeScheduleRepository> _pump(
  WidgetTester tester, {
  ScheduleMember member = const ScheduleMember(bands: _bands),
  List<int>? opened,
  FakeScheduleRepository? source,
  bool settle = true,
}) async {
  final repository =
      source ?? FakeScheduleRepository(clock: () => DateTime(2026, 10, 2));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        scheduleRepositoryProvider.overrideWithValue(repository),
        scheduleMemberProvider.overrideWith((ref, concertId) async => member),
        scheduleClockProvider.overrideWithValue(() => DateTime(2026, 10, 2)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: CustomScrollView(
            slivers: [ScheduleTab(concertId: 5, onOpenSchedule: opened?.add)],
          ),
        ),
      ),
    ),
  );
  // 스켈레톤은 계속 움직이므로 읽는 중인 화면은 pumpAndSettle로 기다리지 않는다.
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump();
  }
  return repository;
}

ScheduleDraft _draft(
  String title, {
  ScheduleVisibility visibility = ScheduleVisibility.all,
  DateTime? date,
}) => ScheduleDraft(
  title: title,
  type: ScheduleType.practice,
  date: date ?? DateTime(2026, 10, 28),
  startTime: const ScheduleTime(14, 0),
  visibility: visibility,
  bandIds: visibility == ScheduleVisibility.team ? {7, 8} : const {},
  place: '홍대 합주실 A룸',
);

void main() {
  testWidgets('저장한 검색 장소는 달력 카드에 이름만 보이고 좌표 행은 숨긴다', (tester) async {
    final repository = FakeScheduleRepository();
    await repository.create(
      5,
      _draft('합주').copyWith(
        selectedPlace: () => const SchedulePlace(
          name: '검색한 연습실',
          address: '서울 마포구 테스트로',
          latitude: 37.55,
          longitude: 126.92,
        ),
      ),
    );
    await _pump(tester, source: repository);
    expect(find.textContaining('검색한 연습실'), findsOneWidget);
    expect(find.textContaining('위치:'), findsNothing);
    expect(find.textContaining('126.92'), findsNothing);
    expect(find.textContaining('서울 마포구 테스트로'), findsNothing);
  });

  testWidgets('읽는 동안 스켈레톤은 읽은 첫 카드와 같은 자리에서 시작한다', (tester) async {
    final repository = _GatedSchedules();
    final id = await repository.create(5, _draft('합동 리허설'), myBands: _bands);
    await _pump(tester, source: repository, settle: false);
    final skeletonTop = tester.getTopLeft(find.byType(AppSkeletonBox).first).dy;

    repository.gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(LoadingView), findsNothing);
    expect(
      tester.getTopLeft(find.byKey(ScheduleTab.cardKey(id))).dy,
      skeletonTop,
    );
  });

  testWidgets('읽기에 실패하면 오류 안내는 스켈레톤보다 아래에서 시작한다', (tester) async {
    final repository = _GatedSchedules();
    await _pump(tester, source: repository, settle: false);
    final skeletonTop = tester.getTopLeft(find.byType(AppSkeletonBox).first).dy;

    repository.gate.completeError(StateError('읽기 실패'));
    await tester.pumpAndSettle();
    expect(find.byType(LoadingView), findsNothing);
    expect(
      tester.getTopLeft(find.byType(ErrorView)).dy - skeletonTop,
      AppSpacing.x8 - AppSpacing.x2,
    );
  });

  testWidgets('일정이 없으면 등록된 일정 없음을 안내한다', (tester) async {
    await _pump(tester);
    expect(find.byKey(ScheduleTab.emptyKey), findsOneWidget);
  });

  testWidgets('등록한 일정이 그 달 목록에 바로 보이고, 누르면 상세를 연다', (tester) async {
    final opened = <int>[];
    final repository = await _pump(tester, opened: opened);
    final id = await repository.create(5, _draft('합동 리허설'), myBands: _bands);
    await tester.pumpAndSettle();

    expect(find.byKey(ScheduleTab.cardKey(id)), findsOneWidget);
    expect(find.text('합동 리허설'), findsOneWidget);
    expect(find.byKey(ScheduleTab.emptyKey), findsNothing);
    await tester.tap(find.byKey(ScheduleTab.cardKey(id)));
    expect(opened, [id]);

    await tester.tap(find.byKey(ScheduleTab.nextMonthKey));
    await tester.pumpAndSettle();
    expect(find.byKey(ScheduleTab.cardKey(id)), findsNothing);
    expect(find.byKey(ScheduleTab.emptyKey), findsOneWidget);
    await tester.tap(find.byKey(ScheduleTab.previousMonthKey));
    await tester.pumpAndSettle();
    expect(find.byKey(ScheduleTab.cardKey(id)), findsOneWidget);
  });

  testWidgets('공연 날은 두 칩 모두에 보이고, 우리 팀 칩에서만 내 팀 태그가 붙는다', (tester) async {
    await _pump(
      tester,
      member: ScheduleMember(
        bands: _bands,
        concertDay: ConcertDay(
          title: '소음공장 합동공연',
          date: DateTime(2026, 10, 12),
        ),
      ),
    );
    final concertDay = find.byKey(ScheduleTab.concertDayKey);
    final bandTag = find.descendant(
      of: concertDay,
      matching: find.text(bandNames(_bands)),
    );
    expect(concertDay, findsOneWidget);
    expect(bandTag, findsNothing);

    await tester.tap(find.byKey(ScheduleTab.teamChipKey));
    await tester.pumpAndSettle();
    expect(concertDay, findsOneWidget);
    expect(bandTag, findsOneWidget);
  });

  testWidgets('우리 팀 칩은 팀 일정만 팀 이름과 함께 보이고, 두 팀이면 안내한다', (tester) async {
    final repository = await _pump(tester);
    final all = await repository.create(5, _draft('전체 일정'), myBands: _bands);
    final team = await repository.create(
      5,
      _draft('팀 일정', visibility: ScheduleVisibility.team),
      myBands: _bands,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(ScheduleTab.teamHintKey), findsNothing);

    await tester.tap(find.byKey(ScheduleTab.teamChipKey));
    await tester.pumpAndSettle();
    expect(find.byKey(ScheduleTab.cardKey(all)), findsNothing);
    expect(find.byKey(ScheduleTab.cardKey(team)), findsOneWidget);
    expect(find.text('소음공장·오프비트'), findsOneWidget);
    expect(find.byKey(ScheduleTab.teamHintKey), findsOneWidget);
  });

  testWidgets('한 팀에만 속하면 두 팀 안내를 보이지 않는다', (tester) async {
    await _pump(
      tester,
      member: const ScheduleMember(
        bands: [ScheduleBand(bandId: 7, name: '소음공장')],
      ),
    );
    await tester.tap(find.byKey(ScheduleTab.teamChipKey));
    await tester.pumpAndSettle();
    expect(find.byKey(ScheduleTab.teamHintKey), findsNothing);
  });
}
