/// 방금 만든 밴드 (`POST /api/v1/bands` 응답, docs/api/band-create.md).
/// 대표자 배정과 방 코드 발급은 서버가 했다.
typedef CreatedBand = ({
  int id,
  String name,

  /// 방 코드 (영문 대문자+숫자 4자리). 복사·공유해 팀원을 초대한다.
  String inviteCode,
});
