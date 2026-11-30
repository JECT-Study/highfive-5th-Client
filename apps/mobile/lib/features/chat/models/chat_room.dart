import 'inquiry_decision.dart';

/// 채팅 API 명세 없음: 아래 식별자와 필드는 로컬 fake 계약이다.
/// 실제 서버 DTO나 인증 사용자의 역할로 사용하지 않는다.
enum ChatRoomKind { inquiry, performance }

enum ChatRole { leader, member }

enum ChatFailure {
  unavailable,
  sessionEnded,
  forbidden,
  roomMissing,
  emptyMessage,
  decisionConflict,
}

enum ChatMessageKind { text, invitation, handover }

class ChatException implements Exception {
  const ChatException(this.reason);
  final ChatFailure reason;
}

class ChatActor {
  const ChatActor({
    required this.id,
    required this.teamId,
    required this.name,
    required this.role,
    this.roleRevision = 0,
  });
  final String id;
  final String teamId;
  final String name;
  final ChatRole role;

  /// 명세 없음: 세션 roster에서 역할 변경마다 증가하는 로컬 임기 버전.
  final int roleRevision;
}

class InquiryTeam {
  const InquiryTeam({required this.id, required this.name});
  final String id;
  final String name;
}

class InquiryTarget {
  const InquiryTarget({
    required this.postId,
    required this.concertId,
    required this.title,
    required this.details,
    required this.host,
    required this.applicant,
  });
  final String postId;
  final String concertId;
  final String title;
  final List<String> details;
  final InquiryTeam host;
  final InquiryTeam applicant;

  /// 같은 공고·주최팀·참여희망팀은 방향과 무관하게 같은 문의방이다.
  (String, String, String) get key => (postId, host.id, applicant.id);
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.teamId,
    required this.text,
    required this.sentAt,
    this.kind = ChatMessageKind.text,
  });
  final String id;
  final String authorId;
  final String authorName;
  final String teamId;
  final String text;
  final DateTime sentAt;
  final ChatMessageKind kind;
}

class ChatRoomAccess {
  const ChatRoomAccess({
    required this.canSend,
    required this.canDecide,
    this.roleRevision = 0,
  });
  final bool canSend;
  final int roleRevision;

  /// JECT-156: 참가 수락·거절은 주최팀 대표자만 가능하다.
  final bool canDecide;
}

/// 명세 없음: 팀이 공연방에 처음 합류한 시점의 팀명·인원·대화 위치.
class ConcertTeamJoin {
  const ConcertTeamJoin({
    required this.team,
    required this.memberCount,
    this.afterMessageId,
  });

  final InquiryTeam team;
  final int memberCount;

  /// null이면 첫 메시지 전에 합류했다.
  final String? afterMessageId;
}

class ChatRoom {
  ChatRoom({
    required this.id,
    required this.target,
    required this.kind,
    required List<ChatMessage> messages,
    required this.access,
    this.decision = InquiryDecision.pending,
    this.membershipGrant,
    this.decisionAfterMessageId,
    this.unreadCount = 0,
    List<InquiryTeam> teams = const [],
    List<ChatActor> participants = const [],
    List<ConcertTeamJoin> joins = const [],
  }) : messages = List.unmodifiable(messages),
       teams = List.unmodifiable(teams),
       participants = List.unmodifiable(participants),
       joins = List.unmodifiable(joins);
  final String id;
  final InquiryTarget target;
  final ChatRoomKind kind;
  final List<ChatMessage> messages;
  final ChatRoomAccess access;
  final InquiryDecision decision;
  final ConcertMembershipGrant? membershipGrant;

  /// 명세 없음: 로컬 결과 카드를 결정 당시 대화 위치에 고정한다.
  /// null이면 첫 메시지 전이며, 후속 메시지가 결과 카드 뒤에 표시된다.
  final String? decisionAfterMessageId;

  /// 명세 없음: 저장소가 수락된 합류 증거로 구성한 참여 팀과 전체 roster.
  final List<InquiryTeam> teams;
  final List<ChatActor> participants;

  /// 명세 없음: 공연방 합류 안내를 시간순으로 두기 위한 기록.
  final List<ConcertTeamJoin> joins;

  /// 명세 없음: 현재 actor의 커서 뒤에 온, 다른 작성자의 메시지 수.
  final int unreadCount;
}
