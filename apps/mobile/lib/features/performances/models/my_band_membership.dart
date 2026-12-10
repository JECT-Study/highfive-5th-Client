/// 로그인한 사용자의 현재 밴드 소속. 대표자인 밴드만 다른 팀에 문의할 수 있다.
class MyBandMembership {
  const MyBandMembership({
    required this.bandId,
    required this.name,
    required this.isLeader,
  });

  final int bandId;
  final String name;
  final bool isLeader;
}
