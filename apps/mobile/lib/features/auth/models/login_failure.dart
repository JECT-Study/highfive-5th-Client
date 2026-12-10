import 'account_restriction.dart';

/// 로그인 실패 이유. 화면은 이유별로 안내 문구를 고른다.
enum LoginFailureReason {
  /// 서버가 소셜 토큰을 받아들이지 않았다 (`AUTH_006`).
  socialAuthFailed,

  /// 탈퇴한 계정이다 (`USER_004`).
  withdrawn,

  /// 이용이 제한된 계정이다 (`AUTH_010`). 화면은 오류 안내 대신 제한 안내 화면을 보인다.
  restricted,

  /// 서버에 닿지 못했다.
  network,

  /// 그 밖의 오류 (개발 오류·서버 오류·SDK 오류).
  unknown,
}

/// 로그인에 실패했다. 사용자가 취소한 것은 `LoginCancelled`다.
class LoginFailure implements Exception {
  const LoginFailure(this.reason, [this.cause, this.restriction]);

  final LoginFailureReason reason;

  /// 원래 오류. 디버그 로그에서 서버 오류 코드를 보려고 둔다.
  final Object? cause;

  /// [LoginFailureReason.restricted]일 때 제한 사유·기간·문의 이메일.
  final AccountRestriction? restriction;

  @override
  String toString() => 'LoginFailure(${reason.name}, $cause)';
}
