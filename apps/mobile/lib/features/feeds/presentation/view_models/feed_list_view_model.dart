import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/feed_failure.dart';
import '../../models/feed_post.dart';
import '../providers/feed_providers.dart';

/// 공연 피드 탭 상태.
class FeedListState {
  const FeedListState({
    this.posts,
    this.loadFailed = false,
    this.scope = FeedScope.all,
    this.sort = FeedSort.latest,
    this.busyIds = const {},
    this.failure,
  });

  /// 읽은 글 (최신 순). 처음 읽기 전에는 null.
  final List<FeedPost>? posts;
  final bool loadFailed;

  /// 위 칩 (전체·우리 팀).
  final FeedScope scope;

  /// 아래 카드 정렬. 공지사항은 늘 최신순이다.
  final FeedSort sort;

  /// 하트·공지·삭제 요청 중인 글. 같은 글에 요청을 겹쳐 보내지 않는다.
  final Set<int> busyIds;

  /// 마지막 하트·공지·삭제 요청이 실패한 이유. 화면이 안내한 뒤 [FeedListViewModel.acknowledge]를 부른다.
  final FeedFailureReason? failure;

  /// 칩에 맞는 공지 (피드 위 공지사항).
  List<FeedPost> get notices => [
    for (final post in posts ?? const <FeedPost>[])
      if (post.isNotice && post.matches(scope)) post,
  ];

  /// 칩에 맞는 일반 글을 [sort] 순서로. 공지는 위 공지사항에만 보인다.
  List<FeedPost> get feed {
    final items = [
      for (final post in posts ?? const <FeedPost>[])
        if (!post.isNotice && post.matches(scope)) post,
    ];
    return switch (sort) {
      FeedSort.latest =>
        items..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
      FeedSort.oldest =>
        items..sort((a, b) => a.createdAt.compareTo(b.createdAt)),
    };
  }

  FeedListState copyWith({
    List<FeedPost>? posts,
    bool? loadFailed,
    FeedScope? scope,
    FeedSort? sort,
    Set<int>? busyIds,
    FeedFailureReason? Function()? failure,
  }) => FeedListState(
    posts: posts ?? this.posts,
    loadFailed: loadFailed ?? this.loadFailed,
    scope: scope ?? this.scope,
    sort: sort ?? this.sort,
    busyIds: busyIds ?? this.busyIds,
    failure: failure == null ? this.failure : failure(),
  );
}

/// 공연 ID별 피드 탭. 저장소가 알리는 변경(글쓰기·수정·삭제)을 듣고 다시 읽는다.
/// 공연 페이지를 닫거나 로그아웃하면 버리고, 그 뒤에 도착한 응답은 반영하지 않는다.
final feedListProvider = NotifierProvider.autoDispose
    .family<FeedListViewModel, FeedListState, int>(
      FeedListViewModel.new,
      dependencies: [feedRepositoryProvider],
    );

class FeedListViewModel extends Notifier<FeedListState> {
  FeedListViewModel(this.concertId);

  final int concertId;

  @override
  FeedListState build() {
    final repository = ref.watch(feedRepositoryProvider);
    final subscription = repository.changes
        .where((id) => id == concertId)
        .listen((_) => reload());
    ref.onDispose(subscription.cancel);
    Future.microtask(reload);
    return const FeedListState();
  }

  /// 글을 다시 읽는다. 실패하면 이전 글을 남기고 [FeedListState.loadFailed]를 켠다.
  Future<void> reload() async {
    final operation = ref;
    try {
      final posts = await ref.read(feedRepositoryProvider).fetchFeed(concertId);
      if (!operation.mounted) return;
      state = state.copyWith(posts: posts, loadFailed: false);
    } catch (error) {
      if (!operation.mounted) return;
      if (kDebugMode) debugPrint('[FeedList] 읽기 실패: $error');
      state = state.copyWith(loadFailed: true);
    }
  }

  void selectScope(FeedScope scope) {
    if (state.scope == scope) return;
    state = state.copyWith(scope: scope);
  }

  void selectSort(FeedSort sort) {
    if (state.sort == sort) return;
    state = state.copyWith(sort: sort);
  }

  /// 하트를 누르거나 취소한다. 응답 전에 바로 바꿔 보이고, 실패하면 되돌린다.
  Future<void> toggleReaction(FeedPost post) async {
    if (state.busyIds.contains(post.feedId)) return;
    final reacted = !post.reacted;
    _replace(
      post.copyWith(
        reacted: reacted,
        reactionCount: post.reactionCount + (reacted ? 1 : -1),
      ),
    );
    await _run(post, () async {
      final updated = await ref
          .read(feedRepositoryProvider)
          .setReaction(post, reacted: reacted);
      if (ref.mounted) _replace(updated);
    }, onFailure: () => _replace(post));
  }

  /// 공지로 올리거나 내린다. 공연 대표자만 부른다 (서버가 최종 판단).
  Future<void> setNotice(FeedPost post, {required bool notice}) =>
      _run(post, () async {
        await ref
            .read(feedRepositoryProvider)
            .update(
              post,
              post.toDraft().copyWith(isNotice: notice),
              bands: post.bands,
            );
      });

  /// 내 글을 지운다. 화면이 먼저 확인을 받는다.
  Future<void> delete(FeedPost post) =>
      _run(post, () => ref.read(feedRepositoryProvider).delete(post));

  /// 실패 안내를 닫았다.
  void acknowledge() {
    if (state.failure == null) return;
    state = state.copyWith(failure: () => null);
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
      if (failure.reason == FeedFailureReason.postMissing) {
        state = state.copyWith(
          posts: [
            for (final item in state.posts ?? const <FeedPost>[])
              if (item.feedId != post.feedId) item,
          ],
        );
      }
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

  void _replace(FeedPost post) {
    final posts = state.posts;
    if (posts == null) return;
    state = state.copyWith(
      posts: [
        for (final item in posts) item.feedId == post.feedId ? post : item,
      ],
    );
  }
}
