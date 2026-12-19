import 'inquiry_decision.dart';

/// 화면이 쓰는 채팅 모델. 서버 계약은 docs/api/chat.md, DTO 변환은 data 층이 한다.
enum ChatRoomKind { inquiry, performance }

enum ChatRole { leader, member }

enum ChatFailure {
  unavailable,
  sessionEnded,
  forbidden,
  roomMissing,
  emptyMessage,
  decisionConflict,

  /// 서버에 닿지 못했다 (연결 실패·시간 초과).
  offline,

  /// 서버의 공통 입력 오류 또는 유효하지 않은 발신 밴드.
  invalidInput,

  /// 전송 전에 클라이언트에서 직접 확인한 글자 수 초과.
  messageTooLong,

  /// 밴드 프로필 문의에서 문의할 대표 밴드를 정해야 한다.
  senderBandRequired,

  /// `CHAT_014`: 상대가 문의방을 나가서 보내기·수락·거절을 할 수 없다.
  counterpartLeft,

  /// `RECRUIT_001`: 공고가 없다.
  postMissing,

  /// `CHAT_002`: 우리 밴드의 공고에 문의했다.
  ownPost,

  /// 내 소속 밴드에는 프로필 문의를 보낼 수 없다.
  ownBand,

  /// BAND_004: 상대 밴드가 없거나 삭제됐다.
  bandMissing,

  /// `CHAT_004`: 마감되었거나 문의할 수 없는 공고다.
  postClosed,

  /// `CHAT_006`: 같은 문의가 동시에 들어왔고 다시 요청해도 방을 받지 못했다.
  inquiryBusy,

  /// `CONCERT_001`: 수락하려는 공연이 삭제됐다.
  concertMissing,

  /// `CHAT_007`: 이 방의 메시지가 아닌 읽음 위치를 보냈다.
  invalidReadPosition,

  /// `CHAT_008`: 이 방에는 수락·거절할 공고가 없다.
  notAnswerable,

  /// `CHAT_009`: 공연 종료 전에는 공연 채팅방을 나갈 수 없다.
  concertNotEnded,

  /// `MODERATION_001`: 메시지에 사용할 수 없는 단어가 들어 있다.
  forbiddenWord,

  /// `CHAT_012`: 내가 차단한 상대와는 문의를 주고받을 수 없다.
  blockedByMe,

  /// `CHAT_013`: 상대가 나를 차단했다. 화면은 차단 사실을 드러내지 않는다.
  blockedByCounterpart,

  /// `CHAT_010`·`CHAT_011`: 공연 채팅방이거나 차단할 수 없는 상대다.
  notBlockable,

  /// `REPORT_001`: 기타 사유를 골랐는데 내용이 없다.
  reportDetailRequired,
}

/// [invitation]·[rejection]은 서버 SYSTEM 메시지(ACCEPTED·REJECTED)다.
/// [rejection]은 줄로 그리지 않고 거절 결과 카드의 위치만 정한다.
/// [handover]는 대표자 변경, [system]은 앱에 추가되기 전의 시스템 알림이다.
enum ChatMessageKind { text, invitation, rejection, handover, system }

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

  /// 세션에서 역할이 바뀔 때마다 증가하는 로컬 임기 버전.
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
    this.senderTeamIds = const [],
  });
  final String id;

  /// 서버 SYSTEM 메시지는 작성자가 없어 [authorId]·[authorName]·[teamId]가 비어 있다.
  final String authorId;
  final String authorName;

  /// 보낸 팀 중 첫 번째. 팀이 하나뿐인 메시지는 [teamIds]와 같다.
  final String teamId;

  /// 서버 `senderBands`. 두 팀 모두의 대표자가 보내면 두 팀이 들어 있다.
  final List<String> senderTeamIds;

  /// 이 메시지를 보낸 팀 전부. `senderBands`가 없던 응답은 [teamId] 하나다.
  List<String> get teamIds => senderTeamIds.isNotEmpty
      ? senderTeamIds
      : [if (teamId.isNotEmpty) teamId];

  /// SYSTEM 메시지는 서버가 문구를 주지 않아 앱이 만든 문구다.
  final String text;
  final DateTime sentAt;
  final ChatMessageKind kind;
}

