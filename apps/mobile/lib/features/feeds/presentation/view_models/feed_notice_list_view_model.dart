import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/feed_post.dart';
import '../providers/feed_providers.dart';

/// 공지사항 전체 목록 상태.
class FeedNoticeListState {
  const FeedNoticeListState({
    this.notices,
    this.loadFailed = false,
    this.hasNext = false,
    this.loadingMore = false,
    this.loadMoreFailed = false,
  });

  /// 최신순. 처음 읽기 전에는 null.
  final List<FeedPost>? notices;
  final bool loadFailed;
  final bool hasNext;
  final bool loadingMore;

  /// 다음 페이지를 읽지 못했다. 목록 끝에 `더 불러오기`가 보인다.
  final bool loadMoreFailed;

  FeedNoticeListState copyWith({
    List<FeedPost>? notices,
    bool? loadFailed,
    bool? hasNext,
    bool? loadingMore,
    bool? loadMoreFailed,
  }) => FeedNoticeListState(
    notices: notices ?? this.notices,
    loadFailed: loadFailed ?? this.loadFailed,
    hasNext: hasNext ?? this.hasNext,
    loadingMore: loadingMore ?? this.loadingMore,
    loadMoreFailed: loadMoreFailed ?? this.loadMoreFailed,
  );
}

/// 공연 ID별 공지사항 전체 (칩과 상관없이 전체 공지). 글을 쓰거나 고치거나 지우면 처음부터 다시 읽는다.
final feedNoticeListProvider = NotifierProvider.autoDispose
    .family<FeedNoticeListViewModel, FeedNoticeListState, int>(
      FeedNoticeListViewModel.new,
      dependencies: [feedRepositoryProvider],
    );

class FeedNoticeListViewModel extends Notifier<FeedNoticeListState> {
  FeedNoticeListViewModel(this.concertId);

  final int concertId;

  static const pageSize = 20;

  int _loadId = 0;
  int _page = 0;

  @override
  FeedNoticeListState build() {
    final subscription = ref
        .watch(feedRepositoryProvider)
        .changes
        .where((change) => change.concertId == concertId)
        .listen((_) => reload());
    ref.onDispose(subscription.cancel);
    Future.microtask(reload);
    return const FeedNoticeListState();
  }

  /// 처음부터 다시 읽는다. 실패하면 이전 공지를 남기고 [FeedNoticeListState.loadFailed]를 켠다.
  Future<void> reload() async {
    final loadId = ++_loadId;
    try {
      final page = await _fetch(1);
      if (!ref.mounted || loadId != _loadId) return;
      _page = 1;
      state = FeedNoticeListState(notices: page.items, hasNext: page.hasNext);
    } catch (error) {
      if (!ref.mounted || loadId != _loadId) return;
      if (kDebugMode) debugPrint('[FeedNoticeList] 읽기 실패: $error');
      state = state.copyWith(loadFailed: true, loadingMore: false);
    }
  }

  /// 목록 끝에 닿았다. 실패한 뒤에는 [retryLoadMore]를 기다린다.
  Future<void> loadMore() async {
    if (state.loadMoreFailed) return;
    await _loadMore();
  }

  Future<void> retryLoadMore() => _loadMore();

  Future<void> _loadMore() async {
    final current = state;
    if (current.notices == null || !current.hasNext || current.loadingMore) {
      return;
    }
    final loadId = _loadId;
    state = current.copyWith(loadingMore: true, loadMoreFailed: false);
    try {
      final page = await _fetch(_page + 1);
      if (!ref.mounted || loadId != _loadId) return;
      _page++;
      final known = {for (final notice in state.notices!) notice.feedId};
      state = state.copyWith(
        notices: [
          ...state.notices!,
          for (final notice in page.items)
            if (!known.contains(notice.feedId)) notice,
        ],
        hasNext: page.hasNext,
        loadingMore: false,
      );
    } catch (error) {
      if (!ref.mounted || loadId != _loadId) return;
      if (kDebugMode) debugPrint('[FeedNoticeList] 다음 페이지 실패: $error');
      state = state.copyWith(loadingMore: false, loadMoreFailed: true);
    }
  }

  Future<FeedPage<FeedPost>> _fetch(int page) => ref
      .read(feedRepositoryProvider)
      .fetchNotices(
        concertId,
        scope: FeedScope.all,
        page: page,
        size: pageSize,
      );
}
