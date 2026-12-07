import 'package:dio/dio.dart';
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
  testWidgets('실공연에서 팀을 끌어 전체 순서를 저장하고 미배포 셋리스트는 열지 않는다', (tester) async {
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
    final http = ConcertHttpAdapter((request) {
      if (request.path == _lineup) {
        if (request.method == 'GET') return concertResponse(_lineupData(bands));
        if (request.method == 'PUT') {
          final body = request.data as Map<String, Object?>;
          bands = List<int>.from(body['bandIds']! as List);
          return concertResponse({});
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
    expect(find.byKey(LineupView.positionKey(0)), findsNothing);
    await tester.tap(host);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, path);
    expect(find.byType(SetlistView), findsNothing);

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

    router.go(AppRoutes.showSetlistOf('84', '21'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, path);
    expect(find.byType(LineupView), findsOneWidget);
    expect(find.byType(SetlistView), findsNothing);
    expect(http.requests.every((request) => request.path == _lineup), isTrue);
    expect(tester.takeException(), isNull);
  });
}
