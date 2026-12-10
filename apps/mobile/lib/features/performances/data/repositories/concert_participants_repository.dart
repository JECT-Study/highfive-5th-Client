import '../../models/concert_lineup_unavailable.dart';
import '../../models/concert_participant.dart';
import '../services/concert_detail_service.dart';

/// 참여 밴드 조회 계약. 라인업 응답에서 밴드 표시 정보와 빈자리 수를 함께 읽는다.
abstract interface class ConcertParticipantsRepository {
  /// 공연 순서대로 돌려준다. 없으면 `ApiException(404, CONCERT_001)`,
  /// 참여 팀 멤버가 아니면 `ApiException(403, AUTH_005)`.
  Future<ConcertRoster> fetchParticipants(int concertId);
}

class RemoteConcertParticipantsRepository
    implements ConcertParticipantsRepository {
  RemoteConcertParticipantsRepository(this._service);

  final ConcertDetailService _service;

  @override
  Future<ConcertRoster> fetchParticipants(int concertId) async =>
      (await _service.fetchParticipants(concertId)).toModel();
}

/// 조회 기능이 없는 미리보기용 저장소.
class UnavailableConcertParticipantsRepository
    implements ConcertParticipantsRepository {
  @override
  Future<ConcertRoster> fetchParticipants(int concertId) async =>
      throw const ConcertLineupUnavailable();
}
