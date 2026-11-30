import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/recruit_post_draft.dart';
import '../../models/recruit_post_failure.dart';
import '../../models/recruit_post_options.dart';
import '../providers/recruit_post_providers.dart';

/// 공고 작성 상태. 입력값([draft])도 여기 둔다. 실패해도 지우지 않아 그대로 다시 보낼 수 있다.
class RecruitPostCreateState {
  const RecruitPostCreateState({
    this.draft = const RecruitPostDraft(),
    this.issues = const {},
    this.serverReasons = const {},
    this.submitting = false,
    this.failure,
    this.recruitPostId,
  });

  final RecruitPostDraft draft;

  /// 고쳐야 할 항목. 공고 올리기를 누른 뒤에만 채운다. 화면이 입력칸 아래에 안내한다.
  final Map<RecruitPostField, RecruitPostIssue> issues;

  /// `COMMON_004`의 서버 문구. [RecruitPostIssue.rejected]인 칸에 그대로 보인다.
  final Map<RecruitPostField, String> serverReasons;

  /// 보내는 중. 버튼은 로딩으로 보이고 다시 눌리지 않는다.
  final bool submitting;

  /// 마지막 요청이 실패한 이유. 화면은 이 값이 생기면 안내를 띄운다.
  final RecruitPostFailureReason? failure;

  /// 서버가 만든 공고 ID. 생기면 화면이 완료 시트를 띄운다.
  final int? recruitPostId;

  /// 다시 보낼 수 없다: 보내는 중이거나 이미 만들었다.
  bool get locked => submitting || recruitPostId != null;

  RecruitPostCreateState _editing(
    RecruitPostDraft draft,
    RecruitPostField field,
  ) => RecruitPostCreateState(
    draft: draft,
    // 고친 칸의 안내만 지운다. 다른 칸 안내는 다시 누를 때까지 남긴다.
    issues: {...issues}..remove(field),
    serverReasons: {...serverReasons}..remove(field),
  );
}

/// 공연 ID별 공고 작성. 화면을 닫으면(로그아웃 포함) 버리고, 그 뒤에 도착한 응답은 반영하지 않는다.
final recruitPostCreateProvider = NotifierProvider.autoDispose
    .family<RecruitPostCreateViewModel, RecruitPostCreateState, int>(
      RecruitPostCreateViewModel.new,
      dependencies: [recruitPostRepositoryProvider, recruitPostTodayProvider],
    );

class RecruitPostCreateViewModel extends Notifier<RecruitPostCreateState> {
  RecruitPostCreateViewModel(this.concertId);

  final int concertId;

  @override
  RecruitPostCreateState build() => const RecruitPostCreateState();

  void selectCareerLevel(RecruitCareerLevel level) {
    if (state.locked) return;
    state = state._editing(
      state.draft.copyWith(careerLevel: level),
      RecruitPostField.careerLevel,
    );
  }

  /// 팀 유형을 켜거나 끈다. 여러 개 고를 수 있다.
  void toggleTeamType(RecruitTeamType type) {
    if (state.locked) return;
    final types = {...state.draft.teamTypes};
    if (!types.remove(type)) types.add(type);
    state = state._editing(
      state.draft.copyWith(teamTypes: types),
      RecruitPostField.teamTypes,
    );
  }

  void setDeadline(DateTime deadline) {
    if (state.locked) return;
    state = state._editing(
      state.draft.copyWith(deadline: deadline),
      RecruitPostField.deadline,
    );
  }

  void setDescription(String description) {
    if (state.locked) return;
    // 글자를 칠 때마다 다른 칸 안내까지 다시 그리지 않도록 소개 칸 안내만 지운다.
    state = state._editing(
      state.draft.copyWith(description: description),
      RecruitPostField.description,
    );
  }

  /// 입력값을 검사하고, 통과하면 공고를 올린다. [RecruitPostCreateState.locked]면 무시한다.
  /// [performDate]는 공연 날짜(미정이면 null)로, 마감일 상한을 미리 알리는 데만 쓴다.
  Future<void> submit({required DateTime? performDate}) async {
    if (state.locked) return;
    final draft = state.draft;
    final issues = draft.validate(
      today: ref.read(recruitPostTodayProvider)(),
      performDate: performDate,
    );
    if (issues.isNotEmpty) {
      state = RecruitPostCreateState(draft: draft, issues: issues);
      return;
    }
    state = RecruitPostCreateState(draft: draft, submitting: true);
    final operation = ref;
    try {
      final recruitPostId = await operation
          .read(recruitPostRepositoryProvider)
          .create(concertId, draft);
      // 화면을 닫았으면(로그아웃 포함) 늦은 응답은 버린다.
      if (!operation.mounted) return;
      state = RecruitPostCreateState(
        draft: draft,
        recruitPostId: recruitPostId,
      );
    } on RecruitPostFailure catch (failure) {
      if (!operation.mounted) return;
      if (kDebugMode) debugPrint('[RecruitPostCreate] 작성 실패: $failure');
      state = RecruitPostCreateState(
        draft: draft,
        issues: failure.issues,
        serverReasons: failure.serverReasons,
        failure: failure.reason,
      );
    } catch (error) {
      // 예상하지 못한 오류도 입력값을 남기고 다시 누르게 한다. 중복은 서버가 `RECRUIT_002`로 막는다.
      if (!operation.mounted) return;
      if (kDebugMode) debugPrint('[RecruitPostCreate] 작성 실패: $error');
      state = RecruitPostCreateState(
        draft: draft,
        failure: RecruitPostFailureReason.failed,
      );
    }
  }

  /// 실패 안내를 닫았다. 같은 실패로 안내를 다시 띄우지 않는다.
  void dismissFailure() {
    if (state.failure == null) return;
    state = RecruitPostCreateState(
      draft: state.draft,
      issues: state.issues,
      serverReasons: state.serverReasons,
    );
  }
}
