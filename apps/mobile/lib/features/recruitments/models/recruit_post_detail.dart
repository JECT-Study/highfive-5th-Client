import 'recruit_post_options.dart';

/// 공고 상세 화면 (`GET /api/v1/recruit-posts/{recruitPostId}`의 `RecruitPostDetailResponse`).
///
/// 날짜·시간은 서버 문자열(`2026-10-12`, `19:00:00`) 그대로 두고 화면이 `date_format.dart`로 바꾼다.
class RecruitPostDetail {
  const RecruitPostDetail({
    required this.recruitPostId,
    required this.closed,
    required this.deadline,
    required this.careerLevel,
    required this.teamTypes,
    required this.description,
    required this.joinedTeamCount,
    required this.recruitTeamCount,
    required this.concert,
    required this.teams,
    required this.favorite,
    required this.mine,
    required this.canInquire,
    this.isFixture = false,
  });

  final int recruitPostId;

  /// 마감됐다(직접 마감 또는 마감일 지남). `마감` 태그, 문의하기 꺼짐.
  final bool closed;

  /// 공고 마감일 `yyyy-MM-dd`. `D-30` 태그.
  final String deadline;

  /// 원하는 연주 기간. 앱이 모르는 코드면 null이고 칸을 숨긴다.
  final RecruitCareerLevel? careerLevel;

  /// 이런 팀을 찾아요. 앱이 아는 코드만.
  final List<RecruitTeamType> teamTypes;
  final String description;

  /// 합류한 팀 수(주최 팀 제외).
  final int joinedTeamCount;

  /// 모집 팀 수(주최 팀 제외).
  final int recruitTeamCount;
  final RecruitPostConcert concert;

  /// 주최 팀 + 합류한 팀. 라인업 순서. 삭제된 밴드는 빠져 있다.
  final List<RecruitPostTeam> teams;

  /// 내가 찜했다.
  final bool favorite;

  /// 내가 주최 대표자인 공고. 공고 관리·받은 문의 버튼을 보인다 (서버는 아직 항상 false).
  final bool mine;

  /// 문의하기를 누를 수 있다. 지금 서버는 마감이 아니면 true.
  final bool canInquire;

  /// 기기 안에서 만든 목업 공고. 실제 문의 생성 요청에는 보낼 수 없다.
  final bool isFixture;

  bool get acceptsInquiry =>
      canInquire &&
      !closed &&
      !mine &&
      !isFixture &&
      recruitPostId > 0 &&
      concert.concertId > 0;

  /// 확정된 팀 수. 주최 팀을 더한다 (공연 페이지 모집 현황과 같은 셈).
  int get confirmedTeamCount => joinedTeamCount + 1;

  /// 더 모집할 팀 수. 다 찼으면 0.
  int get remainingTeamCount => recruitTeamCount > joinedTeamCount
      ? recruitTeamCount - joinedTeamCount
      : 0;

  /// 팀당 대관비 (Figma `팀당 약 150,000원`). 전체 대관비를 주최 팀 포함 전체 팀 수로 나눠 내린다.
  int? get rentalFeePerTeam {
    final fee = concert.rentalFee;
    if (fee == null) return null;
    return fee ~/ (recruitTeamCount + 1);
  }

  /// 찜만 바꾼 사본. 찜 버튼을 누르면 서버 응답 전에 먼저 바꿔 보인다.
  RecruitPostDetail copyWith({bool? favorite}) => RecruitPostDetail(
    recruitPostId: recruitPostId,
    closed: closed,
    deadline: deadline,
    careerLevel: careerLevel,
    teamTypes: teamTypes,
    description: description,
    joinedTeamCount: joinedTeamCount,
    recruitTeamCount: recruitTeamCount,
    concert: concert,
    teams: teams,
    favorite: favorite ?? this.favorite,
    mine: mine,
    canInquire: canInquire,
    isFixture: isFixture,
  );
}

/// 공고의 공연 정보 (`ConcertInfo`). 정해지지 않은 값은 null.
class RecruitPostConcert {
  const RecruitPostConcert({
    required this.concertId,
    required this.title,
    required this.genres,
    this.performDate,
    this.startTime,
    this.endTime,
    this.place,
    this.address,
    this.region,
    this.rentalFee,
    this.posterImageUrl,
  });

  final int concertId;
  final String title;

  /// 장르 표시 이름 (예: 록). 앱이 모르는 코드는 빠져 있다.
  final List<String> genres;

  /// `yyyy-MM-dd`.
  final String? performDate;

  /// `HH:mm:ss`.
  final String? startTime;
  final String? endTime;

  /// 공연장 이름 (예: 홍대 놀이터).
  final String? place;

  /// 공연장 주소 (예: 서울 마포구 와우산로 00 지하 1층).
  final String? address;

  /// 지역 (예: 서울 마포구). 제목 아래 장르 옆.
  final String? region;

  /// 전체 대관비(원).
  final int? rentalFee;
  final String? posterImageUrl;
}

/// 참여 밴드 하나 (`TeamInfo`). 셋리스트는 서버가 아직 비워 보내 두지 않는다.
class RecruitPostTeam {
  const RecruitPostTeam({
    required this.bandId,
    required this.name,
    required this.host,
    this.profileImageUrl,
  });

  final int bandId;
  final String name;

  /// 주최 팀. 사진 위에 `주최` 배지.
  final bool host;
  final String? profileImageUrl;
}
