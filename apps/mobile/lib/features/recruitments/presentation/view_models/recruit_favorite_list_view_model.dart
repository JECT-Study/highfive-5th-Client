import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/recruit_favorite_repository.dart';
import '../../models/recruit_post_failure.dart';
import '../../models/recruit_post_summary.dart';
import '../providers/recruit_post_providers.dart';
import 'recruit_post_list_view_model.dart';

/// 저장한 공고 목록 읽기 상태.
enum RecruitFavoriteListStatus { loading, ready, failed }

/// 저장한 공고 목록 (기능명세서 18, Figma 1439:10778).
class RecruitFavoriteListState {
  const RecruitFavoriteListState({
    this.status = RecruitFavoriteListStatus.loading,
    this.items = const [],
    this.hasNext = false,
    this.loadingMore = false,
    this.loadMoreFailed = false,
    this.pending = const {},
    this.released,
    this.failure,
  });

  final RecruitFavoriteListStatus status;

  /// 최근 찜 순. 찜을 푼 공고는 안내가 닫힐 때까지 선 아이콘으로 남는다 (Figma 1439:10922).
  final List<RecruitPostSummary> items;

  /// 서버에 다음 페이지가 있다. 목록 끝에 닿으면 [RecruitFavoriteListViewModel.loadMore]가 읽는다.
  final bool hasNext;

  /// 다음 페이지를 읽는 중이다.
  final bool loadingMore;

  /// 다음 페이지를 읽지 못했다. 목록 끝에 `더 불러오기`가 보인다.
  final bool loadMoreFailed;

  /// 서버에 찜을 보내는 중인 공고. 응답 전에는 다시 누를 수 없다.
  final Set<int> pending;

  /// 방금 찜을 푼 공고. 화면이 "되돌리기" 안내를 한 번 띄우고 [RecruitFavoriteListViewModel.releaseShown]을 부른다.
  final int? released;

  /// 찜을 바꾸지 못했다. 화면이 안내를 한 번 띄우고 [RecruitFavoriteListViewModel.dismissFailure]를 부른다.
  final RecruitPostFailureReason? failure;

  RecruitFavoriteListState copyWith({
    RecruitFavoriteListStatus? status,
    List<RecruitPostSummary>? items,
    bool? hasNext,
    bool? loadingMore,
    bool? loadMoreFailed,
    Set<int>? pending,
    int? Function()? released,
    RecruitPostFailureReason? Function()? failure,
  }) => RecruitFavoriteListState(
    status: status ?? this.status,
    items: items ?? this.items,
    hasNext: hasNext ?? this.hasNext,
    loadingMore: loadingMore ?? this.loadingMore,
    loadMoreFailed: loadMoreFailed ?? this.loadMoreFailed,
    pending: pending ?? this.pending,
    released: released != null ? released() : this.released,
    failure: failure != null ? failure() : this.failure,
  );
}

final recruitFavoriteListProvider =
    NotifierProvider.autoDispose<
      RecruitFavoriteListViewModel,
      RecruitFavoriteListState
    >(
      RecruitFavoriteListViewModel.new,
      dependencies: [recruitFavoriteRepositoryProvider],
    );

