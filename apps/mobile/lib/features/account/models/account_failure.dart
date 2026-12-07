/// 탈퇴 확인·탈퇴에 실패한 이유. 화면은 이유별로 안내 문구를 고른다.
enum AccountFailureReason {
  /// 서버에 닿지 못했다.
  network,

  /// 확인한 뒤 탈퇴를 막는 항목이 생겼다 (`USER_006`). 화면은 다시 확인해 제한 팝업을 보인다.
  blocked,

  /// 그 밖의 오류.
  unknown,
}

/// 탈퇴 확인·탈퇴에 실패했다.
class AccountFailure implements Exception {
  const AccountFailure(this.reason, [this.cause]);

  final AccountFailureReason reason;

  /// 원래 오류. 디버그 로그에서 서버 오류 코드를 보려고 둔다.
  final Object? cause;

  @override
  String toString() => 'AccountFailure(${reason.name}, $cause)';
}
