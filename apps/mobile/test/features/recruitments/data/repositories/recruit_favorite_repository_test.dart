import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/di.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/core/di/locator.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_favorite_repository.dart';
import 'package:highfive/features/recruitments/models/recruit_post_failure.dart';
import 'package:highfive/features/recruitments/models/recruit_post_summary.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

List<int> _ids(Iterable<RecruitPostSummary> posts) => [
  for (final post in posts) post.recruitPostId,
];

void main() {
  group('Fake', () {
    test('예시 공고를 돌려주고, 찜을 풀면 빠지고 다시 찜하면 맨 앞으로 온다', () async {
      final repository = FakeRecruitFavoriteRepository();
      final first = await repository.fetchFavorites();
      expect(_ids(first), [-990201, -990202, -990203]);
      expect(first.every((post) => post.favorite), isTrue);
      expect(first.first.closed, isTrue);

      await repository.setFavorite(-990202, favorite: false);
      expect(_ids(await repository.fetchFavorites()), [-990201, -990203]);

      await repository.setFavorite(-990202, favorite: true);
      expect(_ids(await repository.fetchFavorites()), [
        -990202,
        -990201,
        -990203,
      ]);
    });

    test('예시 공고 ID는 모두 음수라 서버로 나가지 않는다', () {
      expect(
        FakeRecruitFavoriteRepository.samples().map(
          (post) => post.recruitPostId,
        ),
        everyElement(isNegative),
      );
    });

    test('같은 요청을 다시 보내도 결과가 같다', () async {
      final repository = FakeRecruitFavoriteRepository();

      await repository.setFavorite(-990201, favorite: false);
      await repository.setFavorite(-990201, favorite: false);
      await repository.setFavorite(-990203, favorite: true);

      expect(_ids(await repository.fetchFavorites()), [-990202, -990203]);
    });
  });

  group('DI', () {
    setUp(() {
      final previous = SharedPreferencesAsyncPlatform.instance;
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
    });
    tearDown(() => getIt.reset());

    for (final flavor in Flavor.values) {
      test('${flavor.name} 기본은 찜 목록 API가 없어 읽기 실패다 (예시 ID를 보이지 않는다)', () async {
        setupDi(AppEnv.forFlavorName(flavor.name));

        await expectLater(
          getIt<RecruitFavoriteRepository>().fetchFavorites(),
          throwsA(isA<RecruitPostFailure>()),
        );
      });
    }

    test('dev MOCK_CONCERT에서는 예시 공고를 보인다', () async {
      setupDi(
        const AppEnv(
          flavor: Flavor.dev,
          apiBaseUrl: 'https://example.invalid',
          kakaoNativeAppKey: '',
          googleIosClientId: '',
          googleServerClientId: '',
          concertMockEnabled: true,
        ),
      );

      expect(
        getIt<RecruitFavoriteRepository>(),
        isA<FakeRecruitFavoriteRepository>(),
      );
    });
  });
}
