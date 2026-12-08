/// 합동공연 연주 장르.
///
/// [code]는 Swagger `ConcertCreateRequest.genres`의 코드, [label]은 Figma
/// `공연열고 팀 모집`(2217:123040) 칩 글자다. 순서도 Figma 칩 순서와 같다.
enum ConcertGenre {
  rock('ROCK', '록'),
  indie('INDIE', '인디'),
  metal('METAL', '메탈'),
  punk('PUNK', '펑크'),
  pop('POP', '팝'),
  jazz('JAZZ', '재즈'),

  /// 직접입력 코드는 장르명(`genreCustomName`)과 함께 보낸다.
  etc('ETC', '직접입력');

  const ConcertGenre(this.code, this.label);

  final String code;
  final String label;
}
