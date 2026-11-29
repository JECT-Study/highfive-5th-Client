import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/di.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/core/di/locator.dart';
import 'package:highfive/features/performances/data/repositories/concert_participants_repository.dart';
import 'package:highfive/features/performances/models/concert_lineup_unavailable.dart';
import 'package:highfive/features/performances/presentation/providers/concert_participants_providers.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    final previous = SharedPreferencesAsyncPlatform.instance;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
  });
  tearDown(() => getIt.reset());

  for (final flavor in Flavor.values) {
    test('${flavor.name} 실제 DI는 샘플·실제 공연 모두 라인업 미연동으로 구분한다', () async {
      setupDi(AppEnv.forFlavorName(flavor.name));
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(
        container.read(concertParticipantsRepositoryProvider),
        same(getIt<ConcertParticipantsRepository>()),
      );
      for (final id in [12, 84]) {
        final provider = concertParticipantsProvider(id);
        final subscription = container.listen(provider, (_, _) {});
        addTearDown(subscription.close);
        await expectLater(
          container.read(provider.future),
          throwsA(isA<ConcertLineupUnavailable>()),
        );
      }
    });
  }
}
