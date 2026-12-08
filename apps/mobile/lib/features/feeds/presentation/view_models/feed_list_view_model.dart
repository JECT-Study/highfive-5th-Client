import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/feed_repository.dart';
import '../../models/feed_failure.dart';
import '../../models/feed_post.dart';
import '../providers/feed_providers.dart';

/// 공연 피드 탭 상태.
class FeedListState {
  const FeedListState({
    this.posts,
    this.loadFailed = false,
    this.notices = const [],
    this.hasMoreNotices = false,
    this.hasNext = false,
    this.loadingMore = false,
    this.loadMoreFailed = false,
    this.scope = FeedScope.all,
    this.sort = FeedSort.latest,
    this.busyIds = const {},
    this.failure,
  });

  /// 공지를 뺀 글 ([sort] 순서). 처음 읽기 전과 칩·정렬을 바꾼 직후에는 null.
  final List<FeedPost>? posts;
  final bool loadFailed;

  /// 위 공지사항 (최신 [FeedListViewModel.noticePreviewSize]개). 읽지 못하면 비어 있다.
  final List<FeedPost> notices;

  /// 공지가 더 있다. 공지사항 더보기를 보인다.
  final bool hasMoreNotices;

  /// 서버에 다음 페이지가 있다. 목록 끝에 닿으면 [FeedListViewModel.loadMore]가 읽는다.
  final bool hasNext;
  final bool loadingMore;

  /// 다음 페이지를 읽지 못했다. 목록 끝에 `더 불러오기`가 보인다.
  final bool loadMoreFailed;

  /// 위 칩 (전체·우리 팀).
  final FeedScope scope;

  /// 아래 카드 정렬. 공지사항은 늘 최신순이다.
  final FeedSort sort;

  /// 하트·공지·삭제 요청 중인 글. 같은 글에 요청을 겹쳐 보내지 않는다.
  final Set<int> busyIds;

  /// 마지막 하트·공지·삭제 요청이 실패한 이유. 화면이 안내한 뒤 [FeedListViewModel.acknowledge]를 부른다.
  final FeedFailureReason? failure;

  FeedListState copyWith({
    List<FeedPost>? Function()? posts,
    bool? loadFailed,
    List<FeedPost>? notices,
    bool? hasMoreNotices,
    bool? hasNext,
    bool? loadingMore,
    bool? loadMoreFailed,
    FeedScope? scope,
    FeedSort? sort,
    Set<int>? busyIds,
    FeedFailureReason? Function()? failure,
  }) => FeedListState(
    posts: posts == null ? this.posts : posts(),
    loadFailed: loadFailed ?? this.loadFailed,
    notices: notices ?? this.notices,
    hasMoreNotices: hasMoreNotices ?? this.hasMoreNotices,
    hasNext: hasNext ?? this.hasNext,
    loadingMore: loadingMore ?? this.loadingMore,
    loadMoreFailed: loadMoreFailed ?? this.loadMoreFailed,
    scope: scope ?? this.scope,
    sort: sort ?? this.sort,
    busyIds: busyIds ?? this.busyIds,
    failure: failure == null ? this.failure : failure(),
  );
}

/// 공연 ID별 피드 탭. 저장소가 알리는 변경(글쓰기·수정·삭제·댓글)을 듣고 맞춘다.
/// 공연 페이지를 닫거나 로그아웃하면 버리고, 그 뒤에 도착한 응답은 반영하지 않는다.
final feedListProvider = NotifierProvider.autoDispose
    .family<FeedListViewModel, FeedListState, int>(
      FeedListViewModel.new,
      dependencies: [feedRepositoryProvider],
    );

class FeedListViewModel extends Notifier<FeedListState> {
  FeedListViewModel(this.concertId);

  final int concertId;

  /// 피드 탭 위 공지사항에 보일 공지 수 (Swagger: 상단 영역은 size=2).
  static const noticePreviewSize = 2;

  /// 처음 페이지 요청 번호. 칩·정렬을 바꾼 뒤 늦게 온 이전 응답(다음 페이지 포함)이 새 목록을 덮지 않게 한다.
  int _loadId = 0;

