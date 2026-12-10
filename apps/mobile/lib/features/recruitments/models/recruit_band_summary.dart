import 'recruit_post_options.dart';

/// 팀 모집 탭 `팀` 목록의 밴드 한 줄 (`GET /api/v1/recruit-posts/bands`의 `BandSummaryResponse`).
class RecruitBandSummary {
  const RecruitBandSummary({
    required this.bandId,
    required this.name,
    required this.profileImageUrl,
    required this.genres,
    required this.careerLabel,
    required this.regionCode,
    required this.memberCount,
  });

  final int bandId;
  final String name;

  /// 밴드 프로필 사진. 없으면 null (회색 칸).
  final String? profileImageUrl;

  /// 앱이 아는 장르만.
  final List<RecruitGenre> genres;

  /// 밴드 연주 기간 글자 (예: `1~3년`). 앱이 모르는 코드면 null.
  final String? careerLabel;

  /// 활동 지역 코드 (예: `SEOUL`). 화면이 지역 코드 목록으로 이름을 찾는다.
  final String? regionCode;

  /// 서버가 팀 목록에 내려준 팀원 수.
  final int memberCount;
}
