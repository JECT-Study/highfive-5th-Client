import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/recruit_post_detail.dart';
import '../../models/recruit_post_failure.dart';
import '../providers/recruit_post_providers.dart';
import 'recruit_favorite_list_view_model.dart';
import 'recruit_post_list_view_model.dart';

/// 공고 상세에서 하는 쓰기 명령.
enum RecruitPostDetailCommand { favorite, close, delete }

/// 공고 상세 화면 상태 (기능명세서 15).
class RecruitPostDetailState {
  const RecruitPostDetailState({
    this.post,
    this.loadFailure,
    this.running,
    this.failure,
    this.deleted = false,
  });

  /// 읽은 공고. null이고 [loadFailure]도 없으면 읽는 중이다.
  final RecruitPostDetail? post;

  /// 처음 읽기 실패. 다시 읽기([RecruitPostDetailViewModel.reload])로 지운다.
  final RecruitPostFailureReason? loadFailure;

  /// 보내는 중인 명령. 있으면 다른 명령을 받지 않는다.
  final RecruitPostDetailCommand? running;

  /// 마지막 명령 실패. 화면이 안내를 한 번 띄우고 [RecruitPostDetailViewModel.acknowledge]를 부른다.
  final ({RecruitPostDetailCommand command, RecruitPostFailureReason reason})?
  failure;

  /// 공고를 지웠다. 화면은 이전 화면으로 돌아간다.
  final bool deleted;

  bool get loading => post == null && loadFailure == null;

  RecruitPostDetailState copyWith({
    RecruitPostDetail? post,
    RecruitPostDetailCommand? Function()? running,
    ({RecruitPostDetailCommand command, RecruitPostFailureReason reason})?
    Function()?
    failure,
    bool? deleted,
  }) => RecruitPostDetailState(
    post: post ?? this.post,
    loadFailure: loadFailure,
    running: running != null ? running() : this.running,
    failure: failure != null ? failure() : this.failure,
    deleted: deleted ?? this.deleted,
  );
}

/// 공고 ID별 상세 화면 ViewModel. 공고 관리(마감·삭제)는 주최 대표자만 보지만 최종 판단은 서버가 한다.
final recruitPostDetailProvider = NotifierProvider.autoDispose
    .family<RecruitPostDetailViewModel, RecruitPostDetailState, int>(
      RecruitPostDetailViewModel.new,
      dependencies: [
        recruitPostRepositoryProvider,
        recruitPostListProvider,
        recruitFavoriteListProvider,
      ],
    );

class RecruitPostDetailViewModel extends Notifier<RecruitPostDetailState> {
  RecruitPostDetailViewModel(this.recruitPostId);

  final int recruitPostId;

  /// 읽기 요청 번호. 늦게 온 이전 응답이 새 값을 덮지 않게 한다.
  int _loadId = 0;

  @override
  RecruitPostDetailState build() {
    _load();
    return const RecruitPostDetailState();
  }

  /// 처음부터 다시 읽는다 (오류 화면의 다시 시도).
  Future<void> reload() {
    state = const RecruitPostDetailState();
    return _load();
  }

  /// 보이는 값은 두고 새로 읽는다 (수정 화면에서 돌아왔을 때, 마감 뒤).
  Future<void> refresh() => _load();

  /// 찜을 바꾼다. 서버 응답 전에 먼저 바꿔 보이고, 실패하면 되돌린다.
  Future<void> toggleFavorite() async {
    final post = state.post;
    if (post == null || state.running != null) return;
    final favorite = !post.favorite;
    // 뒤에 열려 있는 목록(팀 모집 탭·검색 결과·저장한 공고)도 누른 순간 같이 바꾼다. 상세가 응답 전에 닫혀도
    // 목록은 이 값을 지닌다. 실패하면 이때 잡아 둔 목록만 되돌린다 (계정이 바뀌어 사라진 목록은 건너뛴다).
    final lists = _openLists();
    for (final list in lists) {
      list.applyFavorite(recruitPostId, favorite: favorite);
    }
    state = state.copyWith(
      post: post.copyWith(favorite: favorite),
      running: () => RecruitPostDetailCommand.favorite,
    );
    try {
      await ref
          .read(recruitPostRepositoryProvider)
          .setFavorite(recruitPostId, favorite: favorite);
      if (!ref.mounted) return;
      state = state.copyWith(running: () => null);
    } catch (error) {
      // 이전 계정의 응답은 네트워크 단에서 취소 오류로 온다. 화면이 닫혔어도 목록은 되돌린다.
      for (final list in lists) {
        list.applyFavorite(recruitPostId, favorite: !favorite);
      }
      if (!ref.mounted) return;
      _log(RecruitPostDetailCommand.favorite, error);
      state = state.copyWith(
        post: state.post?.copyWith(favorite: !favorite),
        running: () => null,
        failure: () => (
          command: RecruitPostDetailCommand.favorite,
          reason: _reasonOf(error),
        ),
      );
    }
  }

