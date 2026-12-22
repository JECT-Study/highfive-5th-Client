import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';
import 'package:go_router/go_router.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/core/di/locator.dart';
import 'package:highfive/features/entry/data/repositories/live_entry_repository.dart';
import 'package:highfive/features/entry/data/services/live_entry_service.dart';
import 'package:highfive/features/entry/presentation/providers/live_entry_providers.dart';
import 'package:highfive/features/entry/presentation/views/live_concert_entry_view.dart';
import 'package:highfive/features/entry/presentation/widgets/live_entry_scanner.dart';
import 'package:highfive/features/feeds/data/repositories/feed_repository.dart';
import 'package:highfive/features/lineup/data/repositories/fake_lineup_repository.dart';
import 'package:highfive/features/lineup/models/lineup.dart';
import 'package:highfive/features/lineup/presentation/providers/lineup_providers.dart';
import 'package:highfive/features/performances/data/repositories/concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/dev_mock_concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_management_repository.dart';
import 'package:highfive/features/performances/models/concert_detail.dart';
import 'package:highfive/features/performances/models/concert_status.dart';
import 'package:highfive/features/performances/presentation/providers/concert_detail_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_participants_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_management_providers.dart';
import 'package:highfive/features/performances/presentation/views/concert_detail_view.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_page_header.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_venue_map.dart';
import 'package:highfive/features/schedules/data/repositories/schedule_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/booking_management_repository.dart';
import 'package:highfive/features/ticketing/data/services/booking_management_service.dart';
import 'package:highfive/features/ticketing/presentation/providers/booking_management_providers.dart';
import 'package:highfive/features/ticketing/data/repositories/live_ticket_page_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/live_ticket_sales_repository.dart';
import 'package:highfive/features/ticketing/data/services/live_ticket_page_service.dart';
import 'package:highfive/features/ticketing/data/services/live_ticket_sales_service.dart';
import 'package:highfive/features/ticketing/presentation/providers/live_ticket_page_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/live_ticket_sales_providers.dart';
import 'package:highfive/features/ticketing/presentation/views/concert_ticket_tab.dart';
import 'package:highfive/features/ticketing/presentation/widgets/concert_ticket_create_form.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_tab_list.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_top_bar.dart';
import 'package:highfive/shared/widgets/show/show_action_row.dart';

import 'package:kakao_map_sdk/kakao_map_sdk.dart' show ChannelType;

import '../features/schedules/fake_schedule_repository.dart';
import '../helpers/concert_http_adapter.dart';
import '../helpers/fake_feed_repository.dart';

const _homeKey = ValueKey('test_home');
const _myKey = ValueKey('test_my');
const _editKey = ValueKey('test_edit');

/// 예시 공연 저장소에 몇 번 물었는지 센다.
class _CountingConcertRepository implements ConcertRepository {
  final _fake = FakeConcertRepository();
  var calls = 0;

  @override
  Future<ConcertDetail> fetchDetail(int concertId) {
    calls++;
    return _fake.fetchDetail(concertId);
  }
}

class _CountingLineup extends FakeLineupRepository {
  _CountingLineup(int concertId) : super(concertIds: [concertId]);
  final requestedConcertIds = <int>[];

  @override
  Future<Lineup> getLineup(int concertId) {
    requestedConcertIds.add(concertId);
    return super.getLineup(concertId);
  }
}

/// 다른 작업이 만드는 화면 자리. 경로가 맞게 열렸는지만 본다.
GoRoute _stub(String path, {Key? key, List<RouteBase> routes = const []}) =>
    GoRoute(
      path: path,
      builder: (context, state) => Scaffold(key: key),
      routes: routes,
    );

/// 하단 탭 대신 쓰는 출발 화면들과 공연 페이지.
List<RouteBase> _routes({
  List<RouteBase> extra = const [],
  bool usesConcertMock = false,
}) => [
  _stub(AppRoutes.home, key: _homeKey),
  _stub(AppRoutes.my, key: _myKey),
  concertShowRoute(
    usesConcertMock: usesConcertMock,
    nativeAppKey: 'test-map-key',
  ),
  ...extra,
];

