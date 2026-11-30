import '../../models/ticket_applicant.dart';
import '../../models/ticket_roster_scope.dart';

/// 명세 없음: 서버 엔드포인트가 없어 조회 경계만 정의한다.
/// 구현체는 공연·행위자 권한을 검증하고 허용된 필드만 반환해야 한다.
abstract interface class TicketRosterRepository {
  Future<List<TicketApplicant>> load(TicketRosterScope scope);

  /// 권한 변경 시 해당 공연의 조회 결과와 검색 상태를 다시 만든다.
  Stream<String> get changes;
}
