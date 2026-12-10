/// 서버 메시지함의 전체·받은 문의·보낸 문의·공연 채팅 필터.
enum ChatInboxTab { all, received, sent, concert }

/// 채팅방 스냅샷을 수신함 표시 값으로 변환한 결과. 서버 DTO가 아니다.
class ChatInboxItem {
  const ChatInboxItem({
    required this.roomId,
    required this.name,
    required this.subtitle,
    required this.message,
    required this.updatedAt,
    required this.tab,
    required this.unreadCount,
    this.statusLabel,
    bool? canLeave,
    this.muted = false,
  }) : canLeave = canLeave ?? tab != ChatInboxTab.concert;

  final String roomId;
  final String name;
  final String subtitle;
  final String message;
  final DateTime? updatedAt;
  final ChatInboxTab tab;
  final bool canLeave;

  /// null(모름)과 0은 배지를 그리지 않고, 양수만 그 수를 보인다.
  final int? unreadCount;
  final String? statusLabel;

  /// 내가 이 방의 알림을 껐다.
  final bool muted;
}