RouteConfiguration _configuration(List<RouteBase> routes) {
  final router = GoRouter(routes: routes);
  addTearDown(router.dispose);
  return router.configuration;
}

Future<GoRouter> _pumpRouter(
  WidgetTester tester, {
  required String initialLocation,
  List<RouteBase> extra = const [],
  ConcertRepository? concerts,
  FakeConcertParticipantsRepository? participants,
  LiveTicketPageRepository? tickets,
  LiveTicketSalesRepository? ticketSales,
  BookingManagementRepository? bookings,
  FakeLineupRepository? lineup,
  LiveEntryRepository? entry,
  bool usesConcertMock = false,
}) async {
  final router = GoRouter(
    initialLocation: initialLocation,
    routes: _routes(extra: extra, usesConcertMock: usesConcertMock),
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        concertManagementRepositoryProvider.overrideWith(
          (ref) => FakeConcertManagementRepository(
            ref.watch(concertRepositoryProvider),
            ref.watch(concertParticipantsRepositoryProvider),
          ),
        ),
        concertRepositoryProvider.overrideWithValue(
          concerts ?? FakeConcertRepository(),
        ),
        concertParticipantsRepositoryProvider.overrideWithValue(
          participants ?? FakeConcertParticipantsRepository(),
        ),
        if (lineup != null) lineupRepositoryProvider.overrideWithValue(lineup),
        if (entry != null) liveEntryRepositoryProvider.overrideWithValue(entry),
        if (tickets != null)
          liveTicketPageRepositoryProvider.overrideWithValue(tickets),
        if (bookings != null)
          bookingManagementRepositoryProvider.overrideWithValue(bookings),
        if (ticketSales != null)
          liveTicketSalesRepositoryProvider.overrideWithValue(ticketSales),
      ],
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

Finder get _editButton => find.descendant(
  of: find.byType(ConcertPageHeader),
  matching: find.byType(AppButton),
);

Finder get _backButton => find.descendant(
  of: find.byType(AppTopBar),
  matching: find.byType(AppIconButton),
);

void _stubMapSdk(WidgetTester tester) {
  // 네이티브 SDK를 띄우지 않고 공연 좌표가 티켓 미리보기까지 전달되는지 확인한다.
  final messenger = tester.binding.defaultBinaryMessenger;
  final sdk = ChannelType.sdk.channel;
  messenger.setMockMethodCallHandler(sdk, (_) async {
    throw PlatformException(code: 'unavailable');
  });
  addTearDown(() => messenger.setMockMethodCallHandler(sdk, null));
}

void main() {
  group('공연 모집 카드의 새 문의', () {
    final sample = FakeConcertRepository.sample;
    final host = sample.copyWith(
      myPermissions: const ConcertPermissions(
        isHostLeader: true,
        isTeamLeader: true,
      ),
    );
    final action = find.byType(ShowActionRow);

    testWidgets('주최 대표자가 새 문의를 누르면 받은 문의 탭을 연다', (tester) async {
      final router = await _pumpRouter(
        tester,
        initialLocation: AppRoutes.showOf('${host.concertId}'),
        concerts: FakeConcertRepository(concerts: [host]),
        extra: [_stub(AppRoutes.chat)],
      );
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(
        router.routeInformationProvider.value.uri.toString(),
        AppRoutes.chatReceived,
      );
    });

    for (final (reason, detail) in [
      ('참여 팀원', sample),
      (
        '새 문의 없음',
        host.copyWith(
          recruitment: host.recruitment!.copyWith(newInquiryCount: 0),
        ),
      ),
    ]) {
      testWidgets('$reason 상태에서는 받은 문의로 연결하지 않는다', (tester) async {
        await _pumpRouter(
          tester,
          initialLocation: AppRoutes.showOf('${detail.concertId}'),
          concerts: FakeConcertRepository(concerts: [detail]),
          extra: [_stub(AppRoutes.chat)],
        );
        expect(action, findsNothing);
      });
    }
  });

  group('hasRoutePath', () {
    test('하위 GoRoute는 go_router처럼 부모 경로에 이어 붙여 찾는다', () {
      for (final child in ['edit', '/edit']) {
        final configuration = _configuration([
          _stub(AppRoutes.home),
          _stub(AppRoutes.show, routes: [_stub(child)]),
        ]);

        expect(
          hasRoutePath(configuration, AppRoutes.showEdit),
          isTrue,
          reason: child,
        );
        expect(hasRoutePath(configuration, AppRoutes.show), isTrue);
      }
    });

    test('하단 탭 branch 안의 경로도 찾는다', () {
      final configuration = _configuration([
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) => shell,
          branches: [
            StatefulShellBranch(
              routes: [
                _stub(AppRoutes.recruit, routes: [_stub('new')]),
              ],
            ),
          ],
        ),
      ]);

      expect(hasRoutePath(configuration, AppRoutes.recruitNew), isTrue);
    });

    test('없는 경로와 앞부분만 같은 경로는 없다고 본다', () {
      final configuration = _configuration([_stub(AppRoutes.show)]);

      expect(hasRoutePath(configuration, AppRoutes.showEdit), isFalse);
      expect(hasRoutePath(configuration, '/shows'), isFalse);
    });
  });

  for (final status in ['SELLING', 'PAUSED', 'CLOSED']) {
    testWidgets('티켓이 있는 공연의 정보 탭은 $status 판매 카드만 읽고 관객 개인정보는 조회하지 않는다', (
      tester,
    ) async {
      final sample = FakeConcertRepository.sample.copyWith(
        status: ConcertStatus.selling,
        recruitment: null,
      );
      final http = ConcertHttpAdapter(
        (request) => concertResponse({
          'ticketPageId': 3,
          'slug': 'ready-page',
          'status': status,
          'price': null,
          'free': true,
          'salesLimit': 10,
          'appliedCount': 1,
          'paidCount': 1,
          'remainingCount': 9,
          'canManage': false,
          'autoClosesAt': '2030-12-07T18:00:00',
          'cancelDeadline': '2030-12-06T18:00:00',
        }),
      );
      final dio = Dio(BaseOptions(baseUrl: 'https://concert.test'))
        ..httpClientAdapter = http;
      addTearDown(() => dio.close(force: true));
      await _pumpRouter(
        tester,
        initialLocation: AppRoutes.showOf('${sample.concertId}'),
        concerts: FakeConcertRepository(concerts: [sample]),
        tickets: RemoteLiveTicketPageRepository(LiveTicketPageService(dio)),
      );
      expect(
        http.requests.single.path,
        '/api/v1/concerts/${sample.concertId}/ticket-page',
      );
      final tab = tester.widget<ConcertTicketTab>(
        find.byType(ConcertTicketTab),
      );
      expect(tab.overview, isTrue);
      expect(
        tab.applicationUriFor('ready-page').toString(),
        'https://dev-ticket.highfive-app.link/t/ready-page',
      );
      expect(find.byKey(const ValueKey('concertTicket_view')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('liveTicketSales_manage')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('live_booking_toggle')), findsNothing);
      expect(
        find.byKey(const ValueKey('concertTicket_share')),
        status == 'CLOSED' ? findsNothing : findsOneWidget,
      );
    });
  }

  testWidgets('주소의 탭으로 공연을 열고, 모르는 탭이면 정보 탭을 연다', (tester) async {
    final sample = FakeConcertRepository.sample;
    final performances = FakeConcertRepository(concerts: [sample]);
    getIt
      ..registerSingleton<FeedRepository>(FakeFeedRepository([]))
      ..registerSingleton<ScheduleRepository>(FakeScheduleRepository())
      ..registerSingleton<ConcertRepository>(performances)
      ..registerSingleton<ConcertParticipantsRepository>(
        FakeConcertParticipantsRepository(),
      );
    addTearDown(getIt.reset);
    for (final (tab, expected) in [
      (null, ConcertPageTab.info),
      ('unknown', ConcertPageTab.info),
      ('schedule', ConcertPageTab.schedule),
      ('feed', ConcertPageTab.feed),
    ]) {
      await _pumpRouter(
        tester,
        initialLocation: AppRoutes.showOf('${sample.concertId}', tab: tab),
        concerts: performances,
      );
      final tabs = tester.widget<AppTabList>(find.byType(AppTabList));
      expect(tabs.labels[tabs.selectedIndex], expected.label, reason: tab);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('장소와 주소만 있는 이전 공연은 티켓 탭에서 같은 공연의 위치를 수정할 수 있다', (tester) async {
    final sample = FakeConcertRepository.sample.copyWith(
      myPermissions: const ConcertPermissions(
        isHostLeader: true,
        isTeamLeader: true,
      ),
      performDate: '2030-12-17',
      startTime: '19:00:00',
      coordinates: null,
    );
    final http = ConcertHttpAdapter(
      (_) => concertResponse(null, status: 404, code: 'TICKET_001'),
    );
    final dio = Dio(BaseOptions(baseUrl: 'https://concert.test'))
      ..httpClientAdapter = http;
    addTearDown(() => dio.close(force: true));
    final router = await _pumpRouter(
      tester,
      initialLocation: AppRoutes.showOf('${sample.concertId}'),
      concerts: FakeConcertRepository(concerts: [sample]),
      tickets: RemoteLiveTicketPageRepository(LiveTicketPageService(dio)),
      extra: [_stub(AppRoutes.showEdit, key: _editKey)],
    );
    await tester.tap(
      find.descendant(
        of: find.byType(AppTabList),
        matching: find.text(ConcertPageTab.tickets.label),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('concertTicket_start')), findsNothing);
    final edit = find.byKey(const ValueKey('concertTicket_editVenue'));
    await tester.ensureVisible(edit);
    await tester.pumpAndSettle();
    await tester.tap(edit);
    await tester.pumpAndSettle();
    expect(
      router.state.matchedLocation,
      AppRoutes.showEditOf('${sample.concertId}'),
    );
    expect(http.requests.map((request) => request.method), ['GET']);
  });

  testWidgets('미개설 상태의 실제 공연은 티켓 탭에서 해당 공연을 조회하고 주최 권한을 전달한다', (tester) async {
    _stubMapSdk(tester);
    final http = ConcertHttpAdapter(
      (_) => concertResponse(null, status: 404, code: 'TICKET_001'),
    );
    final dio = Dio(BaseOptions(baseUrl: 'https://concert.test'))
      ..httpClientAdapter = http;
    addTearDown(() => dio.close(force: true));
    final sample = FakeConcertRepository.sample.copyWith(
      myPermissions: const ConcertPermissions(
        isHostLeader: true,
        isTeamLeader: true,
      ),
      startTime: '19:00:00',
      endTime: '21:00:00',
      coordinates: (latitude: 37.55, longitude: 126.91),
    );
    final lineup = _CountingLineup(sample.concertId);
    await _pumpRouter(
      tester,
      initialLocation: AppRoutes.showOf('${sample.concertId}'),
      concerts: FakeConcertRepository(concerts: [sample]),
      lineup: lineup,
      tickets: RemoteLiveTicketPageRepository(LiveTicketPageService(dio)),
    );
    expect(http.requests, isEmpty);
    await tester.tap(
      find.descendant(
        of: find.byType(AppTabList),
        matching: find.text(ConcertPageTab.tickets.label),
      ),
    );
    await tester.pumpAndSettle();
    final tab = tester.widget<ConcertTicketTab>(find.byType(ConcertTicketTab));
    expect(tab.isHostLeader, isTrue);
    final venueMap = tab.venueMap! as ConcertVenueMap;
    expect(venueMap.venue?.coordinates, sample.coordinates);
    // 미리보기도 긴 스크롤 안에 있어 정보 탭과 같은 방식으로 그린다.
    expect(venueMap.embedded, isTrue);
    expect(tab.performDate, sample.performDate);
    expect(tab.startTime, sample.startTime);
    expect(tab.concert.posterImageUrl, sample.posterImageUrl);
    expect(tab.concert.genres, sample.genreLabels);
    expect(tab.concert.address, sample.address);
    expect(tab.concert.endTime, sample.endTime);
    expect(lineup.requestedConcertIds, isEmpty);
    final result = await tab.loadPreviewBands!();
    expect(lineup.requestedConcertIds, [sample.concertId]);
    final source = await FakeLineupRepository(concertIds: [sample.concertId])
        .getLineup(sample.concertId);
    expect(
      result.map((band) => band.name),
      source.teams.map((team) => team.band.name),
    );
    for (final (index, team) in source.teams.indexed) {
      expect(result[index].order, team.lineupOrder);
      expect(result[index].memberCount, team.band.memberCount);
      expect(result[index].setlistPreview, team.setlistPreview);
      expect(result[index].setlistTotalCount, team.setlistTotalCount);
    }
    expect(http.requests.map((req) => (req.method, req.path)), [
      ('GET', '/api/v1/concerts/${sample.concertId}/ticket-page'),
    ]);
  });

  for (final recreate in [false, true]) {
    final flow = recreate ? '재개설' : '신규 개설';
    testWidgets('직접 들어온 공연에서 티켓 $flow 중 상단·시스템 뒤로는 이전 입력 단계로 간다', (
      tester,
    ) async {
      _stubMapSdk(tester);
      final sample = FakeConcertRepository.sample.copyWith(
        coordinates: (latitude: 37.55, longitude: 126.91),
        status: recreate ? ConcertStatus.saleClosed : ConcertStatus.recruiting,
        myPermissions: const ConcertPermissions(
          isHostLeader: true,
          isTeamLeader: true,
        ),
        performDate: '2030-12-17',
        startTime: '19:00:00',
      );
      final showPath = AppRoutes.showOf('${sample.concertId}');
      final http = ConcertHttpAdapter((request) {
        if (request.method != 'GET' || !request.path.endsWith('/ticket-page')) {
          throw StateError('단계를 이동할 때 저장 또는 추가 조회를 호출했어요.');
        }
        if (!recreate) {
          return concertResponse(null, status: 404, code: 'TICKET_001');
        }
        return concertResponse({
          'ticketPageId': 3,
          'slug': 'ticket-test',
          'status': 'CLOSED',
          'price': null,
          'free': true,
          'salesLimit': 10,
          'appliedCount': 0,
          'paidCount': 0,
          'remainingCount': 10,
          'canManage': true,
          'autoClosesAt': '2030-12-17T19:00:00',
          'cancelDeadline': '2030-12-17T19:00:00',
        });
      });
      final dio = Dio(BaseOptions(baseUrl: 'https://concert.test'))
        ..httpClientAdapter = http;
      addTearDown(() => dio.close(force: true));
      final router = await _pumpRouter(
        tester,
        initialLocation: showPath,
        concerts: FakeConcertRepository(concerts: [sample]),
        tickets: RemoteLiveTicketPageRepository(LiveTicketPageService(dio)),
        ticketSales: LiveTicketSalesRepository(LiveTicketSalesService(dio)),
      );
      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      Finder byId(String id) => find.byKey(ValueKey(id));
      Future<void> enter(String field, String value) async {
        final target = byId('ticketCreate_$field');
        await tester.ensureVisible(target);
        await tester.enterText(target, value);
        await tester.pump();
      }

      if (!recreate) {
        await tap(
          find.descendant(
            of: find.byType(AppTabList),
            matching: find.text(ConcertPageTab.tickets.label),
          ),
        );
      }
      final tab = tester.widget<ConcertTicketTab>(
        find.byType(ConcertTicketTab),
      );
      if (recreate) {
        await tap(byId('liveTicketSales_recreate'));
        await tap(
          find
              .descendant(
                of: find.byType(AppDialog),
                matching: find.byType(AppButton),
              )
              .last,
        );
      } else {
        await tap(byId('concertTicket_start'));
      }
      expect(find.byType(ConcertPageHeader), findsNothing);
      expect(find.byType(AppTabList), findsNothing);
      final form = tester.widget<ConcertTicketCreateForm>(
        find.byType(ConcertTicketCreateForm),
      );
      expect(form.concert, same(tab.concert));
      expect(form.venueMap, same(tab.venueMap));
      expect(form.concert.coordinates, sample.coordinates);
      expect(form.loadPreviewBands, same(tab.loadPreviewBands));
      await enter('price', '15000');
      await enter('salesLimit', '20');
      await enter('bankName', '가상 은행');
      await enter('accountNumber', '000-000');
      await enter('accountHolder', '가상 예금주');
      await tap(byId('ticketCreate_next'));
      await enter('intro', '입력한 공연 소개');
      await tap(byId('ticketCreate_next'));
      expect(byId('ticketCreate_contactPhone'), findsOneWidget);

      await tap(_backButton);
      expect(router.state.matchedLocation, showPath);
      expect(byId('ticketCreate_intro'), findsOneWidget);
      expect(find.text('입력한 공연 소개'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, showPath);
      expect(find.byKey(_homeKey), findsNothing);
      expect(byId('ticketCreate_price'), findsOneWidget);
      expect(find.text('15,000'), findsOneWidget);
      expect(find.text('000-000'), findsOneWidget);
      expect(http.requests.map((request) => request.method), ['GET']);
    });
  }

  testWidgets('티켓 필터에는 더보기가 없고 입장 주소를 직접 열어도 권한이 거절되면 스캔을 숨긴다', (tester) async {
    final sample = FakeConcertRepository.sample;
    final id = sample.concertId;
    final http = ConcertHttpAdapter((request) {
      if (request.path.endsWith('/bookings')) {
        return concertResponse({
          'canManagePayment': false,
          'canViewPhone': false,
          'bookings': [],
          'counts': {},
        });
      }
      if (request.path.endsWith('/summary')) {
        const zero = {'amount': 0, 'canceledAmount': 0, 'canceledQuantity': 0};
        return concertResponse({'total': zero, 'none': zero, 'bands': []});
      }
      if (request.path.endsWith('/entry/status')) {
        return concertResponse(null, status: 403, code: 'AUTH_005');
      }
      if (request.path.endsWith('/ticket-page')) {
        return concertResponse({
          'ticketPageId': 3,
          'slug': 'entry-test',
          'status': 'SELLING',
          'price': null,
          'free': true,
          'salesLimit': 10,
          'appliedCount': 1,
          'paidCount': 1,
          'remainingCount': 9,
          'canManage': false,
          'autoClosesAt': '2030-12-07T18:00:00',
          'cancelDeadline': '2030-12-06T18:00:00',
        });
      }
      throw StateError('예상하지 않은 요청');
    });
    final dio = Dio(BaseOptions(baseUrl: 'https://concert.test'))
      ..httpClientAdapter = http;
    addTearDown(() => dio.close(force: true));
    final router = await _pumpRouter(
      tester,
      initialLocation: AppRoutes.showOf('$id'),
      concerts: FakeConcertRepository(concerts: [sample]),
      extra: [concertEntryRoute()],
      tickets: RemoteLiveTicketPageRepository(LiveTicketPageService(dio)),
      bookings: BookingManagementRepository(BookingManagementService(dio)),
      entry: LiveEntryRepository(LiveEntryService(dio)),
    );
    await tester.tap(
      find.descendant(
        of: find.byType(AppTabList),
        matching: find.text(ConcertPageTab.tickets.label),
      ),
    );
    await tester.pumpAndSettle();
    final teamFilter = find.byKey(const ValueKey('live_booking_band_picker'));
    expect(teamFilter, findsOneWidget);
    expect(find.byKey(const ValueKey('concertTicket_tools')), findsNothing);
    expect(find.byKey(const ValueKey('concertTicket_openEntry')), findsNothing);
    expect(
      http.requests.where((r) => r.path.endsWith('/entry/status')),
      isEmpty,
    );

    unawaited(router.push<void>(AppRoutes.showEntryOf('$id')));
    await tester.pumpAndSettle();
    expect(find.byType(LiveConcertEntryView), findsOneWidget);
    expect(find.byType(LiveEntryScanner), findsNothing);
    expect(
      http.requests.where((r) => r.path.endsWith('/entry/status')),
      hasLength(1),
    );
    router.pop();
    await tester.pumpAndSettle();
    expect(find.byType(ConcertTicketTab), findsOneWidget);
    expect(teamFilter, findsOneWidget);
    expect(
      http.requests.where((r) => r.path.endsWith('/bookings')),
      hasLength(2),
    );
    expect(http.requests.every((r) => r.method == 'GET'), isTrue);
  });

  testWidgets('잘못된 공연 및 개발 예시의 입장 경로는 실제 입장 현황을 조회하지 않는다', (tester) async {
    final router = await _pumpRouter(
      tester,
      initialLocation: AppRoutes.showEntryOf('0'),
      extra: [concertEntryRoute(usesConcertMock: true)],
    );
    expect(find.byKey(_homeKey), findsOneWidget);
    router.go(
      AppRoutes.showEntryOf('${DevMockConcertRepository.mockConcertId}'),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(_homeKey), findsOneWidget);
    expect(find.byType(LiveConcertEntryView), findsNothing);
  });

  testWidgets('개발용 예시 공연에는 실제 티켓 관리 탭이 없다', (tester) async {
    const id = DevMockConcertRepository.mockConcertId;
    final sample = FakeConcertRepository.sample.copyWith(concertId: id);
    await _pumpRouter(
      tester,
      initialLocation: AppRoutes.showOf('$id'),
      usesConcertMock: true,
      concerts: FakeConcertRepository(concerts: [sample]),
      participants: FakeConcertParticipantsRepository(
        participants: {id: FakeConcertParticipantsRepository.sample},
      ),
    );
    expect(find.byType(ConcertPageHeader), findsOneWidget);
    expect(
      tester.widget<AppTabList>(find.byType(AppTabList)).labels,
      isNot(contains(ConcertPageTab.tickets.label)),
    );
    expect(find.byType(ConcertTicketTab), findsNothing);
  });

  testWidgets('수정 화면이 같은 라우트 표에 있으면 정보 수정으로 그 화면에 간다', (tester) async {
    final router = await _pumpRouter(
      tester,
      initialLocation: AppRoutes.showOf('12'),
      extra: [_stub(AppRoutes.showEdit, key: _editKey)],
    );

    await tester.tap(_editButton);
    await tester.pumpAndSettle();

    expect(find.byKey(_editKey), findsOneWidget);
    expect(router.state.matchedLocation, AppRoutes.showEditOf('12'));
  });

  testWidgets('수정 화면이 라우트 표에 없으면 정보 수정 버튼은 비활성이다', (tester) async {
    await _pumpRouter(tester, initialLocation: AppRoutes.showOf('12'));

    expect(tester.widget<AppButton>(_editButton).onPressed, isNull);
  });

  testWidgets('다른 화면에서 열면 상단·시스템 뒤로 가기 모두 그 화면으로 돌아간다', (tester) async {
    final router = await _pumpRouter(tester, initialLocation: AppRoutes.my);

    for (final back in [
      () => tester.tap(_backButton),
      () => tester.binding.handlePopRoute(),
    ]) {
      unawaited(router.push(AppRoutes.showOf('12')));
      await tester.pumpAndSettle();
      expect(find.byType(ConcertDetailView), findsOneWidget);

      await back();
      await tester.pumpAndSettle();

      expect(find.byType(ConcertDetailView), findsNothing);
      expect(find.byKey(_myKey), findsOneWidget);
    }
  });

  testWidgets('스택에 이전 화면이 없으면 상단·시스템 뒤로 가기 모두 홈으로 간다', (tester) async {
    for (final back in [
      () => tester.tap(_backButton),
      () => tester.binding.handlePopRoute(),
    ]) {
      final router = await _pumpRouter(
        tester,
        initialLocation: AppRoutes.showOf('12'),
      );

      await back();
      await tester.pumpAndSettle();

      expect(find.byKey(_homeKey), findsOneWidget);
      expect(router.state.matchedLocation, AppRoutes.home);
    }
  });

  testWidgets('10진수 양의 정수가 아닌 공연 주소는 저장소에 묻지 않고 없는 공연으로 안내한다', (tester) async {
    for (final showId in ['0xC', '012', '-1', '+12', 'abc']) {
      final repository = _CountingConcertRepository();
      await _pumpRouter(
        tester,
        initialLocation: '/shows/$showId',
        concerts: repository,
      );

      expect(
        find.byKey(ConcertDetailView.notFoundKey),
        findsOneWidget,
        reason: showId,
      );
      expect(repository.calls, 0, reason: showId);
    }
  });
}
