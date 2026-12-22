import '../../models/app_notification.dart';

/// dev 예시 알림. 팀·공연 이름은 Figma 1698:8123 문구를 쓴 합성 데이터다.
///
/// 분류마다 하나 이상 두어 칩 필터와 `오늘 · 이번 주` 묶음을 눈으로 확인한다.
/// 받은 때는 [now] 기준이라 언제 켜도 두 묶음이 모두 보인다.
/// 누를 대상은 dev 예시 공연(`MOCK_CONCERT`, 990100)과 없는 채팅방·밴드다.
List<AppNotification> devNotificationSamples(DateTime now) => [
  AppNotification(
    id: 1,
    category: NotificationCategory.inquiry,
    title: '새 문의',
    message: '오프비트가 소음공장 합동공연 공고에 문의했어요.',
    receivedAt: now,
    target: (type: NotificationTargetType.chatRoom, id: 990001),
  ),
  AppNotification(
    id: 2,
    category: NotificationCategory.ticket,
    title: '환불 요청',
    message: '소음공장 합동공연 티켓 1장의 환불 요청이 들어왔어요.',
    receivedAt: now.subtract(const Duration(minutes: 30)),
    target: (type: NotificationTargetType.ticketApplication, id: 990002),
  ),
  AppNotification(
    id: 3,
    category: NotificationCategory.concert,
    title: '공연 정보 변경',
    message: '소음공장 합동공연의 공연 시간이 바뀌었어요.',
    receivedAt: now.subtract(const Duration(hours: 2)),
    target: (type: NotificationTargetType.concert, id: 990100),
    read: true,
  ),
  AppNotification(
    id: 4,
    category: NotificationCategory.concert,
    title: '새 공지',
    message: '소음공장 합동공연에 새 공지가 올라왔어요.',
    receivedAt: now.subtract(const Duration(days: 1)),
    target: (type: NotificationTargetType.concertFeed, id: 990100),
  ),
  AppNotification(
    id: 5,
    category: NotificationCategory.concert,
    title: '새 댓글',
    message: '오프비트가 공연 소식에 댓글을 남겼어요.',
    receivedAt: now.subtract(const Duration(days: 1, hours: 3)),
    target: (type: NotificationTargetType.concertFeed, id: 990100),
    read: true,
  ),
  AppNotification(
    id: 6,
    category: NotificationCategory.concert,
    title: '새 일정',
    message: '소음공장 합동공연에 리허설 일정이 추가됐어요.',
    receivedAt: now.subtract(const Duration(days: 2)),
    target: (type: NotificationTargetType.concertSchedule, id: 990100),
    read: true,
  ),
  AppNotification(
    id: 7,
    category: NotificationCategory.concert,
    title: '공연 초대',
    message: '소음공장 합동공연에 초대받았어요.',
    receivedAt: now.subtract(const Duration(days: 3)),
    target: (type: NotificationTargetType.concert, id: 990100),
    read: true,
  ),
  AppNotification(
    id: 8,
    category: NotificationCategory.role,
    title: '대표자 위임',
    message: '소음공장의 새 대표자가 되었어요.',
    receivedAt: now.subtract(const Duration(days: 4)),
    target: (type: NotificationTargetType.band, id: 990003),
    read: true,
  ),
  AppNotification(
    id: 9,
    category: NotificationCategory.role,
    title: '계좌 주인 지정',
    message: '소음공장 합동공연의 계좌 주인으로 지정되었어요.',
    receivedAt: now.subtract(const Duration(days: 9)),
    target: (type: NotificationTargetType.concertTickets, id: 990100),
    read: true,
  ),
];
