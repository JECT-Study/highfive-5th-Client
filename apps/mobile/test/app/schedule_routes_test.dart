import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/app/providers.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/features/performances/data/dto/kakao_venue_page_dto.dart';
import 'package:highfive/features/performances/data/services/kakao_venue_search.dart';
import 'package:highfive/features/performances/presentation/providers/kakao_venue_search_provider.dart';
import 'package:highfive/features/performances/presentation/views/concert_venue_confirmation_view.dart';
import 'package:highfive/features/performances/presentation/views/concert_venue_search_view.dart';
import 'package:highfive/features/schedules/models/concert_schedule.dart';
import 'package:highfive/features/schedules/models/schedule_draft.dart';
import 'package:highfive/features/schedules/presentation/providers/schedule_providers.dart';
import 'package:highfive/features/schedules/presentation/view_models/schedule_form_view_model.dart';
import 'package:highfive/features/schedules/presentation/views/schedule_detail_view.dart';
import 'package:highfive/features/schedules/presentation/views/schedule_write_view.dart';
import 'package:highfive/features/schedules/presentation/widgets/schedule_form.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/show/location_list_item.dart';
import 'package:kakao_map_sdk/kakao_map_sdk.dart';

import '../features/schedules/fake_schedule_repository.dart';

const _showKey = ValueKey('show');
const _bands = [ScheduleBand(bandId: 7, name: '소음공장')];

class _VenueSearch extends KakaoVenueSearchService {
  _VenueSearch(super.javascriptAppKey);

  @override
  Future<KakaoVenuePageDto> search(String query, int page) async =>
      KakaoVenuePageDto({
        'status': 'OK',
        'items': [
          {
            'place_name': '연습실',
            'address_name': '서울 마포구 테스트로',
            'x': '126.92',
            'y': '37.55',
          },
        ],
        'totalCount': 1,
        'hasNext': false,
      });
}

Future<({GoRouter router, FakeScheduleRepository repository})> _pump(
  WidgetTester tester,
  String location, {
  FakeScheduleRepository? repository,
}) async {
  final schedules = repository ?? FakeScheduleRepository();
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
        appEnvProvider.overrideWithValue(
          const AppEnv(
            flavor: Flavor.dev,
            apiBaseUrl: 'https://api.test',
            kakaoNativeAppKey: 'test',
            kakaoMapJavascriptKey: 'test',
            googleIosClientId: '',
            googleServerClientId: '',
          ),
        ),
        kakaoVenueSearchFactoryProvider.overrideWithValue(_VenueSearch.new),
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

Future<int> _create(FakeScheduleRepository repository) => repository.create(
  5,
  ScheduleDraft(
    title: '합동 리허설',
    type: ScheduleType.rehearsal,
    date: DateTime(2026, 10, 28),
    startTime: const ScheduleTime(14, 0),
    endTime: const ScheduleTime(17, 0),
    visibility: ScheduleVisibility.all,
  ),
  myBands: _bands,
);

void main() {
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ChannelType.sdk.channel, (_) async {
          throw PlatformException(code: 'unavailable');
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ChannelType.sdk.channel, null);
  });

  Future<void> search(WidgetTester tester) async {
    final search = find.byKey(ScheduleForm.searchPlaceKey);
    await tester.ensureVisible(search);
    await tester.tap(search);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('venueSearch_field')),
      '연습실',
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(LocationListItem));
    await tester.pumpAndSettle();
  }

  for (final editing in [false, true]) {
    testWidgets(
      '직접 진입한 ${editing ? '수정' : '등록'} 폼 위 검색·확인은 원래 폼에 선택을 돌려주고 저장한다',
      (tester) async {
        final repository = FakeScheduleRepository();
        final id = await _create(repository);
        final location = editing
            ? AppRoutes.showScheduleEditOf('5', '$id')
            : AppRoutes.showScheduleNewOf('5');
        await _pump(tester, location, repository: repository);
        final originalForm = tester.state(find.byType(ScheduleForm));
        final container = ProviderScope.containerOf(
          tester.element(find.byType(ScheduleForm)),
        );
        final provider = editing
            ? scheduleEditProvider((concertId: 5, scheduleId: id))
            : scheduleCreateProvider(5);
        final model = container.read(provider.notifier);
        model.setTitle('보존할 일정');
        model.selectType(ScheduleType.practice);
        model.setDate(DateTime(2030, 12, 20));
        model.setStartTime(const ScheduleTime(19, 0));
        model.setEndTime(const ScheduleTime(21, 0));
        model.selectVisibility(ScheduleVisibility.all);
        model.setMemo('보존할 메모');
        await tester.pumpAndSettle();
        await search(tester);
        expect(find.byType(ConcertVenueConfirmationView), findsOneWidget);
        expect(find.byKey(_showKey), findsNothing);

        // 확인에서 뒤로 가면 검색만 남고, 원래 일정 주소는 바뀌지 않는다.
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(ConcertVenueSearchView), findsOneWidget);
        expect(find.byType(ConcertVenueConfirmationView), findsNothing);
        await tester.tap(find.byType(LocationListItem));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(ConcertVenueConfirmationView.detailKey),
        );
        await tester.enterText(
          find.byKey(ConcertVenueConfirmationView.detailKey),
          '2층',
        );
        final confirm = find.byKey(ConcertVenueConfirmationView.confirmKey);
        await tester.ensureVisible(confirm);
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        expect(tester.state(find.byType(ScheduleForm)), same(originalForm));
        final draft = container.read(provider).draft;
        expect(draft.title, '보존할 일정');
        expect(draft.memo, '보존할 메모');
        expect(draft.selectedPlace?.address, '서울 마포구 테스트로 2층');
        expect(draft.selectedPlace?.coordinates, (
          latitude: 37.55,
          longitude: 126.92,
        ));
        await tester.tap(find.byKey(ScheduleForm.submitKey));
        await tester.pumpAndSettle();
        expect(find.byKey(_showKey), findsOneWidget);
        final saved = (await repository.fetchSchedules(
          5,
          DateTime(2030, 12),
        )).single;
        expect(saved.selectedPlace?.address, '서울 마포구 테스트로 2층');
        expect(saved.memo, '보존할 메모');
        expect(saved.scheduleId, editing ? id : isNot(id));
      },
    );
  }

  testWidgets('검색과 위치 확인을 모두 취소하면 직접 입력과 원래 폼을 유지한다', (tester) async {
    await _pump(tester, AppRoutes.showScheduleNewOf('5'));
    final original = tester.state(find.byType(ScheduleForm));
    await tester.ensureVisible(find.byKey(ScheduleForm.placeKey));
    await tester.enterText(find.byKey(ScheduleForm.placeKey), '직접 적은 장소');
    await search(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(ScheduleForm)), same(original));
    expect(find.text('직접 적은 장소'), findsOneWidget);
    expect(find.byKey(_showKey), findsNothing);
  });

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
      final repository = FakeScheduleRepository();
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
    final repository = FakeScheduleRepository();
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
