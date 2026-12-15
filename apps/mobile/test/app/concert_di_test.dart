import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/di.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/core/di/locator.dart';
import 'package:highfive/features/performances/data/repositories/concert_edit_repository.dart';
import 'package:highfive/features/performances/data/repositories/concert_repository.dart';
import 'package:highfive/features/performances/models/concert_edit_failure.dart';
import 'package:highfive/features/performances/models/concert_edit_form.dart';
import 'package:highfive/features/performances/models/concert_update.dart';
import 'package:highfive/features/performances/presentation/providers/concert_detail_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_edit_providers.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../helpers/concert_http_adapter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    final previous = SharedPreferencesAsyncPlatform.instance;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    FlutterSecureStorage.setMockInitialValues({});
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
  });
  tearDown(() => getIt.reset());

  for (final flavor in Flavor.values) {
    test('${flavor.name} 기본 DI의 공용 GET과 PUT이 실제 repository를 사용한다', () async {
      final env = AppEnv.forFlavorName(flavor.name);
      setupDi(env);
      final adapter = ConcertHttpAdapter(
        (request) =>
            concertResponse(request.method == 'GET' ? concertData() : {}),
      );
      final dio = getIt<Dio>()..httpClientAdapter = adapter;
      addTearDown(() => dio.close(force: true));
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final subscription = container.listen(
        concertDetailProvider(84),
        (previous, next) {},
      );
      addTearDown(subscription.close);

      final detail = await container.read(concertDetailProvider(84).future);
      final edits = container.read(concertEditRepositoryProvider);
      final form = ConcertEditForm(detail)..title = 'DI 수정 공연';
      await edits.update(detail.concertId, form.toUpdate());

      expect(getIt<ConcertRepository>(), isA<RemoteConcertRepository>());
      expect(edits, isA<RemoteConcertEditRepository>());
      expect(edits, same(getIt<ConcertEditRepository>()));
      expect(
        container.read(concertRepositoryProvider),
        same(getIt<ConcertRepository>()),
      );
      expect(detail.concertId, 84);
      expect(detail.version, 17);
      expect(detail.myPermissions.isHostLeader, isFalse);
      expect(detail.myPermissions.isTeamLeader, isTrue);
      expect(adapter.requests.map((r) => r.method), ['GET', 'PUT']);
      expect(
        adapter.requests.map((r) => r.uri.toString()),
        List.filled(2, '${env.apiBaseUrl}/api/v1/concerts/84'),
      );
      expect(adapter.bodies.last, {
        'title': 'DI 수정 공연',
        'genres': ['ROCK', 'INDIE'],
        'genreCustomName': null,
        'recruitTeamCount': 4,
        'performDate': null,
        'startTime': null,
        'endTime': null,
        'place': null,
        'address': null,
        'region': 'SEOUL',
        'latitude': null,
        'longitude': null,
        'rentalFee': null,
        'posterImageUrl': 'https://images.example/poster.png',
        'version': 17,
      });
    });

    test('${flavor.name} 기본 인터셉터도 409 충돌 PUT을 자동 재전송하지 않는다', () async {
      setupDi(AppEnv.forFlavorName(flavor.name));
      final adapter = ConcertHttpAdapter(
        (_) => concertResponse(null, status: 409, code: 'CONCERT_012'),
      );
      final dio = getIt<Dio>()..httpClientAdapter = adapter;
      addTearDown(() => dio.close(force: true));
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final edits = container.read(concertEditRepositoryProvider);

      await expectLater(
        edits.update(
          84,
          const ConcertUpdate(
            title: '충돌 공연',
            genres: ['ROCK'],
            recruitTeamCount: 4,
            performDate: null,
            startTime: null,
            endTime: null,
            place: null,
            address: null,
            region: null,
            rentalFee: null,
            posterImageUrl: null,
            version: 17,
          ),
        ),
        throwsA(
          isA<ConcertEditFailure>().having(
            (e) => e.reason,
            'reason',
            ConcertEditFailureReason.conflict,
          ),
        ),
      );
      expect(adapter.requests, hasLength(1));
      expect(adapter.requests.single.method, 'PUT');
      expect(adapter.requests.single.path, '/api/v1/concerts/84');
    });
  }
}
