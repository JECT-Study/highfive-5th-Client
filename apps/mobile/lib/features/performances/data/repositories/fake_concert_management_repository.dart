import 'session_concert_management_repository.dart';

/// 테스트·미리보기에 쓰는 세션 한정 공연 관리 저장소.
class FakeConcertManagementRepository
    extends SessionConcertManagementRepository {
  FakeConcertManagementRepository(super.details, super.participantReads)
    : super.local();
}
