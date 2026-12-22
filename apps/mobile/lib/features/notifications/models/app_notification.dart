/// 알림 화면 위 칩 (Figma 1698:8123 `전체 · 문의 · 공연 소식 · 티켓`).
/// 서버 `category`와 같다. 역할 알림과 모르는 분류는 칩이 없어 전체에서만 보인다.
enum NotificationCategory {
  inquiry('문의'),
  concert('공연 소식'),
  ticket('티켓'),
  role('역할'),

  /// 앱이 모르는 새 분류.
  other('알림');

  const NotificationCategory(this.label);
  final String label;
}

/// 알림을 누르면 열 대상 종류 (서버 `targetType`과 `type`).
enum NotificationTargetType {
  band,
  chatRoom,
  concert,

  /// 공연의 피드·일정·티켓 관리 탭. 서버 대상은 공연이고, 탭은 알림 종류로 정한다.
  concertFeed,
  concertSchedule,
  concertTickets,

  /// 티켓 신청. 신청 ID만 와서 어느 공연인지는 앱이 찾는다.
  ticketApplication,
}

/// 알림을 누르면 열 대상.
typedef NotificationTarget = ({NotificationTargetType type, int id});

/// 알림 목록의 한 줄 (`GET /api/v1/notifications`의 한 항목).
class AppNotification {
  const AppNotification({
    required this.id,
    required this.category,
    required this.title,
    required this.message,
    required this.receivedAt,
    this.target,
    this.read = false,
  });

  final int id;
  final NotificationCategory category;

  /// 서버가 정한 제목 (예: `새 문의`).
  final String title;

  /// 본문 (예: `오프비트가 소음공장 합동공연 공고에 문의했어요.`). 서버 본문이 없으면 빈 글자.
  final String message;
  final DateTime receivedAt;

  /// 누르면 열 대상. 없으면 읽음만 바꾼다.
  final NotificationTarget? target;
  final bool read;

  AppNotification copyWith({bool? read}) => AppNotification(
    id: id,
    category: category,
    title: title,
    message: message,
    receivedAt: receivedAt,
    target: target,
    read: read ?? this.read,
  );
}

/// 알림 목록 한 페이지.
typedef NotificationPage = ({List<AppNotification> items, bool hasNext});
