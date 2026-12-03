import 'package:shared_preferences/shared_preferences.dart';

import '../../models/notification_preferences.dart';

/// 설정 > 알림 토글의 계약.
///
/// 명세 없음: 알림 설정 API가 아직 없어 기기 저장 구현([LocalNotificationPreferencesRepository])만 있다.
/// API가 생기면 Service를 붙인 구현을 만들고 `app/di.dart`의 등록만 바꾼다.
abstract interface class NotificationPreferencesRepository {
  Future<NotificationPreferences> load();

  Future<void> save(NotificationPreferences preferences);
}

/// 토글 값만 기기에 저장한다. 계정·토큰 같은 정보는 넣지 않는다 (pr-checklist A9).
class LocalNotificationPreferencesRepository
    implements NotificationPreferencesRepository {
  LocalNotificationPreferencesRepository(this._prefs);

  final SharedPreferencesAsync _prefs;

  static const _pushKey = 'notifications.push';
  static String _topicKey(NotificationTopic topic) =>
      'notifications.topic.${topic.name}';

  @override
  Future<NotificationPreferences> load() async {
    final push = await _prefs.getBool(_pushKey);
    final topics = {
      for (final topic in NotificationTopic.values)
        topic: await _prefs.getBool(_topicKey(topic)) ?? true,
    };
    return NotificationPreferences(
      pushEnabled: push ?? true,
      topics: Map.unmodifiable(topics),
    );
  }

  @override
  Future<void> save(NotificationPreferences preferences) async {
    await _prefs.setBool(_pushKey, preferences.pushEnabled);
    for (final topic in NotificationTopic.values) {
      await _prefs.setBool(_topicKey(topic), preferences.isOn(topic));
    }
  }
}