  /// 지금까지 읽은 페이지 수.
  int _page = 0;

  @override
  FeedListState build() {
    final repository = ref.watch(feedRepositoryProvider);
    final subscription = repository.changes
        .where((change) => change.concertId == concertId)
        .listen(_apply);
    ref.onDispose(subscription.cancel);
    Future.microtask(reload);
    return const FeedListState();
  }

  /// 처음부터 다시 읽는다. 실패하면 이전 글을 남기고 [FeedListState.loadFailed]를 켠다.
  Future<void> reload() async {
    final loadId = ++_loadId;
    final repository = ref.read(feedRepositoryProvider);
    final scope = state.scope;
    final sort = state.sort;
    unawaited(_loadNotices(loadId, scope));
    try {
      final page = await repository.fetchFeed(
        concertId,
        scope: scope,
        sort: sort,
        page: 1,
      );
      if (!ref.mounted || loadId != _loadId) return;
      _page = 1;
      state = state.copyWith(
        posts: () => page.items,
        hasNext: page.hasNext,
        loadFailed: false,
        loadingMore: false,
        loadMoreFailed: false,
      );
    } catch (error) {
      if (!ref.mounted || loadId != _loadId) return;
      if (kDebugMode) debugPrint('[FeedList] 읽기 실패: $error');
      state = state.copyWith(loadFailed: true, loadingMore: false);
    }
  }

  /// 공지는 글 목록과 따로 읽는다. 실패하면 공지사항만 숨긴다.
  Future<void> _loadNotices(int loadId, FeedScope scope) async {
    try {
      final page = await ref
          .read(feedRepositoryProvider)
          .fetchNotices(
            concertId,
            scope: scope,
            page: 1,
            size: noticePreviewSize,
          );
      if (!ref.mounted || loadId != _loadId) return;
      state = state.copyWith(notices: page.items, hasMoreNotices: page.hasNext);
    } catch (error) {
      if (!ref.mounted || loadId != _loadId) return;
      if (kDebugMode) debugPrint('[FeedList] 공지 읽기 실패: $error');
      state = state.copyWith(notices: const [], hasMoreNotices: false);
    }
  }

  /// 목록 끝에 닿았다. 읽는 중이거나 더 없으면 무시한다.
  /// 실패한 뒤에는 스크롤마다 다시 보내지 않고 [retryLoadMore](`더 불러오기`)를 기다린다.
  Future<void> loadMore() async {
    if (state.loadMoreFailed) return;
    await _loadMore();
  }

  /// `더 불러오기`: 읽지 못한 다음 페이지를 다시 읽는다.
  Future<void> retryLoadMore() => _loadMore();

  Future<void> _loadMore() async {
    final current = state;
    if (current.posts == null || !current.hasNext || current.loadingMore) {
      return;
    }
    final loadId = _loadId;
    state = current.copyWith(loadingMore: true, loadMoreFailed: false);
    try {
      final page = await ref
          .read(feedRepositoryProvider)
          .fetchFeed(
            concertId,
            scope: current.scope,
            sort: current.sort,
            page: _page + 1,
          );
      if (!ref.mounted || loadId != _loadId) return;
      _page++;
      // 그 사이 새 글이 생기면 페이지가 밀려 같은 글이 다시 올 수 있다.
      final known = {for (final post in state.posts!) post.feedId};
      state = state.copyWith(
        posts: () => [
          ...state.posts!,
          for (final post in page.items)
            if (!known.contains(post.feedId)) post,
        ],
        hasNext: page.hasNext,
        loadingMore: false,
      );
    } catch (error) {
      if (!ref.mounted || loadId != _loadId) return;
      if (kDebugMode) debugPrint('[FeedList] 다음 페이지 실패: $error');
      state = state.copyWith(loadingMore: false, loadMoreFailed: true);
    }
  }

  /// 칩을 바꾸면 그 칩의 글과 공지를 처음부터 읽는다.
  void selectScope(FeedScope scope) {
    if (state.scope == scope) return;
    state = state.copyWith(
      scope: scope,
      posts: () => null,
      loadFailed: false,
      notices: const [],
      hasMoreNotices: false,
    );
    reload();
  }

