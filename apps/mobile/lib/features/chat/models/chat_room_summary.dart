import 'chat_room.dart';
import 'inquiry_decision.dart';

/// 문의 방향. 서버 `direction` (RECEIVED 우리 공고에 온 문의 / SENT 보낸 문의).
enum ChatInquiryDirection { received, sent }

/// 메시지함 한 줄. 서버 `GET /api/v1/chat-rooms` 항목이 주는 정보만 가진다.
/// 방 전체(양쪽 밴드·메시지·권한)는 방을 열 때 [ChatRoom]으로 받는다.
class ChatRoomSummary {
  const ChatRoomSummary({
    required this.id,
    required this.kind,
    required this.name,
    required this.subtitle,
    this.direction,
    this.lastMessage,
    this.lastActivityAt,
    this.decision = InquiryDecision.pending,
    this.unreadCount,
    bool? canLeave,
    this.muted = false,
  }) : canLeave = canLeave ?? kind == ChatRoomKind.inquiry;

  final String id;
  final ChatRoomKind kind;
  final bool canLeave;

  /// 문의방은 상대 밴드 이름, 공연방은 공연 제목.
  final String name;

  /// 공연(공고) 제목.
  final String subtitle;

  /// 공연방은 null.
  final ChatInquiryDirection? direction;

  /// 마지막 메시지 문구. 아직 없으면 null.
  final String? lastMessage;

  /// 정렬 기준 시각. 서버는 메시지가 없으면 방을 만든 시각을 준다.
  final DateTime? lastActivityAt;

  /// 공고가 없는 밴드 프로필 문의에는 참가 결정이 없다.
  final InquiryDecision? decision;

  /// 안 읽은 메시지 수. null은 서버가 알려 주지 않은 것(모름)이라 배지를 그리지 않는다.
  final int? unreadCount;

  /// 내가 이 방의 알림을 껐다. 이름 옆에 알림 꺼짐을 표시한다.
  final bool muted;
}
