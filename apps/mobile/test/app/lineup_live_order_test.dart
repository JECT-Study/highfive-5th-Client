import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/app.dart';
import 'package:highfive/app/di.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/core/di/locator.dart';
import 'package:highfive/core/storage/secure_store.dart';
import 'package:highfive/features/auth/presentation/view_models/session_view_model.dart';
import 'package:highfive/features/lineup/presentation/views/lineup_view.dart';
import 'package:highfive/features/lineup/presentation/views/setlist_view.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../helpers/concert_http_adapter.dart';

const _lineup = '/api/v1/concerts/84/lineup';

Map<String, Object?> _lineupData(List<int> bands) => {
  'teams': [
    for (final (index, id) in bands.indexed)
      {
        'concertTeamId': id + 100,
        'isHost': id == 9,
        'lineupOrder': index + 1,
        'band': {
          'bandId': id,
          'name': '테스트 팀 $id',
          'genres': ['ROCK'],
          'memberCount': 3,
        },
        'setlistPreview': ['첫 곡'],
        'setlistTotalCount': 2,
      },
  ],
  'emptySlotCount': 1,
};

void main() {
  testWidgets('실공연에서 순서를 저장하고 카드와 직접 주소로 팀 권한에 맞는 셋리스트를 연다', (tester) async {
    final preferences = SharedPreferencesAsyncPlatform.instance;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = preferences);
    FlutterSecureStorage.setMockInitialValues({
      SecureStore.accessTokenKey: 'test',
    });
    setupDi(
      const AppEnv(
        flavor: Flavor.prod,
        apiBaseUrl: 'https://fixture.invalid',
        kakaoNativeAppKey: '',
        googleIosClientId: '',
        googleServerClientId: '',
      ),
    );
    addTearDown(() => getIt.reset());

    var bands = [9, 21, 37];
    List<Object?> hostSongs = [];
    const hostSetlist = '/api/v1/concerts/84/teams/9/setlist';
    final http = ConcertHttpAdapter((request) {
      if (request.path == _lineup) {
        if (request.method == 'GET') return concertResponse(_lineupData(bands));
        if (request.method == 'PUT') {
          final body = request.data as Map<String, Object?>;
          bands = List<int>.from(body['bandIds']! as List);
          return concertResponse({});
        }
      }
      if (request.path == '/api/v1/concerts/84' && request.method == 'GET') {
        return concertResponse(concertData());
      }
      if (request.path == '/api/v1/songs' && request.method == 'GET') {
        expect(request.queryParameters['keyword'], 'Oasis');
        return concertResponse({
          'songs': [
            {
              'trackId': 'a123',
              'songTitle': 'Live search',
              'artist': 'Oasis',
              'durationSeconds': 200,
            },
          ],
        });
      }
      if (request.path == hostSetlist && request.method == 'PUT') {
        hostSongs = (request.data as Map)['songs'] as List;
        return concertResponse({});
      }
      for (final bandId in bands) {
        if (request.path == '/api/v1/concerts/84/teams/$bandId/setlist' &&
            request.method == 'GET') {
          return concertResponse({
            'band': {
              'bandId': bandId,
              'name': '테스트 팀 $bandId',
              'genres': [],
              'memberCount': 1,
            },
            'isHost': bandId == 9,
            'canEdit': bandId == 9,
            'songs': bandId == 9 ? hostSongs : [],
          });
        }
      }
      throw StateError('예상하지 않은 요청 ${request.method} ${request.path}');
    });
    final dio = getIt<Dio>()..httpClientAdapter = http;
    addTearDown(() => dio.close(force: true));
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(sessionProvider.future);
    final router = container.read(routerProvider);
    final path = AppRoutes.showLineupOf(84);
    router.go(path);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const HighfiveApp(),
      ),
    );
    await tester.pumpAndSettle();

    final host = find.byKey(LineupView.teamKey(9));
    final other = find.byKey(LineupView.teamKey(21));
    expect(tester.getCenter(host).dy, lessThan(tester.getCenter(other).dy));

    final distance = tester.getCenter(other).dy - tester.getCenter(host).dy;
    final drag = await tester.startGesture(tester.getCenter(host));
    await tester.pump(kLongPressTimeout);
    for (var step = 0; step < 10; step++) {
      await drag.moveBy(Offset(0, (distance + 12) / 10));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    await drag.up();
    await tester.pumpAndSettle();

    expect(http.requests.map((request) => request.method), [
      'GET',
      'PUT',
      'GET',
    ]);
    expect(http.bodies[1], {
      'bandIds': [21, 9, 37],
    });
    expect(tester.getCenter(other).dy, lessThan(tester.getCenter(host).dy));

    await tester.tap(host);
    await tester.pumpAndSettle();
    expect(find.byKey(SetlistView.emptyAddKey), findsOneWidget);
    await tester.tap(find.byKey(SetlistView.emptyAddKey));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'Oasis');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('songAdd_resultAdd_0')));
    await tester.pumpAndSettle();
    // 실공연에서 검색 ID가 없는 입력은 자작곡으로만 저장할 수 있다.
    final original = find.byKey(const ValueKey('songAdd_original'));
    await tester.ensureVisible(original);
    await tester.tap(original);
    await tester.pumpAndSettle();
    final title = find.byKey(const ValueKey('songManual_title'));
    await tester.ensureVisible(title);
    await tester.enterText(title, '직접 만든 곡');
    await tester.pumpAndSettle();
    final submit = find.byKey(const ValueKey('songManual_submit'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(hostSongs, isEmpty);
    await tester.tap(find.byKey(SetlistView.doneKey));
    await tester.pumpAndSettle();
    expect(hostSongs, [
      {
        'type': 'SEARCHED',
        'trackId': 'a123',
        'songTitle': 'Live search',
        'artist': 'Oasis',
        'durationSeconds': 200,
      },
      {'type': 'ORIGINAL', 'songTitle': '직접 만든 곡'},
    ]);
    expect(find.byKey(SetlistView.songKey(0)), findsOneWidget);
    expect(find.byKey(SetlistView.songKey(1)), findsOneWidget);
    router.go(AppRoutes.showSetlistOf('84', '21'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.showSetlistOf('84', '21'));
    expect(find.byType(SetlistView), findsOneWidget);
    expect(find.byKey(SetlistView.emptyAddKey), findsNothing);
    expect(http.requests.last.path, '/api/v1/concerts/84/teams/21/setlist');
    expect(tester.takeException(), isNull);
  });
}