  /// 정렬을 바꾸면 글을 처음부터 읽는다. 공지는 늘 최신순이다.
  void selectSort(FeedSort sort) {
    if (state.sort == sort) return;
    state = state.copyWith(sort: sort, posts: () => null, loadFailed: false);
    reload();
  }

  /// 하트를 누르거나 취소한다. 응답 전에 바로 바꿔 보이고, 실패하면 되돌린다.
  Future<void> toggleReaction(FeedPost post) async {
    if (state.busyIds.contains(post.feedId)) return;
    final reacted = !post.reacted;
    _replace(
      post.feedId,
      (item) => item.copyWith(
        reacted: reacted,
        reactionCount: item.reactionCount + (reacted ? 1 : -1),
      ),
    );
    await _run(
      post,
      () async {
        final count = await ref
            .read(feedRepositoryProvider)
            .setReaction(post, reacted: reacted);
        if (ref.mounted) {
          _replace(
            post.feedId,
            (item) => item.copyWith(reacted: reacted, reactionCount: count),
          );
        }
      },
      onFailure: () => _replace(
        post.feedId,
        (item) => item.copyWith(
          reacted: post.reacted,
          reactionCount: post.reactionCount,
        ),
      ),
    );
  }

  /// 공지로 올리거나 내린다. 공연 대표자만 부른다 (서버가 최종 판단).
  Future<void> setNotice(FeedPost post, {required bool notice}) => _run(
    post,
    () => ref.read(feedRepositoryProvider).setNotice(post, notice: notice),
  );

  /// 내 글을 지운다. 화면이 먼저 확인을 받는다.
  Future<void> delete(FeedPost post) =>
      _run(post, () => ref.read(feedRepositoryProvider).delete(post));

  /// 실패 안내를 닫았다.
  void acknowledge() {
    if (state.failure == null) return;
    state = state.copyWith(failure: () => null);
  }

  /// 다른 화면(글쓰기·상세)의 쓰기를 반영한다.
  void _apply(FeedChange change) {
    if (!ref.mounted) return;
    switch (change) {
      case FeedPostsChanged():
        reload();
      case FeedCommentsChanged(:final feedId, :final delta):
        _replace(feedId, (item) {
          final count = item.commentCount + delta;
          return item.copyWith(commentCount: count < 0 ? 0 : count);
        });
    }
  }

  Future<void> _run(
    FeedPost post,
    Future<void> Function() send, {
    VoidCallback? onFailure,
  }) async {
    if (state.busyIds.contains(post.feedId)) return;
    final operation = ref;
    state = state.copyWith(busyIds: {...state.busyIds, post.feedId});
    try {
      await send();
    } on FeedFailure catch (failure) {
      if (!operation.mounted) return;
      if (kDebugMode) debugPrint('[FeedList] 요청 실패: $failure');
      onFailure?.call();
      state = state.copyWith(failure: () => failure.reason);
      // 이미 지워진 글은 목록에서도 뺀다.
      if (failure.reason == FeedFailureReason.postMissing) _remove(post.feedId);
    } catch (error) {
      if (!operation.mounted) return;
      if (kDebugMode) debugPrint('[FeedList] 요청 실패: $error');
      onFailure?.call();
      state = state.copyWith(failure: () => FeedFailureReason.failed);
    } finally {
      if (operation.mounted) {
        state = state.copyWith(
          busyIds: {...state.busyIds}..remove(post.feedId),
        );
      }
    }
  }

  void _replace(int feedId, FeedPost Function(FeedPost post) change) {
    final posts = state.posts;
    if (posts == null) return;
    state = state.copyWith(
      posts: () => [
        for (final item in posts) item.feedId == feedId ? change(item) : item,
      ],
    );
  }

  void _remove(int feedId) {
    state = state.copyWith(
      posts: () => [
        for (final item in state.posts ?? const <FeedPost>[])
          if (item.feedId != feedId) item,
      ],
      notices: [
        for (final item in state.notices)
          if (item.feedId != feedId) item,
      ],
    );
  }
}
