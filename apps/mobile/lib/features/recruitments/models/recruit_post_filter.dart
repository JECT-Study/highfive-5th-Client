import 'recruit_post_options.dart';

/// 공연 지역 하나. 코드·이름은 서버 코드 목록(`GET /api/v1/codes?types=REGION`)에서 받는다.
class RecruitRegion {
  const RecruitRegion({required this.code, required this.name});

  /// 목록 API `region`에 보내는 코드 (예: `SEOUL`).
  final String code;

  /// 칩 글자 (예: `서울`).
  final String name;

  @override
  bool operator ==(Object other) =>
      other is RecruitRegion && other.code == code && other.name == name;

  @override
  int get hashCode => Object.hash(code, name);
}

/// 팀 모집 탭에서 지금 고른 검색 조건 (Figma `필터` 1770:20012 + 검색어).
///
/// 비어 있으면(기본값) 조건 없이 최신 공고를 다 본다.
class RecruitPostFilter {
  const RecruitPostFilter({
    this.region,
    this.genres = const {},
    this.careerLevels = const {},
    this.keyword = '',
    this.hideClosed = false,
  });

  /// 공연 지역. 하나만 고르고, null이면 전체.
  final RecruitRegion? region;

  /// 연주 장르. 여러 개 고르고, 하나라도 맞으면 나온다. 비면 전체.
  final Set<RecruitGenre> genres;

  /// 원하는 팀의 연주 기간. 여러 개 고르고, 비면 `전체` 칩.
  /// `무관` 공고는 서버가 항상 같이 돌려줘 칩에 [RecruitCareerLevel.any]가 없다.
  final Set<RecruitCareerLevel> careerLevels;

  /// 검색어(공연 제목·지역). 비면 검색 안 함. 서버 최대 50자.
  final String keyword;

  /// 마감된 공고 숨기기.
  final bool hideClosed;

  /// 필터 칩 조건(지역·장르·기간·마감 숨기기)이 하나라도 있다.
  /// 빈 결과일 때 `필터 초기화` 안내를 보일지 정한다. 검색어는 따로 본다.
  bool get hasFilters =>
      region != null ||
      genres.isNotEmpty ||
      careerLevels.isNotEmpty ||
      hideClosed;

  /// 검색어를 뺀 필터만 초기화한 사본. 필터 시트의 `초기화`·빈 상태의 `필터 초기화`.
  RecruitPostFilter clearFilters() => RecruitPostFilter(keyword: keyword);

  RecruitPostFilter copyWith({
    RecruitRegion? Function()? region,
    Set<RecruitGenre>? genres,
    Set<RecruitCareerLevel>? careerLevels,
    String? keyword,
    bool? hideClosed,
  }) => RecruitPostFilter(
    region: region != null ? region() : this.region,
    genres: genres ?? this.genres,
    careerLevels: careerLevels ?? this.careerLevels,
    keyword: keyword ?? this.keyword,
    hideClosed: hideClosed ?? this.hideClosed,
  );

  @override
  bool operator ==(Object other) =>
      other is RecruitPostFilter &&
      other.region == region &&
      _sameSet(other.genres, genres) &&
      _sameSet(other.careerLevels, careerLevels) &&
      other.keyword == keyword &&
      other.hideClosed == hideClosed;

  @override
  int get hashCode => Object.hash(
    region,
    Object.hashAllUnordered(genres),
    Object.hashAllUnordered(careerLevels),
    keyword,
    hideClosed,
  );

  static bool _sameSet<T>(Set<T> a, Set<T> b) =>
      a.length == b.length && a.containsAll(b);
}
