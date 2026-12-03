/// 밴드 선택지 조회·이름 확인·생성에 실패한 이유. 화면은 이유별로 안내 문구와 다음 동작을 고른다.
enum BandFailureReason {
  /// 서버에 닿지 못했다.
  network,

  /// 만드는 사이 다른 밴드가 같은 이름을 가져갔다 (`BAND_001`). 이름을 다시 확인한다.
  nameTaken,

  /// 서버 검증에 걸렸다 (`COMMON_004`). 앱이 같은 규칙으로 막으므로 정상이면 안 온다.
  invalidInput,

  /// 토큰의 회원이 없다 (`USER_005`). 로그아웃한다.
  userNotFound,

  /// 그 밖의 오류.
  unknown,
}

/// 밴드 선택지 조회·이름 확인·생성에 실패했다.
class BandFailure implements Exception {
  const BandFailure(this.reason, [this.cause]);

  final BandFailureReason reason;

  /// 원래 오류. 디버그 로그에서 서버 오류 코드를 보려고 둔다.
  final Object? cause;

  @override
  String toString() => 'BandFailure(${reason.name}, $cause)';
}
