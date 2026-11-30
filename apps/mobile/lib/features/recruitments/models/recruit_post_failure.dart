import 'recruit_post_draft.dart';

/// 공고를 올리거나 고치지 못한 이유. 화면은 이유별로 안내와 다음 행동을 고른다.
/// 오류 코드와 앱 처리는 docs/api/recruit-post-create.md "에러".
enum RecruitPostFailureReason {
  /// 입력값을 서버가 받지 않았다. [RecruitPostFailure.issues]에 입력칸별 문제가 있다.
  invalid,

  /// 이미 지난 공연이다 (`RECRUIT_006`).
  concertEnded,

  /// 공연이 없거나 삭제됐다 (`CONCERT_001`).
  concertMissing,

  /// 살아 있는 공고가 이미 있다 (`RECRUIT_002`).
  alreadyExists,

  /// 공고가 없거나 이미 삭제됐다 (`RECRUIT_001`).
  postMissing,

  /// 이미 마감된 공고라 수정·마감할 수 없다 (`RECRUIT_004`, 마감일이 지난 경우 포함).
  postClosed,

  /// 주최 대표자가 아니다 (`AUTH_005`, JECT-248 이후).
  forbidden,

  /// 올라가지 않았거나 응답을 받지 못했다. 입력값을 그대로 두고 다시 누를 수 있다.
  /// 이미 올라간 뒤 다시 보내도 서버가 `RECRUIT_002`로 막아 공고가 두 개 생기지 않는다.
  failed,
}

/// 공고 작성·수정·마감·삭제 실패.
class RecruitPostFailure implements Exception {
  const RecruitPostFailure(
    this.reason, {
    this.issues = const {},
    this.serverReasons = const {},
    this.cause,
  });

  final RecruitPostFailureReason reason;
  final Map<RecruitPostField, RecruitPostIssue> issues;

  /// `COMMON_004`의 `errors[].reason`. 입력칸 아래에 서버 문구를 그대로 보인다.
  final Map<RecruitPostField, String> serverReasons;

  /// 원래 오류. 디버그 로그에서 서버 오류 코드를 보려고 둔다.
  final Object? cause;

  @override
  String toString() => 'RecruitPostFailure(${reason.name}, $issues, $cause)';
}
