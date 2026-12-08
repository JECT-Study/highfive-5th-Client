/// 방 코드로 찾은, 합류하기 전의 밴드 (`GET /api/v1/bands/preview`, docs/api/band-join.md).
/// 확인 시트("이 밴드가 맞나요?")와 합류 완료 팝업에 요약으로 보인다.
/// 장르·연주 기간은 저장소가 코드를 표시 이름으로 바꿔 담는다.
typedef BandPreview = ({
  int id,
  String name,
  String? profileImageUrl,

  /// 대표자 닉네임. 대표자가 아직 프로필을 만들지 않았으면 null이라 줄이 숨는다.
  String? leaderNickname,

  /// 장르 표시 이름. `기타`는 직접 입력 값으로 바뀐다.
  List<String> genres,

  /// 연주 기간. 예: `1~3년 연주`.
  String? careerLevel,
  String introduction,
});
