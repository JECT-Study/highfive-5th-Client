import 'package:highfive/core/di/locator.dart';
import 'package:highfive/features/performances/data/repositories/concert_management_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_management_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';

/// 실제 앱의 ConcertSessionScope는 유지하고 서버 대신 세션별 공연 fixture를 제공한다.
void registerLineupConcertFixture() {
  getIt.registerFactory<ConcertManagementRepository>(
    () => FakeConcertManagementRepository(
      FakeConcertRepository(),
      FakeConcertParticipantsRepository(),
    ),
  );
}
