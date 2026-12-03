import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/features/schedules/data/repositories/schedule_repository.dart';
import 'package:highfive/features/schedules/data/services/schedule_service.dart';
import 'package:highfive/features/schedules/models/concert_schedule.dart';
import 'package:highfive/features/schedules/models/schedule_draft.dart';
import 'package:highfive/features/schedules/presentation/providers/schedule_providers.dart';
import 'package:highfive/features/schedules/presentation/views/schedule_detail_view.dart';
import 'package:highfive/features/schedules/presentation/views/schedule_write_view.dart';
import 'package:highfive/features/schedules/presentation/widgets/schedule_form.dart';
import 'package:highfive/shared/theme/app_theme.dart';

class _Service extends ScheduleService {
  _Service() : super(Dio());

  @override
  Future<String?> fetchMyNickname() async => '조하은';
}

const _showKey = ValueKey('show');
const _bands = [ScheduleBand(bandId: 7, name: '소음공장')];

Future<({GoRouter router, SessionScheduleRepository repository})> _pump(
  WidgetTester tester,
  String location, {
  SessionScheduleRepository? repository,
}) async {
  final schedules = repository ?? SessionScheduleRepository(_Service());
  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(
        path: AppRoutes.show,
        builder: (_, _) => const Scaffold(key: _showKey),
      ),
      scheduleWriteRoute(editing: false),
      scheduleWriteRoute(editing: true),
      scheduleDetailRoute(),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        scheduleRepositoryProvider.overrideWithValue(schedules),
        scheduleMemberProvider.overrideWith(
          (ref, concertId) async => const ScheduleMember(bands: _bands),
        ),
      ],
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return (router: router, repository: schedules);
}

Future<int> _create(SessionScheduleRepository repository) => repository.create(
  5,
  ScheduleDraft(
    title: '합동 리허설',
    type: ScheduleType.rehearsal,
    date: DateTime(2026, 10, 28),
    visibility: ScheduleVisibility.all,
  ),
  myBands: _bands,
);

void main() {
  testWidgets('/schedule/new는 상세가 아니라 등록 화면이다', (tester) async {
    await _pump(tester, AppRoutes.showScheduleNewOf('5'));
    final view = tester.widget<ScheduleWriteView>(
      find.byType(ScheduleWriteView),
    );
    expect(view.concertId, 5);
    expect(view.scheduleId, isNull);
    expect(find.byType(ScheduleDetailView), findsNothing);
  });

  for (final location in [
    AppRoutes.showScheduleNewOf('5'),
    AppRoutes.showScheduleOf('5', '1'),
    AppRoutes.showScheduleEditOf('5', '1'),
  ]) {
    testWidgets('$location 를 바로 열면 시스템 뒤로 가기도 공연 페이지로 간다', (tester) async {
      final repository = SessionScheduleRepository(_Service());
      await _create(repository);
      await _pump(tester, location, repository: repository);
      expect(find.byKey(_showKey), findsNothing);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(_showKey), findsOneWidget);
    });
  }

  testWidgets('잘못된 일정 ID는 요청 없이 안내한다', (tester) async {
    await _pump(tester, AppRoutes.showScheduleOf('5', 'abc'));
    expect(find.byKey(ScheduleDetailView.unavailableKey), findsOneWidget);
    await _pump(tester, AppRoutes.showScheduleEditOf('5', '0'));
    expect(find.byKey(ScheduleWriteView.unavailableKey), findsOneWidget);
  });

  testWidgets('상세에서 수정하면 수정 화면을 거쳐 바뀐 상세로 돌아온다', (tester) async {
    final repository = SessionScheduleRepository(_Service());
    final id = await _create(repository);
    final pumped = await _pump(
      tester,
      AppRoutes.showOf('5'),
      repository: repository,
    );
    pumped.router.push(AppRoutes.showScheduleOf('5', '$id'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ScheduleDetailView.editKey));
    await tester.pumpAndSettle();
    expect(find.byType(ScheduleWriteView), findsOneWidget);
    await tester.enterText(find.byKey(ScheduleForm.titleKey), '최종 리허설');
    await tester.ensureVisible(find.byKey(ScheduleForm.submitKey));
    await tester.tap(find.byKey(ScheduleForm.submitKey));
    await tester.pumpAndSettle();

    expect(find.byType(ScheduleWriteView), findsNothing);
    expect(find.byType(ScheduleDetailView), findsOneWidget);
    expect((await repository.fetchSchedule(5, id)).title, '최종 리허설');
    expect(find.text('최종 리허설'), findsOneWidget);

    // 상세의 시스템 뒤로 가기는 공연 페이지로.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(_showKey), findsOneWidget);
  });
}
