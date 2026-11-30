import 'ticket_role.dart';

// 명세 없음: 공연·행위자 ID는 로컬 프리뷰 범위이며 서버 식별자가 아니다.
typedef TicketOwnerScope = ({String concertId, String actorId});

/// 계좌 담당 여부는 주최 역할과 별개다. 주최자도 지정받아야 입금을 확인한다.
class TicketAccountActor {
  const TicketAccountActor({
    required this.concertId,
    required this.actorId,
    required this.role,
    required this.isAccountOwner,
  });

  final String concertId;
  final String actorId;
  final TicketRole role;
  final bool isAccountOwner;

  bool get canManageAccountOwner => role == TicketRole.organizer;
  bool get canConfirmOnlineDeposit => isAccountOwner;
}

enum TicketOwnerTeam {
  a('demo-team-a', '가상 팀 A'),
  b('demo-team-b', '가상 팀 B');

  const TicketOwnerTeam(this.id, this.label);
  final String id;
  final String label;
}

// 명세 없음: 선택지는 실제 사람·계좌와 무관한 고정 합성 참여자다.
class TicketOwnerMember {
  const TicketOwnerMember(this.id, this.label, this.teams);

  final String id;
  final String label;
  final List<TicketOwnerTeam> teams;
  String get team => teams.map((team) => team.label).join(', ');
}

class TicketAccountOwnerSnapshot {
  const TicketAccountOwnerSnapshot({
    required this.actor,
    required this.members,
    this.owner,
  });

  final TicketAccountActor actor;
  final List<TicketOwnerMember> members;
  final TicketOwnerMember? owner;
}

enum TicketAccountOwnerFailure { forbidden, unknownConcert, unknownMember }

class TicketAccountOwnerException implements Exception {
  const TicketAccountOwnerException(this.reason);

  final TicketAccountOwnerFailure reason;
}
