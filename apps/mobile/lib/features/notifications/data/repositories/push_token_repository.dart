/// 이 기기의 푸시 토큰을 서버에 알리는 계약.
///
/// 명세 없음: 토큰 등록·해제 API가 아직 없어 서버로 보내지 않는 구현([PendingPushTokenRepository])만 있다.
/// API가 생기면 Service를 붙인 구현을 만들고 `app/di.dart`의 등록만 바꾼다.
abstract interface class PushTokenRepository {
  /// 로그인한 뒤, 그리고 토큰이 바뀔 때마다 부른다.
  Future<void> register(String token);

  /// 로그아웃할 때 부른다. 이 기기로 이전 계정의 푸시가 오지 않게 한다.
  Future<void> unregister();
}

/// 등록 API 미배포: 토큰을 서버로 보내지 않고, 로그에도 남기지 않는다 (pr-checklist A9).
class PendingPushTokenRepository implements PushTokenRepository {
  @override
  Future<void> register(String token) async {}

  @override
  Future<void> unregister() async {}
}
