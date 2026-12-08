import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/di.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/core/di/locator.dart';
import 'package:highfive/features/account/data/repositories/account_repository.dart';
import 'package:highfive/features/account/data/repositories/dev_mock_account_repository.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

AppEnv _env(Flavor flavor, {String accountMock = ''}) => AppEnv(
  flavor: flavor,
  apiBaseUrl: 'http://localhost',
  kakaoNativeAppKey: 'test',
  googleIosClientId: 'test',
  googleServerClientId: 'test',
  accountMock: accountMock,
);

void main() {
  setUp(() {
    final previous = SharedPreferencesAsyncPlatform.instance;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
  });
  tearDown(() => getIt.reset());

  test('dev MOCK_ACCOUNT면 고른 경우로 탈퇴를 흉내 낸다', () {
    setupDi(_env(Flavor.dev, accountMock: 'solo'));

    final repository = getIt<AccountRepository>();

    expect(repository, isA<DevMockAccountRepository>());
    expect(
      (repository as DevMockAccountRepository).scenario,
      DevAccountScenario.solo,
    );
  });

  for (final (flavor, mock) in [(Flavor.dev, ''), (Flavor.prod, 'solo')]) {
    test('${flavor.name} (MOCK_ACCOUNT="$mock")은 실제 저장소를 쓴다', () {
      setupDi(_env(flavor, accountMock: mock));

      expect(getIt<AccountRepository>(), isA<RemoteAccountRepository>());
    });
  }

  test('모르는 MOCK_ACCOUNT 이름이면 시작할 때 실패한다', () {
    expect(
      () => setupDi(_env(Flavor.dev, accountMock: 'leader')),
      throwsArgumentError,
    );
  });
}