class RecruitFavoriteListViewModel extends Notifier<RecruitFavoriteListState>
    implements RecruitPostChangeTarget {
  /// 첫 페이지 요청 번호. 늦게 온 이전 응답(다음 페이지 포함)이 새 목록을 덮지 않게 한다.
  int _loadId = 0;

  @override
  RecruitFavoriteListState build() {
    _load();
    return const RecruitFavoriteListState();
  }

  /// 처음부터 다시 읽는다 (오류 화면의 다시 시도, 당겨서 새로고침).
  Future<void> reload() {
    state = state.copyWith(
      status: state.items.isEmpty ? RecruitFavoriteListStatus.loading : null,
    );
    return _load();
  }

  /// 목록 끝에 닿았다. 읽는 중이거나 더 없으면 무시한다.
  /// 실패한 뒤에는 스크롤마다 다시 보내지 않고 [retryLoadMore](`더 불러오기`)를 기다린다.
  Future<void> loadMore() async {
    if (state.loadMoreFailed) return;
    await _loadMore();
  }

  /// `더 불러오기`: 읽지 못한 다음 페이지를 다시 읽는다.
  Future<void> retryLoadMore() => _loadMore();

  /// 찜을 풀면 서버 목록이 앞으로 당겨져 `지금 페이지 + 1`을 읽으면 공고를 건너뛴다.
  /// 그래서 서버에 찜으로 남은 카드 수로 다음 페이지를 정하고, 이미 있는 공고는 뺀다.
  Future<void> _loadMore() async {
    final current = state;
    if (current.status != RecruitFavoriteListStatus.ready ||
        !current.hasNext ||
        current.loadingMore) {
      return;
    }
    final loadId = _loadId;
    // 보내는 중인 카드는 서버 값을 몰라 세지 않는다. 적게 세면 겹친 공고만 다시 오고, 건너뛰지는 않는다.
    final kept = current.items
        .where(
          (item) =>
              item.favorite && !current.pending.contains(item.recruitPostId),
        )
        .length;
    final page = kept ~/ RecruitFavoriteRepository.pageSize + 1;
    state = current.copyWith(loadingMore: true, loadMoreFailed: false);
    try {
      final result = await ref
          .read(recruitFavoriteRepositoryProvider)
          .fetchFavorites(page: page);
      if (!ref.mounted || loadId != _loadId) return;
      final known = {for (final item in state.items) item.recruitPostId};
      state = state.copyWith(
        items: [
          ...state.items,
          for (final post in result.items)
            if (!known.contains(post.recruitPostId)) post,
        ],
        hasNext: result.hasNext,
        loadingMore: false,
      );
    } catch (error) {
      if (!ref.mounted || loadId != _loadId) return;
      if (kDebugMode) debugPrint('[RecruitFavoriteList] 다음 페이지 실패: $error');
      state = state.copyWith(loadingMore: false, loadMoreFailed: true);
    }
  }

  /// 카드의 찜 버튼. 찜한 공고는 풀고, 방금 푼 공고는 다시 찜한다.
  Future<void> toggleFavorite(int recruitPostId) async {
    final post = _find(recruitPostId);
    if (post == null) return;
    await _send(recruitPostId, favorite: !post.favorite);
  }

  /// "되돌리기": 방금 푼 찜을 다시 건다.
  Future<void> undo(int recruitPostId) async {
    final post = _find(recruitPostId);
    if (post == null || post.favorite) return;
    await _send(recruitPostId, favorite: true);
  }

  /// 되돌리기 안내가 닫혔다. 그 사이 다시 찜하지 않았으면 목록에서 뺀다.
  void removeReleased(int recruitPostId) {
    final post = _find(recruitPostId);
    // 응답 전에 안내가 닫혀도(다른 공고를 연달아 풀었을 때) 뺀다. 실패하면 실패 안내가 뜬다.
    if (post == null || post.favorite) return;
    _removeLocally(recruitPostId);
  }

  /// 공고 상세에서 바꾼 찜. 풀면 바로 뺀다(상세에는 되돌리기 안내가 없다).
  /// 다시 찜했거나 상세가 실패로 되돌렸는데 목록에 없으면, 최근 찜 순서는 저장소만 알아 다시 읽는다.
  /// 이 화면에서 찜을 보내는 중인 공고는 그대로 둔다.
  @override
  void applyFavorite(int recruitPostId, {required bool favorite}) {
    if (!ref.mounted || state.pending.contains(recruitPostId)) return;
    if (!favorite) return _removeLocally(recruitPostId);
    if (_find(recruitPostId) == null) {
      _load();
      return;
    }
    state = state.copyWith(items: _replace(state.items, recruitPostId, true));
  }

  /// 공고 상세에서 마감했다. 저장한 공고에는 남고 `마감`으로 보인다 (명세 18).
  @override
  void applyClosed(int recruitPostId) {
    if (!ref.mounted || _find(recruitPostId) == null) return;
    state = state.copyWith(
      items: [
        for (final item in state.items)
          item.recruitPostId == recruitPostId
              ? item.copyWith(closed: true)
              : item,
      ],
    );
  }

  /// 공고 상세에서 지웠다. 목록에서 뺀다 (명세 18: 삭제된 공고는 자동으로 빠진다).
  @override
  void applyDeleted(int recruitPostId) => _removeLocally(recruitPostId);

  void _removeLocally(int recruitPostId) {
    if (!ref.mounted || _find(recruitPostId) == null) return;
    state = state.copyWith(items: _without(state.items, recruitPostId));
    _reloadIfEmptied();
  }

  /// 보이는 카드를 모두 뺐는데 서버에 더 있으면, 빈 화면 대신 처음부터 다시 읽는다.
  void _reloadIfEmptied() {
    if (state.items.isEmpty && state.hasNext) reload();
  }

  /// 되돌리기 안내를 띄웠다.
  void releaseShown() {
    if (state.released == null) return;
    state = state.copyWith(released: () => null);
  }

  /// 실패 안내를 닫았다.
  void dismissFailure() {
    if (state.failure == null) return;
    state = state.copyWith(failure: () => null);
  }

  RecruitPostSummary? _find(int recruitPostId) => state.items
      .where((item) => item.recruitPostId == recruitPostId)
      .firstOrNull;

  /// 먼저 바꿔 보이고 서버에 보낸다. 실패하면 되돌린다.
  Future<void> _send(int recruitPostId, {required bool favorite}) async {
    if (state.pending.contains(recruitPostId)) return;
    state = state.copyWith(
      items: _replace(state.items, recruitPostId, favorite),
      pending: {...state.pending, recruitPostId},
      // 찜을 풀면 응답을 기다리지 않고 바로 되돌리기 안내를 띄운다.
      released: favorite ? null : () => recruitPostId,
    );
    try {
      await ref
          .read(recruitFavoriteRepositoryProvider)
          .setFavorite(recruitPostId, favorite: favorite);
      if (!ref.mounted) return;
      state = state.copyWith(
        pending: {...state.pending}..remove(recruitPostId),
      );
    } catch (error) {
      if (!ref.mounted) return;
      if (kDebugMode) debugPrint('[RecruitFavoriteList] 찜 실패: $error');
      final reason = error is RecruitPostFailure
          ? error.reason
          : RecruitPostFailureReason.failed;
      state = state.copyWith(
        // 지워진 공고는 목록에서 뺀다 (명세: 삭제된 공고는 자동으로 빠진다).
        items: reason == RecruitPostFailureReason.postMissing
            ? _without(state.items, recruitPostId)
            : _replace(state.items, recruitPostId, !favorite),
        pending: {...state.pending}..remove(recruitPostId),
        failure: () => reason,
      );
      _reloadIfEmptied();
    }
  }

  Future<void> _load() async {
    final loadId = ++_loadId;
    try {
      final result = await ref
          .read(recruitFavoriteRepositoryProvider)
          .fetchFavorites(page: 1);
      if (!ref.mounted || loadId != _loadId) return;
      state = state.copyWith(
        status: RecruitFavoriteListStatus.ready,
        items: result.items,
        hasNext: result.hasNext,
        loadingMore: false,
        loadMoreFailed: false,
      );
    } catch (error) {
      if (!ref.mounted || loadId != _loadId) return;
      if (kDebugMode) debugPrint('[RecruitFavoriteList] 목록 실패: $error');
      // 다시 읽기가 실패해도 읽던 다음 페이지 표시는 끈다(그 응답은 버렸다).
      state = state.copyWith(
        status: RecruitFavoriteListStatus.failed,
        loadingMore: false,
      );
    }
  }

  static List<RecruitPostSummary> _without(
    List<RecruitPostSummary> items,
    int recruitPostId,
  ) => [
    for (final item in items)
      if (item.recruitPostId != recruitPostId) item,
  ];

  static List<RecruitPostSummary> _replace(
    List<RecruitPostSummary> items,
    int recruitPostId,
    bool favorite,
  ) => [
    for (final item in items)
      item.recruitPostId == recruitPostId
          ? item.copyWith(favorite: favorite)
          : item,
  ];
}