/// 이 방을 보는 쪽. 서버는 방의 참여 밴드 중 내가 속한 밴드(`myBandIds`)로 알려 준다.
class ChatViewer {
  const ChatViewer({this.teamIds = const {}, this.userId});

  final Set<String> teamIds;

  /// 현재 세션의 사용자 ID. 공연방은 발신자와 계정이 일치할 때만 내 메시지로 표시한다.
  final String? userId;
}

class ChatRoomAccess {
  const ChatRoomAccess({
    required this.canSend,
    required this.canDecide,
    this.canLeave = true,
    this.roleRevision = 0,
  });
  final bool canSend;
  final bool canLeave;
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

/// 문의방 차단 확인 팝업의 대상 ("OO밴드의 OO님을 차단할까요?").
/// 서버는 지금 상대 밴드의 대표자를 알려 준다.
class ChatBlockTarget {
  const ChatBlockTarget({
    required this.bandName,
    required this.nickname,
    this.userId,
    this.bandId,
  });

  final String bandName;
  final String nickname;
  final int? userId;
  final int? bandId;

  bool get hasValidIdentity => (userId ?? 0) > 0 && (bandId ?? 0) > 0;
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
    this.viewer = const ChatViewer(),
    this.hasOlder = false,
    this.blockTarget,
    this.muted = false,
    this.counterpartLeft = false,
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

  /// 공고가 없는 밴드 프로필 문의에는 참가 결정이 없다.
  final InquiryDecision? decision;
  final ConcertMembershipGrant? membershipGrant;

  /// 결과 카드를 결정 당시 대화 위치에 고정한다. 서버는 그 위치에 SYSTEM 메시지를 남긴다.
  /// null이면 불러온 메시지 안에 위치가 없다: [hasOlder]가 false일 때만 첫 메시지 전에 그린다.
  final String? decisionAfterMessageId;

  final ChatViewer viewer;

  /// 더 오래된 메시지가 서버에 남아 있다 (`before` 커서로 더 불러온다).
  final bool hasOlder;

  /// 서버 채팅 상세는 참여 밴드 목록을 준다. 실제 팀원 명단은 패널에서 공개 밴드 프로필로 조회한다.
  final List<InquiryTeam> teams;
  final List<ChatActor> participants;

  /// 명세 없음: 공연방 합류 안내를 시간순으로 두기 위한 기록.
  final List<ConcertTeamJoin> joins;

  /// 데모 방의 안 읽은 수. 실서버는 메시지함 요약에 안 읽은 수를 제공한다.
  final int unreadCount;

  /// 차단할 수 있는 상대. 공연 채팅방처럼 차단할 수 없으면 null이고, 화면은 차단하기를 숨긴다.
  final ChatBlockTarget? blockTarget;

  /// 내가 이 방의 새 메시지 알림을 껐다. 서버가 사람마다 저장하고 끈 방에는 푸시를 보내지 않는다.
  final bool muted;

  /// 문의방의 상대가 나갔다. 이전 대화는 보이지만 보내기·수락·거절은 할 수 없다.
  final bool counterpartLeft;

  /// 내가 속한 밴드가 공고를 올린 쪽이다 (받은 문의).
  bool get isHostSide => viewer.teamIds.contains(target.host.id);

  /// 사용자 ID가 없는 이전 문의 세션에서만 밴드 기준 정렬을 유지한다.
  bool isMine(ChatMessage message) => switch (viewer.userId) {
    final userId? => message.authorId == userId,
    null =>
      kind == ChatRoomKind.inquiry && viewer.teamIds.contains(message.teamId),
  };
}
