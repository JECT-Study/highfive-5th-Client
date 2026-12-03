/// 전체·받은·보낸 문의는 서버 필터이고, 공연 채팅 탭은 데모 세션에서 사용한다.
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
  });

  final String roomId;
  final String name;
  final String subtitle;
  final String message;
  final DateTime? updatedAt;
  final ChatInboxTab tab;

  /// null(모름)과 0은 배지를 그리지 않고, 양수만 그 수를 보인다.
  final int? unreadCount;
  final String? statusLabel;
}
