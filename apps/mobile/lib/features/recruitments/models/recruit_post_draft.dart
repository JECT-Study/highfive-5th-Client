import 'recruit_post_options.dart';

/// 공고 작성 폼에서 고칠 수 있는 항목. 순서는 화면 위에서 아래 순서다.
enum RecruitPostField { careerLevel, teamTypes, deadline, description }

/// 항목을 고쳐야 하는 이유. 안내 문구는 화면이 정한다.
enum RecruitPostIssue {
  /// 비었다 (연주 기간·팀 유형·마감일·소개).
  missing,

  /// 소개가 [RecruitPostDraft.descriptionMaxLength]자를 넘는다.
  tooLong,

  /// 마감일이 오늘보다 이전이다 (`RECRUIT_003`).
  pastDate,

  /// 마감일이 공연 날짜보다 늦다 (`RECRUIT_005`).
  afterPerformDate,

  /// 서버가 받지 않았다 (`COMMON_004`). 문구는 서버 `reason`을 보인다.
  rejected,
}

/// 모집 공고 작성 폼의 입력값. Swagger `RecruitPostRequest` 검증과 같은 규칙으로 [validate]한다.
/// 최종 판단은 서버가 한다 (docs/api/recruit-post-create.md).
class RecruitPostDraft {
  const RecruitPostDraft({
    this.careerLevel,
    this.teamTypes = const {},
    this.deadline,
    this.description = '',
  });

  /// 서버 `description` 최대 길이. Figma는 200이지만 서버를 따른다.
  static const descriptionMaxLength = 500;

  final RecruitCareerLevel? careerLevel;
  final Set<RecruitTeamType> teamTypes;
  final DateTime? deadline;
  final String description;

  RecruitPostDraft copyWith({
    RecruitCareerLevel? careerLevel,
    Set<RecruitTeamType>? teamTypes,
    DateTime? deadline,
    String? description,
  }) => RecruitPostDraft(
    careerLevel: careerLevel ?? this.careerLevel,
    teamTypes: teamTypes ?? this.teamTypes,
    deadline: deadline ?? this.deadline,
    description: description ?? this.description,
  );

  /// 고쳐야 할 항목. 비어 있으면 보낼 수 있다.
  /// [today]·[performDate]의 시각은 보지 않는다. [performDate]가 null(미정)이면 마감일 상한을 보지 않는다.
  Map<RecruitPostField, RecruitPostIssue> validate({
    required DateTime today,
    required DateTime? performDate,
  }) {
    final issues = <RecruitPostField, RecruitPostIssue>{};
    if (careerLevel == null) {
      issues[RecruitPostField.careerLevel] = RecruitPostIssue.missing;
    }
    if (teamTypes.isEmpty) {
      issues[RecruitPostField.teamTypes] = RecruitPostIssue.missing;
    }
    final date = deadline;
    if (date == null) {
      issues[RecruitPostField.deadline] = RecruitPostIssue.missing;
    } else if (dateOnly(date).isBefore(dateOnly(today))) {
      issues[RecruitPostField.deadline] = RecruitPostIssue.pastDate;
    } else if (performDate != null &&
        dateOnly(date).isAfter(dateOnly(performDate))) {
      issues[RecruitPostField.deadline] = RecruitPostIssue.afterPerformDate;
    }
    final text = description.trim();
    if (text.isEmpty) {
      issues[RecruitPostField.description] = RecruitPostIssue.missing;
    } else if (text.length > descriptionMaxLength) {
      issues[RecruitPostField.description] = RecruitPostIssue.tooLong;
    }
    return issues;
  }

  static DateTime dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}
