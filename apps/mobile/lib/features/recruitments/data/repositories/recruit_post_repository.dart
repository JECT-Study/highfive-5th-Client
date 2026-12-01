import '../../../../core/error/app_exception.dart';
import '../../models/recruit_post_detail.dart';
import '../../models/recruit_post_draft.dart';
import '../../models/recruit_post_editable.dart';
import '../../models/recruit_post_failure.dart';
import '../dto/recruit_post_create_request_dto.dart';
import '../dto/recruit_post_error_dto.dart';
import '../services/recruit_post_service.dart';

/// 모집 공고 읽기·쓰기 계약. 실패는 [RecruitPostFailure]로 던진다.
abstract interface class RecruitPostRepository {
  /// [draft]로 공연에 공고를 만들고 새 공고 ID를 돌려준다.
  Future<int> create(int concertId, RecruitPostDraft draft);

  /// 수정 화면을 채울 공고를 읽는다.
  Future<RecruitPostEditable> fetchEditable(int recruitPostId);

  /// 공고 상세 화면 값을 읽는다. 마감된 공고도 열린다.
  Future<RecruitPostDetail> fetchDetail(int recruitPostId);

  /// [favorite]이면 찜하고 아니면 푼다. 서버는 같은 요청을 여러 번 받아도 같다.
  Future<void> setFavorite(int recruitPostId, {required bool favorite});

  /// 공고 내용을 [draft]로 통째로 바꾼다.
  Future<void> update(int recruitPostId, RecruitPostDraft draft);

  /// 공고를 마감한다. 다시 열 수 없다.
  Future<void> close(int recruitPostId);

  /// 공고를 지운다. 그 공연에는 새 공고를 쓸 수 있다.
  Future<void> delete(int recruitPostId);
}

/// 실서버 `POST /api/v1/concerts/{concertId}/recruit-posts`.
class RemoteRecruitPostRepository implements RecruitPostRepository {
  RemoteRecruitPostRepository(this._service);

  final RecruitPostService _service;

  @override
  Future<int> create(int concertId, RecruitPostDraft draft) async {
    try {
      return await _service.create(
        concertId,
        RecruitPostCreateRequestDto.fromDraft(draft),
      );
    } on RecruitPostErrorDto catch (error) {
      throw _failureOf(error);
    }
  }

  @override
  Future<RecruitPostEditable> fetchEditable(int recruitPostId) async {
    try {
      return (await _service.fetch(recruitPostId)).toModel();
    } on RecruitPostErrorDto catch (error) {
      throw _failureOf(error);
    }
  }

  @override
  Future<RecruitPostDetail> fetchDetail(int recruitPostId) async {
    try {
      return (await _service.fetch(recruitPostId)).toDetail();
    } on RecruitPostErrorDto catch (error) {
      throw _failureOf(error);
    }
  }

  @override
  Future<void> setFavorite(int recruitPostId, {required bool favorite}) async {
    try {
      if (favorite) {
        await _service.addFavorite(recruitPostId);
      } else {
        await _service.removeFavorite(recruitPostId);
      }
    } on RecruitPostErrorDto catch (error) {
      throw _failureOf(error);
    }
  }

  @override
  Future<void> update(int recruitPostId, RecruitPostDraft draft) async {
    try {
      await _service.update(
        recruitPostId,
        RecruitPostCreateRequestDto.fromDraft(draft),
      );
    } on RecruitPostErrorDto catch (error) {
      throw _failureOf(error);
    }
  }

  @override
  Future<void> close(int recruitPostId) async {
    try {
      await _service.close(recruitPostId);
    } on RecruitPostErrorDto catch (error) {
      throw _failureOf(error);
    }
  }

  @override
  Future<void> delete(int recruitPostId) async {
    try {
      await _service.delete(recruitPostId);
    } on RecruitPostErrorDto catch (error) {
      throw _failureOf(error);
    }
  }

  /// 서버 오류 코드 → 실패 이유 (docs/api/recruit-post-create.md·recruit-post-manage.md "에러").
  static RecruitPostFailure _failureOf(RecruitPostErrorDto error) {
    RecruitPostFailure of(RecruitPostFailureReason reason) =>
        RecruitPostFailure(reason, cause: error);
    RecruitPostFailure deadline(RecruitPostIssue issue) => RecruitPostFailure(
      RecruitPostFailureReason.invalid,
      issues: {RecruitPostField.deadline: issue},
      cause: error,
    );

    return switch (error.error) {
      ApiException(code: 'RECRUIT_003') => deadline(RecruitPostIssue.pastDate),
      ApiException(code: 'RECRUIT_005') => deadline(
        RecruitPostIssue.afterPerformDate,
      ),
      ApiException(code: 'RECRUIT_006') => of(
        RecruitPostFailureReason.concertEnded,
      ),
      ApiException(code: 'RECRUIT_002') => of(
        RecruitPostFailureReason.alreadyExists,
      ),
      ApiException(code: 'RECRUIT_001') => of(
        RecruitPostFailureReason.postMissing,
      ),
      ApiException(code: 'RECRUIT_004') => of(
        RecruitPostFailureReason.postClosed,
      ),
      ApiException(code: 'CONCERT_001') => of(
        RecruitPostFailureReason.concertMissing,
      ),
      ApiException(code: 'AUTH_005') => of(RecruitPostFailureReason.forbidden),
      ApiException(code: 'COMMON_004') => _rejected(error),
      _ => of(RecruitPostFailureReason.failed),
    };
  }

  /// `errors[].field`를 화면 입력칸으로 옮긴다. 알 수 없는 이름만 오면 일반 실패로 둔다.
  static RecruitPostFailure _rejected(RecruitPostErrorDto error) {
    final issues = <RecruitPostField, RecruitPostIssue>{};
    final reasons = <RecruitPostField, String>{};
    for (final MapEntry(key: name, value: reason)
        in error.fieldErrors.entries) {
      final field = _fieldOf(name);
      if (field == null) continue;
      issues[field] = RecruitPostIssue.rejected;
      reasons.update(
        field,
        (previous) => '$previous\n$reason',
        ifAbsent: () => reason,
      );
    }
    if (issues.isEmpty) {
      return RecruitPostFailure(RecruitPostFailureReason.failed, cause: error);
    }
    return RecruitPostFailure(
      RecruitPostFailureReason.invalid,
      issues: issues,
      serverReasons: reasons,
      cause: error,
    );
  }

  /// `teamTypes[0]`처럼 원소 위치가 붙은 이름도 앞부분으로 찾는다.
  static RecruitPostField? _fieldOf(String name) =>
      switch (name.split(RegExp(r'[.\[]')).first) {
        'wantedCareerLevel' => RecruitPostField.careerLevel,
        'teamTypes' => RecruitPostField.teamTypes,
        'deadline' => RecruitPostField.deadline,
        'description' => RecruitPostField.description,
        _ => null,
      };
}
