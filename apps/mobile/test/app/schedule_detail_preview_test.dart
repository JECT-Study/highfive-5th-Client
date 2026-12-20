import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/app/providers.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/features/performances/presentation/providers/kakao_venue_search_provider.dart';
import 'package:highfive/features/schedules/data/dto/schedule_dto.dart';
import 'package:highfive/features/schedules/models/concert_schedule.dart';
import 'package:highfive/features/schedules/models/schedule_place.dart';
import 'package:highfive/features/schedules/presentation/providers/schedule_providers.dart';
import 'package:highfive/features/schedules/presentation/views/schedule_detail_view.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_icon.dart';
import 'package:kakao_map_sdk/kakao_map_sdk.dart';

import '../features/schedules/fake_schedule_repository.dart';

/// 실제 DTO 변환과 앱 상세 라우트를 사용하고 서버 응답만 메모리로 대체한다.
class _DtoSchedules extends FakeScheduleRepository {
  _DtoSchedules(String place)
    : response = ScheduleResponseDto.fromJson({
        'scheduleId': 31,
        'title': '일정',
        'kind': 'PRACTICE',
        'date': '2026-12-20',
        'visibility': 'ALL',
        'place': place,
      });

  final ScheduleResponseDto response;

  @override
  Future<ConcertSchedule> fetchSchedule(int concertId, int scheduleId) async =>
      response.toModel(concertId);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const launcher = MethodChannel('plugins.flutter.io/url_launcher');
  const legacy = '기존 합주실\n서울 마포구\n위치: (37.55, 126.92)';
  const plain = '직접 입력 장소\n서울 마포구\n(37.55, 126.92)';
  const selected = SchedulePlace(
    name: '선택한 합주실',
    address: '서울 마포구',
    latitude: 37.55,
    longitude: 126.92,
  );
  final nativeCalls = <String>[];
  final launches = <MethodCall>[];
  var searches = 0;

  setUp(() {
    nativeCalls.clear();
    launches.clear();
    searches = 0;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(ChannelType.sdk.channel, (call) async {
      nativeCalls.add('sdk:${call.method}');
      throw PlatformException(code: 'unexpected_map_initialization');
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
      call,
    ) async {
      nativeCalls.add('view:${call.method}');
      throw PlatformException(code: 'unexpected_platform_view');
    });
    messenger.setMockMethodCallHandler(launcher, (call) async {
      launches.add(call);
      return true;
    });
  });
  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(ChannelType.sdk.channel, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
    messenger.setMockMethodCallHandler(launcher, null);
  });

  Future<_DtoSchedules> open(WidgetTester tester, String place) async {
    final repository = _DtoSchedules(place);
    addTearDown(repository.close);
    final router = GoRouter(
      initialLocation: AppRoutes.showScheduleOf('5', '31'),
      routes: [
        GoRoute(path: AppRoutes.show, builder: (_, _) => const Scaffold()),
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
          scheduleRepositoryProvider.overrideWithValue(repository),
          kakaoVenueSearchFactoryProvider.overrideWithValue((_) {
            searches++;
            throw StateError('상세 보기에서 장소 검색을 시작하면 안 됩니다.');
          }),
        ],
        child: MaterialApp.router(
          theme: AppTheme.concertDark,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return repository;
  }

  for (final (label, raw, name) in [
    ('기존 정규 3행', legacy, '기존 합주실'),
    ('선택한 장소', selected.toStoredText(), selected.name),
  ]) {
    testWidgets('$label DTO 상세는 로컬 핀만 보이고 버튼 탭 전 외부 호출이 없다', (tester) async {
      final repository = await open(tester, raw);
      expect(nativeCalls, isEmpty, reason: '상세 조회는 지도 SDK를 초기화하지 않는다.');
      expect(launches, isEmpty);
      expect(searches, 0);
      expect(find.text(name), findsOneWidget);
      expect((await repository.fetchSchedule(5, 31)).place, raw);
      final preview = find.byKey(ScheduleDetailView.mapKey);
      final pin = find.descendant(
        of: preview,
        matching: find.byWidgetPredicate(
          (widget) => widget is AppIcon && widget.icon == AppIcons.location,
        ),
      );
      expect(pin, findsOneWidget);
      final bounds = tester.getRect(preview);
      expect(bounds.height, 130);
      expect(bounds.width, 800 - AppSpacing.x5 * 2);
      expect(tester.getCenter(pin), bounds.center);
      final action = find.byKey(ScheduleDetailView.openMapKey);
      expect(tester.getRect(action).right, bounds.right - AppSpacing.x2);
      expect(tester.getRect(action).bottom, bounds.bottom - AppSpacing.x2);
      await tester.tapAt(bounds.center);
      await tester.pump();
      expect(launches, isEmpty, reason: '핀과 사각형에는 외부 열기 동작이 없다.');
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(launches.map((call) => call.method), ['launch']);
      final url = Uri.parse(
        (launches.single.arguments as Map)['url'] as String,
      );
      expect(url.scheme, 'kakaomap');
      expect(url.host, 'look');
      expect(url.queryParameters, {'p': '37.55,126.92'});
      expect(nativeCalls, isEmpty);
      expect(searches, 0);
      expect(find.byType(SnackBar), findsNothing);
    });
  }

  testWidgets('비정규 직접 입력 DTO는 원문만 보이고 지도·외부 호출을 만들지 않는다', (tester) async {
    final repository = await open(tester, plain);
    final schedule = await repository.fetchSchedule(5, 31);
    expect(schedule.selectedPlace, isNull);
    expect(schedule.place, plain);
    expect(find.text(plain), findsOneWidget);
    expect(find.byKey(ScheduleDetailView.mapKey), findsNothing);
    expect(find.byKey(ScheduleDetailView.openMapKey), findsNothing);
    expect(nativeCalls, isEmpty);
    expect(launches, isEmpty);
    expect(searches, 0);
  });

  testWidgets('지도 앱 버튼 연타는 진행 중 한 번만 열고 성공하면 안내하지 않는다', (tester) async {
    final result = Completer<bool>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(launcher, (call) {
          launches.add(call);
          return result.future;
        });
    await open(tester, selected.toStoredText());
    final action = find.byKey(ScheduleDetailView.openMapKey);
    await tester.tap(action);
    await tester.pump();
    await tester.tap(action);
    await tester.pump();
    expect(launches, hasLength(1));
    result.complete(true);
    await tester.pumpAndSettle();
    expect(launches, hasLength(1));
    expect(find.byType(SnackBar), findsNothing);
    expect(nativeCalls, isEmpty);
  });

  testWidgets('앱 채널 부재와 웹 열기 실패는 기존 실패 안내를 보인다', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(launcher, (call) async {
          launches.add(call);
          if (launches.length == 1) throw MissingPluginException();
          return false;
        });
    await open(tester, legacy);
    expect(launches, isEmpty);
    await tester.tap(find.byKey(ScheduleDetailView.openMapKey));
    await tester.pump();
    expect(launches, hasLength(2));
    expect(
      (launches.last.arguments as Map)['url'],
      'https://map.kakao.com/link/map/37.55,126.92',
    );
    expect(find.byType(SnackBar), findsOneWidget);
    expect(nativeCalls, isEmpty);
    expect(searches, 0);
  });
}
