import 'recruit_post_options.dart';

/// 팀 모집 탭 목록의 공고 카드 한 장 (`GET /api/v1/recruit-posts`의 `RecruitPostSummaryResponse`).
///
/// 카드(Figma 1946:17693)에 보이는 값만 둔다. `isMine`은 서버가 아직 항상 false라 뺐다.
class RecruitPostSummary {
  const RecruitPostSummary({
    required this.recruitPostId,
    required this.title,
    required this.posterImageUrl,
    required this.genres,
    required this.region,
    required this.closed,
    required this.deadline,
    required this.careerLevel,
    required this.joinedTeamCount,
    required this.recruitTeamCount,
    required this.favorite,
    this.performDate,
  });

  final int recruitPostId;

  /// 공연 제목.
  final String title;

  /// 공연 포스터. 없으면 null (회색 칸).
  final String? posterImageUrl;

  /// 앱이 아는 장르만. 카드 아래 태그.
  final List<RecruitGenre> genres;

  /// 공연 지역 표시 글자 (예: `서울 마포구`).
  final String region;

  /// 마감됐다(직접 마감 또는 마감일 지남). 카드에 `마감` 태그.
  final bool closed;

  /// 공고 마감일. 형식이 다르면 null이고 D-day를 숨긴다.
  final DateTime? deadline;

  /// 원하는 팀의 연주 기간. 앱이 모르는 코드면 null이고 글자를 숨긴다.
  final RecruitCareerLevel? careerLevel;

  /// 합류한 팀 수(주최 팀 제외).
  final int joinedTeamCount;

  /// 모집 팀 수(주최 팀 제외).
  final int recruitTeamCount;

  /// 내가 찜했다.
  final bool favorite;

  /// 공연 날짜 (서버 `LocalDate`, 예: `2026-12-20`). 홈 카드가 `12.20(일)`로 보인다. null이면 미정.
  final String? performDate;

  /// `N팀 더 모집`의 N. 다 찼으면 0.
  int get remainingTeamCount => recruitTeamCount > joinedTeamCount
      ? recruitTeamCount - joinedTeamCount
      : 0;

  /// 마감일까지 남은 날 (`D-10`의 10). 마감일이 오늘이면 0, 지났거나 모르면 null.
  int? daysLeft(DateTime today) {
    final end = deadline;
    if (end == null) return null;
    final days = DateTime(
      end.year,
      end.month,
      end.day,
    ).difference(DateTime(today.year, today.month, today.day)).inDays;
    return days < 0 ? null : days;
  }

  /// 찜·마감만 바꾼 사본. 찜 버튼을 누르면 서버 응답 전에 먼저 바꿔 보이고, 상세에서 마감하면 카드에 옮긴다.
  RecruitPostSummary copyWith({bool? favorite, bool? closed}) =>
      RecruitPostSummary(
        recruitPostId: recruitPostId,
        title: title,
        posterImageUrl: posterImageUrl,
        genres: genres,
        region: region,
        closed: closed ?? this.closed,
        deadline: deadline,
        careerLevel: careerLevel,
        joinedTeamCount: joinedTeamCount,
        recruitTeamCount: recruitTeamCount,
        favorite: favorite ?? this.favorite,
        performDate: performDate,
      );
}
