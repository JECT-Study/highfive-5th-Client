/// 원하는 팀의 연주 기간. 하나만 고른다.
///
/// [code]는 Swagger `RecruitPostRequest.wantedCareerLevel`의 코드, [label]은 Figma
/// `모집 공고작성`(1760:8662) 칩 글자다. 순서도 Figma 칩 순서와 같다.
enum RecruitCareerLevel {
  any('ANY', '무관'),
  under1Year('UNDER_1Y', '1년 미만'),
  oneToThreeYears('Y1_TO_3', '1~3년'),
  over3Years('OVER_3Y', '3년 이상');

  const RecruitCareerLevel(this.code, this.label);

  final String code;
  final String label;
}

/// 공연 장르. 목록 필터에서 여러 개 고른다.
///
/// [code]는 Swagger `GET /api/v1/recruit-posts`의 `genre` 코드, [label]은 Figma
/// `필터`(1770:20012) 칩 글자다. 순서도 Figma 칩 순서와 같다.
enum RecruitGenre {
  rock('ROCK', '록'),
  indie('INDIE', '인디'),
  metal('METAL', '메탈'),
  punk('PUNK', '펑크'),
  pop('POP', '팝'),
  jazz('JAZZ', '재즈'),
  etc('ETC', '기타');

  const RecruitGenre(this.code, this.label);

  final String code;
  final String label;
}

/// 이런 팀이면 좋아요. 여러 개 고른다.
///
/// [code]는 Swagger `RecruitPostRequest.teamTypes`의 코드, [label]은 기능명세서 12 문구다.
/// Figma 칩은 5개지만 서버 코드를 따라 [anyone]까지 6개를 보인다.
enum RecruitTeamType {
  firstPerformance('FIRST_PERFORMANCE', '첫 공연을 준비하는 팀'),
  experienced('EXPERIENCED', '공연 경험이 있는 팀'),
  active('ACTIVE', '공연 준비에 적극적인 팀'),
  hobby('HOBBY', '취미로 활동하는 팀'),
  originalSongs('ORIGINAL_SONGS', '자작곡을 연주하는 팀'),
  anyone('ANYONE', '누구나 환영');

  const RecruitTeamType(this.code, this.label);

  final String code;
  final String label;
}
