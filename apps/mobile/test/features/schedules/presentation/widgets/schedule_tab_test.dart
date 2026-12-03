import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/schedules/data/repositories/schedule_repository.dart';
import 'package:highfive/features/schedules/data/services/schedule_service.dart';
import 'package:highfive/features/schedules/models/concert_schedule.dart';
import 'package:highfive/features/schedules/models/schedule_draft.dart';
import 'package:highfive/features/schedules/presentation/providers/schedule_providers.dart';
import 'package:highfive/features/schedules/presentation/widgets/schedule_tab.dart';
import 'package:highfive/shared/theme/app_theme.dart';

class _Service extends ScheduleService {
  _Service() : super(Dio());

  @override
  Future<String?> fetchMyNickname() async => '조하은';
}

const _bands = [
  ScheduleBand(bandId: 7, name: '소음공장'),
  ScheduleBand(bandId: 8, name: '오프비트'),
];

Future<SessionScheduleRepository> _pump(
  WidgetTester tester, {
  ScheduleMember member = const ScheduleMember(bands: _bands),
  List<int>? opened,
}) async {
  final repository = SessionScheduleRepository(
    _Service(),
    clock: () => DateTime(2026, 10, 2),
  );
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
  await tester.pumpAndSettle();
  return repository;
}

ScheduleDraft _draft(
  String title, {
  ScheduleVisibility visibility = ScheduleVisibility.all,
  DateTime? date,
}) => ScheduleDraft(
  title: title,
  type: ScheduleType.jam,
  date: date ?? DateTime(2026, 10, 28),
  startTime: const ScheduleTime(14, 0),
  visibility: visibility,
  bandIds: visibility == ScheduleVisibility.team ? {7, 8} : const {},
  place: '홍대 합주실 A룸',
);

void main() {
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

  testWidgets('공연 날은 전체 칩에만 보인다', (tester) async {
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
    expect(find.byKey(ScheduleTab.concertDayKey), findsOneWidget);
    await tester.tap(find.byKey(ScheduleTab.teamChipKey));
    await tester.pumpAndSettle();
    expect(find.byKey(ScheduleTab.concertDayKey), findsNothing);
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
