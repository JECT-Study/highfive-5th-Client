import 'concert_edit_genres.dart';
import 'concert_genre.dart';

/// 알 수 없는 코드는 null로 돌려줘 화면별 표시 방식을 유지한다.
String? concertGenreLabel(String code, {String? genreCustomName}) {
  if (code == ConcertGenre.etc.code) {
    final name = genreCustomName?.trim();
    if (name != null && name.isNotEmpty) return name;
  }
  for (final genre in concertGenres) {
    if (genre.code == code) return genre.name;
  }
  return null;
}
