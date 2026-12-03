// 명세 없음: 알림 설정 API가 아직 없어 이 기기에만 저장하는 앱 모델.
// 서버가 받으면 푸시를 보낼지 말지를 서버가 최종 판단한다.

/// 설정 화면의 종류별 알림 토글 (설정 > 알림).
enum NotificationTopic {
  chat('채팅 메세지'),
  invitation('초대 및 합류'),
  concert('공연 일정 및 공지'),
  payment('입금 확인 / 환불 요청');

  const NotificationTopic(this.label);
  final String label;
}

/// 설정 > 알림의 값. 처음 설치하면 모두 켜져 있다.
class NotificationPreferences {
  const NotificationPreferences({
    this.pushEnabled = true,
    this.topics = const {
      NotificationTopic.chat: true,
      NotificationTopic.invitation: true,
      NotificationTopic.concert: true,
      NotificationTopic.payment: true,
    },
  });

  /// "푸시 알림 받기". 끄면 종류별 토글은 바꿀 수 없고 앱 안 알림 화면에만 쌓인다.
  final bool pushEnabled;
  final Map<NotificationTopic, bool> topics;

  bool isOn(NotificationTopic topic) => topics[topic] ?? true;

  NotificationPreferences copyWith({
    bool? pushEnabled,
    NotificationTopic? topic,
    bool? topicEnabled,
  }) => NotificationPreferences(
    pushEnabled: pushEnabled ?? this.pushEnabled,
    topics: topic == null || topicEnabled == null
        ? topics
        : Map.unmodifiable({...topics, topic: topicEnabled}),
  );
}
