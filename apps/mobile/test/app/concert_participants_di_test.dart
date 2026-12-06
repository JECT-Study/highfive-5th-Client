import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/di.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/core/di/locator.dart';
import 'package:highfive/features/performances/data/repositories/concert_participants_repository.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/performances/presentation/providers/concert_participants_providers.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../helpers/concert_http_adapter.dart';

void main() {
  setUp(() {
    final previous = SharedPreferencesAsyncPlatform.instance;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
  });
  tearDown(() => getIt.reset());

  for (final flavor in Flavor.values) {
    test('${flavor.name} 기본 DI는 현재 공연 라인업을 서버에서 읽고 접근 거부를 유지한다', () async {
      setupDi(AppEnv.forFlavorName(flavor.name));
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(
        container.read(concertParticipantsRepositoryProvider),
        same(getIt<ConcertParticipantsRepository>()),
      );
      final http = ConcertHttpAdapter(
        (request) => request.path.contains('/12/')
            ? concertResponse(null, status: 403, code: 'AUTH_005')
            : concertResponse({
                'teams': [
                  {
                    'isHost': true,
                    'band': {
                      'bandId': 10,
                      'name': '호스트',
                      'profileImageUrl': null,
                      'genres': [],
                      'memberCount': 3,
                    },
                  },
                ],
                'emptySlotCount': 2,
              }),
      );
      getIt<Dio>()
        ..interceptors.clear()
        ..httpClientAdapter = http;
      for (final id in [12, 84]) {
        final provider = concertParticipantsProvider(id);
        final subscription = container.listen(provider, (_, _) {});
        addTearDown(subscription.close);
        if (id == 12) {
          await expectLater(
            container.read(provider.future),
            throwsA(
              isA<ApiException>().having((e) => e.code, 'code', 'AUTH_005'),
            ),
          );
        } else {
          final roster = await container.read(provider.future);
          expect(roster.teams.single.bandId, 10);
          expect(roster.emptySlotCount, 2);
        }
      }
      expect(http.requests.map((r) => (r.method, r.path)), [
        ('GET', '/api/v1/concerts/12/lineup'),
        ('GET', '/api/v1/concerts/84/lineup'),
      ]);
    });
  }
}
