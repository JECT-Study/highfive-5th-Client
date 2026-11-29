/// 방 코드로 찾은 밴드 요약 (`GET /api/v1/bands/invite/{inviteCode}`, docs/api/band-join.md).
/// "이 밴드가 맞나요?" 시트와 합류 완료 팝업에 보여 준다.
typedef BandInvite = ({
  int id,
  String name,

  /// 밴드 사진. 없으면 기본 이미지.
  String? profileImageUrl,
  String leaderNickname,

  /// 서버가 준 표시 이름 그대로 (예: `락/인디`).
  List<String> genreNames,
  String careerLevelName,
  String introduction,
});

/// 방금 합류한 밴드 (`POST /api/v1/bands/join` 응답, docs/api/band-join.md).
typedef JoinedBand = ({int id, String name});
