import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/recruit_post_draft.dart';
import '../../models/recruit_post_failure.dart';
import '../../models/recruit_post_options.dart';
import '../providers/recruit_post_providers.dart';

/// 공고 작성·수정 폼 상태. 입력값([draft])도 여기 둔다. 실패해도 지우지 않아 그대로 다시 보낼 수 있다.
class RecruitPostFormState {
  const RecruitPostFormState({
    this.draft = const RecruitPostDraft(),
    this.issues = const {},
    this.serverReasons = const {},
    this.submitting = false,
    this.failure,
    this.recruitPostId,
  });

  final RecruitPostDraft draft;

  /// 고쳐야 할 항목. 보내기를 누른 뒤에만 채운다. 화면이 입력칸 아래에 안내한다.
  final Map<RecruitPostField, RecruitPostIssue> issues;

  /// `COMMON_004`의 서버 문구. [RecruitPostIssue.rejected]인 칸에 그대로 보인다.
  final Map<RecruitPostField, String> serverReasons;

  /// 보내는 중. 버튼은 로딩으로 보이고 다시 눌리지 않는다.
  final bool submitting;

  /// 마지막 요청이 실패한 이유. 화면은 이 값이 생기면 안내를 띄운다.
  final RecruitPostFailureReason? failure;

  /// 저장한 공고 ID(작성은 새 ID, 수정은 그 공고 ID). 생기면 화면이 다음으로 넘어간다.
  final int? recruitPostId;

  /// 다시 보낼 수 없다: 보내는 중이거나 이미 저장했다.
  bool get locked => submitting || recruitPostId != null;

  RecruitPostFormState _editing(
    RecruitPostDraft draft,
    RecruitPostField field,
  ) => RecruitPostFormState(
    draft: draft,
    // 고친 칸의 안내만 지운다. 다른 칸 안내는 다시 누를 때까지 남긴다.
    issues: {...issues}..remove(field),
    serverReasons: {...serverReasons}..remove(field),
  );
}

/// 공고 폼의 입력·검증·보내기. 작성과 수정은 처음 값과 [send]만 다르다.
/// 화면을 닫으면(로그아웃 포함) 버리고, 그 뒤에 도착한 응답은 반영하지 않는다.
abstract class RecruitPostFormViewModel extends Notifier<RecruitPostFormState> {
  /// 검증을 통과한 [draft]를 서버에 보내고 저장한 공고 ID를 돌려준다.
  @protected
  Future<int> send(RecruitPostDraft draft);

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
    state = state._editing(
      state.draft.copyWith(description: description),
      RecruitPostField.description,
    );
  }

  /// 입력값을 검사하고, 통과하면 보낸다. [RecruitPostFormState.locked]면 무시한다.
  /// [performDate]는 공연 날짜(미정이면 null)로, 마감일 상한을 미리 알리는 데만 쓴다.
  Future<void> submit({required DateTime? performDate}) async {
    if (state.locked) return;
    final draft = state.draft;
    final issues = draft.validate(
      today: ref.read(recruitPostTodayProvider)(),
      performDate: performDate,
    );
    if (issues.isNotEmpty) {
      state = RecruitPostFormState(draft: draft, issues: issues);
      return;
    }
    state = RecruitPostFormState(draft: draft, submitting: true);
    final operation = ref;
    try {
      final recruitPostId = await send(draft);
      // 화면을 닫았으면(로그아웃 포함) 늦은 응답은 버린다.
      if (!operation.mounted) return;
      state = RecruitPostFormState(draft: draft, recruitPostId: recruitPostId);
    } on RecruitPostFailure catch (failure) {
      if (!operation.mounted) return;
      if (kDebugMode) debugPrint('[RecruitPostForm] 저장 실패: $failure');
      state = RecruitPostFormState(
        draft: draft,
        issues: failure.issues,
        serverReasons: failure.serverReasons,
        failure: failure.reason,
      );
    } catch (error) {
      // 예상하지 못한 오류도 입력값을 남기고 다시 누르게 한다.
      if (!operation.mounted) return;
      if (kDebugMode) debugPrint('[RecruitPostForm] 저장 실패: $error');
      state = RecruitPostFormState(
        draft: draft,
        failure: RecruitPostFailureReason.failed,
      );
    }
  }

  /// 실패 안내를 닫았다. 같은 실패로 안내를 다시 띄우지 않는다.
  void dismissFailure() {
    if (state.failure == null) return;
    state = RecruitPostFormState(
      draft: state.draft,
      issues: state.issues,
      serverReasons: state.serverReasons,
    );
  }
}

/// 공연 ID별 공고 작성. 다시 보내도 서버가 `RECRUIT_002`로 막아 공고가 두 개 생기지 않는다.
final recruitPostCreateProvider = NotifierProvider.autoDispose
    .family<RecruitPostCreateViewModel, RecruitPostFormState, int>(
      RecruitPostCreateViewModel.new,
      dependencies: [recruitPostRepositoryProvider, recruitPostTodayProvider],
    );

class RecruitPostCreateViewModel extends RecruitPostFormViewModel {
  RecruitPostCreateViewModel(this.concertId);

  final int concertId;

  @override
  RecruitPostFormState build() => const RecruitPostFormState();

  @override
  Future<int> send(RecruitPostDraft draft) =>
      ref.read(recruitPostRepositoryProvider).create(concertId, draft);
}

/// 공고 ID별 수정. 처음 값은 [recruitPostEditableProvider]가 읽은 공고다.
/// 화면은 공고를 읽은 뒤에만 이 Provider를 쓴다. 같은 내용으로 다시 보내도 결과가 같다(PUT).
final recruitPostEditProvider = NotifierProvider.autoDispose
    .family<RecruitPostEditViewModel, RecruitPostFormState, int>(
      RecruitPostEditViewModel.new,
      dependencies: [
        recruitPostRepositoryProvider,
        recruitPostTodayProvider,
        recruitPostEditableProvider,
      ],
    );

class RecruitPostEditViewModel extends RecruitPostFormViewModel {
  RecruitPostEditViewModel(this.recruitPostId);

  final int recruitPostId;

  @override
  RecruitPostFormState build() => RecruitPostFormState(
    draft: ref
        .read(recruitPostEditableProvider(recruitPostId))
        .requireValue
        .draft,
  );

  @override
  Future<int> send(RecruitPostDraft draft) async {
    await ref.read(recruitPostRepositoryProvider).update(recruitPostId, draft);
    return recruitPostId;
  }
}
