/// 알림 목록·읽음·설정·기기 토큰 요청이 실패한 이유. 화면은 이유별로 안내를 고른다.
enum NotificationFailureReason {
  /// 서버에 닿지 못했다.
  network,

  /// 없는 알림이거나 다른 회원의 알림 (`NOTIFICATION_001`). 목록에서 뺀다.
  notificationMissing,

  /// 서버 검증에 걸렸다 (`COMMON_004`: 범위를 넘는 페이지, 빠진 설정 값, 잘못된 토큰·플랫폼).
  /// 앱이 같은 규칙으로 보내므로 정상이면 오지 않는다.
  invalidInput,

  /// 탈퇴했거나 없는 회원 (`AUTH_004`). 저장소가 세션 만료를 알려 로그아웃한다.
  userNotFound,

  /// 그 밖의 오류.
  unknown,
}

/// 알림 요청이 실패했다.
class NotificationFailure implements Exception {
  const NotificationFailure(this.reason, [this.cause]);

  final NotificationFailureReason reason;

  /// 원래 오류. 디버그 로그에서 서버 오류 코드를 보려고 둔다.
  final Object? cause;

  @override
  String toString() => 'NotificationFailure(${reason.name}, $cause)';
}
