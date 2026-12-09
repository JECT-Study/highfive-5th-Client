import '../../../../core/network/session_expiry.dart';
import '../../models/notification_failure.dart';
import '../services/notification_service.dart';
import 'notification_repository.dart';

/// 이 기기의 푸시 토큰을 서버에 알리는 계약. 실패는 [NotificationFailure]로 던진다.
abstract interface class PushTokenRepository {
  /// 로그인한 뒤, 앱을 다시 열 때, 토큰이 바뀔 때마다 부른다.
  Future<void> register(String token);

  /// OS 알림 권한이 꺼졌을 때 부른다. 로그아웃·탈퇴는 서버가 지워 부르지 않는다.
  Future<void> unregister();
}

/// 서버가 받는 기기 종류.
enum PushPlatform {
  ios('IOS'),
  android('ANDROID');

  const PushPlatform(this.code);
  final String code;
}

/// 실서버 `PUT|DELETE /api/v1/device-tokens`. 토큰은 로그에 남기지 않는다 (pr-checklist A9).
class RemotePushTokenRepository implements PushTokenRepository {
  RemotePushTokenRepository(this._service, this._expiry, this._platform);

  final NotificationService _service;
  final SessionExpiry _expiry;
  final PushPlatform _platform;

  @override
  Future<void> register(String token) => callNotificationApi(
    () => _service.registerDeviceToken(token: token, platform: _platform.code),
    _expiry,
  );

  @override
  Future<void> unregister() =>
      callNotificationApi(_service.deleteDeviceToken, _expiry);
}

/// 서버로 보내지 않는 구현. dev 예시 모드(`MOCK_NOTIFICATIONS`)와 iOS·Android가 아닌 기기에서 쓴다.
class PendingPushTokenRepository implements PushTokenRepository {
  @override
  Future<void> register(String token) async {}

  @override
  Future<void> unregister() async {}
}
