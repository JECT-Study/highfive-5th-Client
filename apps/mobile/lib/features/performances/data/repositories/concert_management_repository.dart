import 'concert_participants_repository.dart';
import 'concert_repository.dart';

/// 현재 로그인 세션에 속하는 공연 조회와 관리 명령.
abstract interface class ConcertManagementRepository
    implements ConcertRepository, ConcertParticipantsRepository {
  bool usesLocalManagement(int concertId);
  bool get active;
  Stream<void> get sessionEnded;
  void endSession();
  Future<void> deleteConcert(int concertId);
  Future<void> removeBand(int concertId, int bandId);
}
