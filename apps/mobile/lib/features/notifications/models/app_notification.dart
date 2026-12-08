// 명세 없음: 알림 목록 API가 아직 없어 기획서 "알림 종류"를 그대로 옮긴 앱 모델.
// API가 생기면 서버 코드 → 종류 변환은 Repository가 맡는다.

/// 알림 화면 위 칩 (Figma 1698:8123 `전체 · 문의 · 공연 소식 · 티켓`).
/// 역할 알림은 칩이 없어 전체에서만 보인다.
enum NotificationCategory {
  inquiry('문의'),
  chat('채팅'),
  concert('공연 소식'),
  ticket('티켓'),
  role('역할');

  const NotificationCategory(this.label);
  final String label;
}

/// 알림 하나의 종류. 제목과 묶이는 칩을 정한다.
enum NotificationKind {
  concertUpdated('공연 정보 변경', NotificationCategory.concert),
  notice('새 공지', NotificationCategory.concert),
  comment('새 댓글', NotificationCategory.concert),
  schedule('새 일정', NotificationCategory.concert),
  bandJoined('밴드 합류', NotificationCategory.concert),
  inquiry('새 문의', NotificationCategory.inquiry),
  chatMessage('새 채팅 메시지', NotificationCategory.chat),
  ticketCanceled('티켓 취소', NotificationCategory.ticket),
  leaderDelegated('대표자 위임', NotificationCategory.role),
  accountOwnerAssigned('계좌 주인 지정', NotificationCategory.role);

  const NotificationKind(this.title, this.category);
  final String title;
  final NotificationCategory category;
}

/// 알림 목록의 한 줄.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.message,
    required this.receivedAt,
    this.read = false,
  });

  final String id;
  final NotificationKind kind;

  /// 본문 (예: `오프비트가 소음공장 합동공연 공고에 문의했어요.`).
  final String message;
  final DateTime receivedAt;
  final bool read;

  AppNotification markRead() => read
      ? this
      : AppNotification(
          id: id,
          kind: kind,
          message: message,
          receivedAt: receivedAt,
          read: true,
        );
}
