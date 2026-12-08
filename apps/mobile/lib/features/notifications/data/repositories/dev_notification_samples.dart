import '../../models/app_notification.dart';

/// dev 예시 알림. 팀·공연 이름은 Figma 1698:8123 문구를 쓴 합성 데이터다.
///
/// 종류마다 하나씩 두어 칩 필터와 `오늘 · 이번 주` 묶음을 눈으로 확인한다.
/// 받은 때는 [now] 기준이라 언제 켜도 두 묶음이 모두 보인다.
List<AppNotification> devNotificationSamples(DateTime now) => [
  AppNotification(
    id: 'dev-1',
    kind: NotificationKind.inquiry,
    message: '오프비트가 소음공장 합동공연 공고에 문의했어요.',
    receivedAt: now,
  ),
  AppNotification(
    id: 'dev-2',
    kind: NotificationKind.ticketCanceled,
    message: '소음공장 합동공연 티켓 1장의 환불 요청이 들어왔어요.',
    receivedAt: now.subtract(const Duration(minutes: 30)),
  ),
  AppNotification(
    id: 'dev-3',
    kind: NotificationKind.concertUpdated,
    message: '소음공장 합동공연의 공연 시간이 바뀌었어요.',
    receivedAt: now.subtract(const Duration(hours: 2)),
    read: true,
  ),
  AppNotification(
    id: 'dev-4',
    kind: NotificationKind.notice,
    message: '소음공장 합동공연에 새 공지가 올라왔어요.',
    receivedAt: now.subtract(const Duration(days: 1)),
  ),
  AppNotification(
    id: 'dev-5',
    kind: NotificationKind.comment,
    message: '오프비트가 공연 소식에 댓글을 남겼어요.',
    receivedAt: now.subtract(const Duration(days: 1, hours: 3)),
    read: true,
  ),
  AppNotification(
    id: 'dev-6',
    kind: NotificationKind.schedule,
    message: '소음공장 합동공연에 리허설 일정이 추가됐어요.',
    receivedAt: now.subtract(const Duration(days: 2)),
    read: true,
  ),
  AppNotification(
    id: 'dev-7',
    kind: NotificationKind.bandJoined,
    message: '오프비트가 소음공장 합동공연에 합류했어요.',
    receivedAt: now.subtract(const Duration(days: 3)),
    read: true,
  ),
  AppNotification(
    id: 'dev-8',
    kind: NotificationKind.leaderDelegated,
    message: '소음공장의 새 대표자가 되었어요.',
    receivedAt: now.subtract(const Duration(days: 4)),
    read: true,
  ),
  AppNotification(
    id: 'dev-9',
    kind: NotificationKind.accountOwnerAssigned,
    message: '소음공장 합동공연의 계좌 주인으로 지정되었어요.',
    receivedAt: now.subtract(const Duration(days: 5)),
    read: true,
  ),
  AppNotification(
    id: 'dev-10',
    kind: NotificationKind.chatMessage,
    message: '공연 채팅방에 새 메시지가 왔어요.',
    receivedAt: now.subtract(const Duration(days: 6)),
    read: true,
  ),
];
