import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/di.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/core/di/locator.dart';
import 'package:highfive/core/storage/secure_store.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:highfive/features/performances/data/repositories/concert_creation_repository.dart';
import 'package:highfive/features/performances/data/repositories/host_band_repository.dart';
import 'package:highfive/features/performances/models/concert_creation_failure.dart';
import 'package:highfive/features/performances/models/concert_draft.dart';
import 'package:highfive/features/performances/models/concert_genre.dart';
import 'package:highfive/features/performances/models/host_band.dart';

final _draft = ConcertDraft(
  title: '공연',
  genres: const {ConcertGenre.rock},
  recruitTeamCount: 1,
  performDate: DateTime(2026, 12, 20),
  rentalFeeUndecided: true,
  rentalFeeText: '',
);

void _setup(Flavor flavor, {bool mock = false}) {
  setupDi(
    AppEnv(
      flavor: flavor,
      apiBaseUrl: 'https://example.test',
      kakaoNativeAppKey: '',
      googleIosClientId: '',
      googleServerClientId: '',
      concertMockEnabled: mock,
    ),
  );
}

void main() {
  setUp(() {
    final previous = SharedPreferencesAsyncPlatform.instance;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
    FlutterSecureStorage.setMockInitialValues({
      SecureStore.accessTokenKey: 'test-access',
    });
    addTearDown(() => getIt.reset());
  });
  for (final flavor in Flavor.values) {
    test('${flavor.name} 로그인 계정 대표 밴드 조회 → 검증된 ID로 1회 생성', () async {
      _setup(flavor, mock: flavor == Flavor.prod);
      final calls = <RequestOptions>[];
      final releasePost = Completer<void>();
      final postReceived = Completer<void>();
      getIt<Dio>().interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) async {
            calls.add(options);
            final create = options.method == 'POST';
            if (create) {
              postReceived.complete();
              await releasePost.future;
            }
            final status = create ? 201 : 200;
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: status,
                data: {
                  'status': status,
                  'code': 'COMMON_000',
                  'message': '',
                  'data': create
                      ? {'concertId': 12}
                      : {
                          'bands': [
                            {
                              'bandId': 4,
                              'name': '멤버 밴드',
                              'role': 'MEMBER',
                              'inviteCode': 'a',
                              'profileImageUrl': null,
                            },
                            {
                              'bandId': 3,
                              'name': '대표 밴드',
                              'role': 'LEADER',
                              'inviteCode': 'b',
                              'profileImageUrl': null,
                            },
                          ],
                        },
                },
              ),
            );
          },
        ),
      );
      final repository = getIt<ConcertCreationRepository>();
      final bands = await getIt<HostBandRepository>().fetchHostBands();
      final band = bands.single;
      expect(band.id, 3);
      expect(band.name, '대표 밴드');
      expect(band.isFixture, isFalse);
      const forged = HostBand.authenticated(id: 3, name: '대표 밴드');
      await expectLater(
        repository.create(forged, _draft),
        throwsA(isA<ConcertCreationFailure>()),
      );
      await expectLater(
        repository.create(FakeHostBandRepository.devBands.first, _draft),
        throwsA(isA<ConcertCreationFailure>()),
      );
      final created = repository.create(band, _draft);
      await postReceived.future;
      await expectLater(
        repository.create(band, _draft),
        throwsA(isA<ConcertCreationFailure>()),
      );
      releasePost.complete();
      expect(await created, 12);
      repository.clearSession();
      final nextBand =
          (await getIt<HostBandRepository>().fetchHostBands()).single;
      expect(repository.blockReasonFor(nextBand), isNull);
      await expectLater(
        repository.create(band, _draft),
        throwsA(isA<ConcertCreationFailure>()),
      );
      expect(calls.map((r) => '${r.method} ${r.path}'), [
        'GET /api/v1/users/me/bands',
        'GET /api/v1/users/me/bands',
        'POST /api/v1/concerts',
        'GET /api/v1/users/me/bands',
      ]);
      expect(calls[2].data['bandId'], 3);
      expect(
        calls.every((r) => r.headers['Authorization'] == 'Bearer test-access'),
        isTrue,
      );
    });
  }
  test('명시적 dev 목업만 선택한 임시 밴드로 음수 ID를 만든다', () async {
    _setup(Flavor.dev, mock: true);
    final calls = <String>[];
    getIt<Dio>().interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          calls.add(options.path);
          handler.reject(DioException(requestOptions: options));
        },
      ),
    );
    final bands = await getIt<HostBandRepository>().fetchHostBands();
    expect(bands.every((b) => b.isFixture), isTrue);
    expect(
      await getIt<ConcertCreationRepository>().create(bands.first, _draft),
      isNegative,
    );
    expect(calls, isEmpty);
  });
}
