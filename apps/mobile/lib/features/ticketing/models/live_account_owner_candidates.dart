/// 주최 대표자가 계좌 주인을 고를 때 조회한 참여 팀과 멤버. 서버 순서를 유지한다.
class LiveAccountOwnerCandidates {
  const LiveAccountOwnerCandidates({
    required this.currentOwnerUserId,
    required this.bands,
  });

  final int? currentOwnerUserId;
  final List<LiveAccountOwnerBand> bands;
}

class LiveAccountOwnerBand {
  const LiveAccountOwnerBand({
    required this.id,
    required this.name,
    required this.members,
  });

  final int id;
  final String name;
  final List<LiveAccountOwnerMember> members;
}

class LiveAccountOwnerMember {
  const LiveAccountOwnerMember({
    required this.id,
    required this.nickname,
    this.otherBandNames = const [],
  });

  final int id;
  final String? nickname;
  final List<String> otherBandNames;
}
