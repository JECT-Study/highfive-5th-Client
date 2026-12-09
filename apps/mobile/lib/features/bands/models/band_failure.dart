/// 밴드 선택지 조회·생성·코드 합류에 실패한 이유. 화면은 이유별로 안내 문구와 다음 동작을 고른다.
enum BandFailureReason {
  /// 서버에 닿지 못했다.
  network,

  /// 없는 방 코드이거나 삭제된 밴드 (`BAND_002`, docs/api/band-join.md).
  inviteNotFound,

  /// 이미 속한 밴드의 방 코드 (`BAND_003`).
  alreadyMember,

  /// 서버 검증에 걸렸다 (`COMMON_004`). 앱이 같은 규칙으로 막으므로 정상이면 안 온다.
  invalidInput,

  /// 저장소가 사진을 받지 않았다 (형식·용량, 업로드 `COMMON_004`).
  photoRejected,

  /// 사진을 올리지 못했다 (주소 만료 등). 처음부터 다시 올린다.
  photoUploadFailed,

  /// 토큰의 회원이 없다 (합류 `USER_005`, 확인 `AUTH_004`). 로그아웃한다.
  userNotFound,

  /// 그 밖의 오류.
  unknown,
}

/// 밴드 선택지 조회·생성·코드 합류에 실패했다.
class BandFailure implements Exception {
  const BandFailure(this.reason, [this.cause]);

  final BandFailureReason reason;

  /// 원래 오류. 디버그 로그에서 서버 오류 코드를 보려고 둔다.
  final Object? cause;

  @override
  String toString() => 'BandFailure(${reason.name}, $cause)';
}
