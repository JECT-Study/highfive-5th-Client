/// 설정 화면의 종류별 알림 토글 (설정 > 알림). 서버 설정 4개와 하나씩 맞는다.
enum NotificationTopic {
  /// 서버 `chatEnabled`: 채팅 메시지·문의.
  chat('채팅 메세지'),

  /// 서버 `inviteEnabled`: 초대와 합류·대표자 위임·계좌 주인 지정.
  invitation('초대 및 합류'),

  /// 서버 `concertEnabled`: 공연 정보 수정·공지·일정.
  concert('공연 일정 및 공지'),

  /// 서버 `ticketEnabled`: 티켓 취소·환불.
  payment('입금 확인 / 환불 요청');

  const NotificationTopic(this.label);
  final String label;
}

/// 설정 > 알림의 서버 값 (`/api/v1/users/me/notification-settings`). 가입하면 모두 켜져 있다.
///
/// 서버는 푸시 발송만 막고, 알림 화면에는 그대로 쌓인다.
class NotificationPreferences {
  const NotificationPreferences({
    this.topics = const {
      NotificationTopic.chat: true,
      NotificationTopic.invitation: true,
      NotificationTopic.concert: true,
      NotificationTopic.payment: true,
    },
  });

  /// 모두 [enabled]인 값. "푸시 알림 받기"를 끄면 모두 끈다.
  NotificationPreferences.all({required bool enabled})
    : topics = Map.unmodifiable({
        for (final topic in NotificationTopic.values) topic: enabled,
      });

  final Map<NotificationTopic, bool> topics;

  bool isOn(NotificationTopic topic) => topics[topic] ?? true;

  /// "푸시 알림 받기"는 서버에 따로 없고, 하나라도 켜져 있으면 켜진 것으로 보인다.
  bool get anyOn => NotificationTopic.values.any(isOn);

  NotificationPreferences copyWith({
    required NotificationTopic topic,
    required bool enabled,
  }) => NotificationPreferences(
    topics: Map.unmodifiable({...topics, topic: enabled}),
  );

  @override
  bool operator ==(Object other) =>
      other is NotificationPreferences &&
      NotificationTopic.values.every(
        (topic) => isOn(topic) == other.isOn(topic),
      );

  @override
  int get hashCode => Object.hashAll(NotificationTopic.values.map(isOn));
}
