import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/network/session_expiry.dart';
import '../../models/notification_failure.dart';
import '../../models/notification_preferences.dart';
import '../dto/notification_settings_dto.dart';
import '../services/notification_service.dart';
import 'notification_repository.dart';

/// 설정 > 알림 토글과 "알림을 받아볼까요?"를 물었는지의 계약.
/// 서버 요청 실패는 [NotificationFailure]로 던진다.
abstract interface class NotificationPreferencesRepository {
  Future<NotificationPreferences> load();

  /// 저장하고 저장된 값을 돌려준다.
  Future<NotificationPreferences> save(NotificationPreferences preferences);

  /// 로그인 화면의 "알림을 받아볼까요?"를 이 기기에서 이미 보였는지. 한 번만 묻는다.
  Future<bool> wasPermissionAsked();

  Future<void> markPermissionAsked();
}

/// 토글은 서버(`/api/v1/users/me/notification-settings`)에, 물었는지는 이 기기에 둔다.
/// 서버 값은 보관하지 않고 설정을 열 때마다 묻는다.
class RemoteNotificationPreferencesRepository
    implements NotificationPreferencesRepository {
  RemoteNotificationPreferencesRepository(
    this._service,
    this._expiry,
    SharedPreferencesAsync prefs,
  ) : _asked = _PermissionAskedStore(prefs);

  final NotificationService _service;
  final SessionExpiry _expiry;
  final _PermissionAskedStore _asked;

  @override
  Future<NotificationPreferences> load() => callNotificationApi(
    () async => (await _service.fetchSettings()).toModel(),
    _expiry,
  );

  @override
  Future<NotificationPreferences> save(NotificationPreferences preferences) =>
      callNotificationApi(
        () async => (await _service.saveSettings(
          NotificationSettingsDto.fromModel(preferences),
        )).toModel(),
        _expiry,
      );

  @override
  Future<bool> wasPermissionAsked() => _asked.read();

  @override
  Future<void> markPermissionAsked() => _asked.mark();
}

/// dev 예시 모드(`MOCK_NOTIFICATIONS`)의 기기 저장 구현. 서버를 부르지 않는다.
/// 토글 값만 기기에 저장한다. 계정·토큰 같은 정보는 넣지 않는다 (pr-checklist A9).
class LocalNotificationPreferencesRepository
    implements NotificationPreferencesRepository {
  LocalNotificationPreferencesRepository(this._prefs)
    : _asked = _PermissionAskedStore(_prefs);

  final SharedPreferencesAsync _prefs;
  final _PermissionAskedStore _asked;

  static String _topicKey(NotificationTopic topic) =>
      'notifications.topic.${topic.name}';

  @override
  Future<NotificationPreferences> load() async => NotificationPreferences(
    topics: Map.unmodifiable({
      for (final topic in NotificationTopic.values)
        topic: await _prefs.getBool(_topicKey(topic)) ?? true,
    }),
  );

  @override
  Future<NotificationPreferences> save(
    NotificationPreferences preferences,
  ) async {
    for (final topic in NotificationTopic.values) {
      await _prefs.setBool(_topicKey(topic), preferences.isOn(topic));
    }
    return preferences;
  }

  @override
  Future<bool> wasPermissionAsked() => _asked.read();

  @override
  Future<void> markPermissionAsked() => _asked.mark();
}

/// "알림을 받아볼까요?"를 물었는지. 계정이 아니라 기기의 일이라 기기에 둔다.
class _PermissionAskedStore {
  _PermissionAskedStore(this._prefs);

  final SharedPreferencesAsync _prefs;

  static const _key = 'notifications.permissionAsked';

  Future<bool> read() async => await _prefs.getBool(_key) ?? false;

  Future<void> mark() => _prefs.setBool(_key, true);
}