  /// 지금 열려 있는 공고 목록 ViewModel들(팀 모집 탭·검색·저장한 공고). 없는 목록은 만들지 않는다.
  List<RecruitPostChangeTarget> _openLists() => [
    for (final mode in RecruitPostListMode.values)
      if (ref.exists(recruitPostListProvider(mode)))
        ref.read(recruitPostListProvider(mode).notifier),
    if (ref.exists(recruitFavoriteListProvider))
      ref.read(recruitFavoriteListProvider.notifier),
  ];

  /// 모집을 마감한다. 다시 열 수 없다.
  Future<void> close() => _manage(RecruitPostDetailCommand.close);

  /// 공고를 지운다.
  Future<void> delete() => _manage(RecruitPostDetailCommand.delete);

  /// 안내를 닫았다. 같은 실패로 안내를 다시 띄우지 않는다.
  void acknowledge() {
    if (state.failure == null) return;
    state = state.copyWith(failure: () => null);
  }

  Future<void> _load() async {
    final loadId = ++_loadId;
    try {
      final post = await ref
          .read(recruitPostRepositoryProvider)
          .fetchDetail(recruitPostId);
      if (!ref.mounted || loadId != _loadId) return;
      state = RecruitPostDetailState(
        post: post,
        running: state.running,
        failure: state.failure,
      );
    } catch (error) {
      if (!ref.mounted || loadId != _loadId) return;
      if (kDebugMode) debugPrint('[RecruitPostDetail] 읽기 실패: $error');
      // 이미 보이는 공고가 있으면 그대로 둔다 (새로 읽기 실패).
      if (state.post != null) return;
      state = RecruitPostDetailState(loadFailure: _reasonOf(error));
    }
  }

  /// 같은 명령을 다시 보내도 서버가 `RECRUIT_004`·`RECRUIT_001`로 끝내 두 번 반영되지 않는다.
  Future<void> _manage(RecruitPostDetailCommand command) async {
    if (state.post == null || state.running != null) return;
    state = state.copyWith(running: () => command);
    final repository = ref.read(recruitPostRepositoryProvider);
    // 결과는 뒤에 열린 목록(조건·검색어 유지)에도 옮긴다. 상세가 먼저 닫혀도 옮기도록 지금 잡아 둔다.
    final lists = _openLists();
    void applyToLists({required bool deleted}) {
      for (final list in lists) {
        deleted
            ? list.applyDeleted(recruitPostId)
            : list.applyClosed(recruitPostId);
      }
    }

    try {
      switch (command) {
        case RecruitPostDetailCommand.close:
          await repository.close(recruitPostId);
        case RecruitPostDetailCommand.delete:
          await repository.delete(recruitPostId);
        case RecruitPostDetailCommand.favorite:
          return;
      }
      applyToLists(deleted: command == RecruitPostDetailCommand.delete);
      if (!ref.mounted) return;
      state = state.copyWith(
        running: () => null,
        deleted: command == RecruitPostDetailCommand.delete,
      );
      // 마감하면 태그·버튼이 바뀌므로 다시 읽는다.
      if (command == RecruitPostDetailCommand.close) await _load();
    } catch (error) {
      final reason = _reasonOf(error);
      // 이미 지워졌거나 마감된 공고면 목록도 그 상태로 맞춘다.
      if (reason == RecruitPostFailureReason.postMissing) {
        applyToLists(deleted: true);
      } else if (reason == RecruitPostFailureReason.postClosed) {
        applyToLists(deleted: false);
      }
      if (!ref.mounted) return;
      _log(command, error);
      state = state.copyWith(
        running: () => null,
        failure: () => (command: command, reason: reason),
      );
      // 이미 마감된 공고면 보이는 값이 오래된 것이다.
      if (reason == RecruitPostFailureReason.postClosed) await _load();
    }
  }

  static RecruitPostFailureReason _reasonOf(Object error) => switch (error) {
    RecruitPostFailure(:final reason) => reason,
    _ => RecruitPostFailureReason.failed,
  };

  static void _log(RecruitPostDetailCommand command, Object error) {
    if (kDebugMode) {
      debugPrint('[RecruitPostDetail] ${command.name} 실패: $error');
    }
  }
}
