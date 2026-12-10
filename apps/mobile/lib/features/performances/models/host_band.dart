import 'concert_genre.dart';

/// 공연을 만들 수 있는 밴드(내가 대표자인 밴드). 고른 밴드가 주최 팀이 되고 [id]가 생성 요청의 `bandId`다.
class HostBand {
  const HostBand({
    required this.id,
    required this.name,
    required this.genres,
    required this.memberCount,
  }) : isFixture = true;

  /// 인증된 서버 응답/밴드 프로필에서 현재 계정의 대표자임을 확인한 경우에만 쓴다.
  /// 임시 목록이나 임의의 숫자 ID를 이 생성자로 감싸면 안 된다.
  const HostBand.authenticated({
    required this.id,
    required this.name,
    this.genres = const [],
    this.memberCount,
  }) : isFixture = false;

  /// 기본 생성자의 밴드는 명시적인 개발용 로컬 미리보기에서 사용한다.
  final bool isFixture;

  /// 실서버 문의에는 인증된 대표 밴드의 양수 ID만 보낸다.
  bool get isInquirySender => !isFixture && id > 0;

  final int id;
  final String name;
  final List<ConcertGenre> genres;
  final int? memberCount;
}
