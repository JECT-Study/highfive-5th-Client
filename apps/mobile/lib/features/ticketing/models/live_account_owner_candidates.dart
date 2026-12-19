/// 주최 대표자가 계좌 주인을 고를 때 조회한 참여 팀과 멤버. 서버 순서를 유지한다.
class LiveAccountOwnerCandidates {
  const LiveAccountOwnerCandidates({
    required this.currentOwnerUserId,
    required this.bands,
  });

  final int? currentOwnerUserId;
  final List<LiveAccountOwnerBand> bands;

  // 같은 회원이 여러 팀에 있더라도 어느 팀에서도 현재 담당자를 다시 지정할 수 없다.
  Set<int> get selectableUserIds {
    final members = bands.expand((band) => band.members);
    return {for (final member in members) member.id}..removeAll({
      ?currentOwnerUserId,
      for (final member in members)
        if (member.currentOwner) member.id,
    });
  }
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
    this.profileImageUrl,
    this.isLeader = false,
    this.currentOwner = false,
    this.positions = const [],
    this.otherBandNames = const [],
  });

  final int id;
  final String? nickname;
  final String? profileImageUrl;
  final bool isLeader;
  final bool currentOwner;
  final List<String> positions;
  final List<String> otherBandNames;
}
