/// 명세 21의 참가 결정. 확정된 결정의 철회·변경은 계약이 없어 제공하지 않는다.
enum InquiryDecision { pending, accepted, rejected }

/// 수락된 문의의 공연과 두 밴드 ID. 상세 화면은 공연 API에서 접근 권한을 확인한다.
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
