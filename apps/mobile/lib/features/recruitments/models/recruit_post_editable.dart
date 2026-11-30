import 'recruit_post_draft.dart';

/// 수정 화면을 채울 공고 (`GET /api/v1/recruit-posts/{recruitPostId}`에서 수정에 쓰는 값만).
class RecruitPostEditable {
  const RecruitPostEditable({
    required this.recruitPostId,
    required this.closed,
    required this.draft,
    required this.performDate,
  });

  final int recruitPostId;

  /// 마감됐다(직접 마감 또는 마감일 지남). 서버가 수정을 막는다 (`RECRUIT_004`).
  final bool closed;

  /// 지금 공고 값. 앱이 모르는 코드는 비워 둬 다시 고르게 한다.
  final RecruitPostDraft draft;

  /// 공연 날짜. 마감일 상한이고, 미정이면 null.
  final DateTime? performDate;
}
