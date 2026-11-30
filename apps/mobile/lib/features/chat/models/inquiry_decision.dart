/// 명세 21의 참가 결정. 확정된 결정의 철회·변경은 계약이 없어 제공하지 않는다.
enum InquiryDecision { pending, accepted, rejected }

/// 데모 세션의 수락으로 생성되는 합류 증거. 서버 권한으로 사용하지 않는다.
///
/// 명세 없음: 채팅 API와 공연 합류 API가 없어 ID만 보유하는 로컬 경계다.
/// 세션이 종료되면 이 값을 보유한 저장소도 폐기해야 한다.
class ConcertMembershipGrant {
  const ConcertMembershipGrant({
    required this.concertId,
    required this.hostTeamId,
    required this.applicantTeamId,
  });

  final String concertId;
  final String hostTeamId;
  final String applicantTeamId;
}
