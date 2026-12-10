import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/recruit_post_failure.dart';
import '../../models/recruit_post_filter.dart';
import '../../models/recruit_post_summary.dart';
import '../providers/recruit_post_providers.dart';

/// 첫 페이지를 읽는 상태. 화면은 이것으로 로딩·오류·빈 상태·목록을 고른다.
enum RecruitPostListStatus {
  /// 아직 찾지 않았다. 검색 화면에서 검색어를 넣기 전.
  idle,

  /// 첫 페이지를 읽는 중.
  loading,

  /// 첫 페이지를 읽었다. [RecruitPostListState.items]가 비면 빈 상태.
  ready,

  /// 첫 페이지를 읽지 못했다. `공고를 불러오지 못했어요` + 다시 시도하기.
  failed,
}

/// 공고 목록 화면 상태.
class RecruitPostListState {
  const RecruitPostListState({
    this.filter = const RecruitPostFilter(),
    this.status = RecruitPostListStatus.loading,
    this.items = const [],
    this.totalCount = 0,
    this.page = 0,
    this.hasNext = false,
    this.loadingMore = false,
    this.loadMoreFailed = false,
    this.favoritePending = const {},
    this.favoriteFailure,
  });

  /// 지금 조건. 칩·검색창이 이 값을 보인다.
  final RecruitPostFilter filter;
  final RecruitPostListStatus status;

  /// 지금까지 읽은 공고(페이지를 이어 붙인다).
  final List<RecruitPostSummary> items;

  /// 조건에 맞는 공고 전체 수 (`공고 12`).
  final int totalCount;

  /// 마지막으로 읽은 페이지(1부터). 0이면 아직 없음.
  final int page;
  final bool hasNext;

  /// 다음 페이지를 읽는 중. 목록 끝에 로딩을 보이고 다시 부르지 않는다.
  final bool loadingMore;

  /// 다음 페이지를 읽지 못했다. 목록 끝에 다시 시도 버튼을 보인다.
  final bool loadMoreFailed;

  /// 찜 요청이 가는 중인 공고 ID. 그동안 같은 카드의 찜 버튼은 눌리지 않는다.
  final Set<int> favoritePending;

  /// 찜을 바꾸지 못했다. 화면이 안내를 한 번 띄우고 [RecruitPostListViewModel.dismissFavoriteFailure]를 부른다.
  final RecruitPostFailureReason? favoriteFailure;

  RecruitPostListState copyWith({
    RecruitPostFilter? filter,
    RecruitPostListStatus? status,
    List<RecruitPostSummary>? items,
    int? totalCount,
    int? page,
    bool? hasNext,
    bool? loadingMore,
    bool? loadMoreFailed,
    Set<int>? favoritePending,
    RecruitPostFailureReason? Function()? favoriteFailure,
  }) => RecruitPostListState(
    filter: filter ?? this.filter,
    status: status ?? this.status,
    items: items ?? this.items,
    totalCount: totalCount ?? this.totalCount,
    page: page ?? this.page,
    hasNext: hasNext ?? this.hasNext,
    loadingMore: loadingMore ?? this.loadingMore,
    loadMoreFailed: loadMoreFailed ?? this.loadMoreFailed,
    favoritePending: favoritePending ?? this.favoritePending,
    favoriteFailure: favoriteFailure != null
        ? favoriteFailure()
        : this.favoriteFailure,
  );
}

/// 공고 상세에서 바꾼 찜·마감·삭제를 뒤에 열린 공고 목록(팀 모집 탭·검색·저장한 공고)에 옮긴다.
/// 서버에는 보내지 않는다. 목록이 이미 사라졌으면(계정 전환 등) 아무것도 하지 않는다.
abstract interface class RecruitPostChangeTarget {
  void applyFavorite(int recruitPostId, {required bool favorite});
  void applyClosed(int recruitPostId);
  void applyDeleted(int recruitPostId);
}

/// 어느 화면의 목록인가. 같은 ViewModel을 두 화면이 따로 쓴다.
enum RecruitPostListMode {
  /// 팀 모집 탭. 들어오자마자 최신 공고를 읽는다.
  browse,

  /// 검색 화면. 검색어를 넣기 전에는 읽지 않는다(최근 검색어를 보인다).
  search,
}

/// 팀 모집 탭·검색 화면의 공고 목록. 화면을 떠나면(로그아웃 포함) 버리고 늦은 응답은 반영하지 않는다.
final recruitPostListProvider = NotifierProvider.autoDispose
    .family<
      RecruitPostListViewModel,
      RecruitPostListState,
      RecruitPostListMode
    >(
      RecruitPostListViewModel.new,
      dependencies: [recruitPostListRepositoryProvider],
    );

/// 공고 목록 읽기·다음 페이지·조건 바꾸기·찜.
class RecruitPostListViewModel extends Notifier<RecruitPostListState>
    implements RecruitPostChangeTarget {
  RecruitPostListViewModel(this.mode);

  final RecruitPostListMode mode;

  /// 첫 페이지 요청 번호. 조건이 바뀌면 올라가고, 이전 번호의 응답은 버린다.
  int _request = 0;

  @override
  RecruitPostListState build() {
    if (mode == RecruitPostListMode.search) {
      return const RecruitPostListState(status: RecruitPostListStatus.idle);
    }
    Future.microtask(() => _loadFirst(state.filter));
    return const RecruitPostListState();
  }

  /// 필터 시트의 `공고 N개 보기`. 같은 조건이면 다시 읽지 않는다.
  void applyFilter(RecruitPostFilter filter) {
    if (filter == state.filter &&
        state.status != RecruitPostListStatus.failed) {
      return;
    }
    _loadFirst(filter);
  }

  /// 필터 시트·빈 상태의 `필터 초기화`. 검색어는 남긴다.
  void clearFilters() => applyFilter(state.filter.clearFilters());

  /// 검색창에서 검색어를 넣었다. 빈 검색어는 검색 전 상태로 돌아간다.
  void search(String keyword) {
    final trimmed = keyword.trim();
    final filter = state.filter.copyWith(keyword: trimmed);
    if (trimmed.isEmpty && mode == RecruitPostListMode.search) {
      _request++;
      state = RecruitPostListState(
        filter: filter,
        status: RecruitPostListStatus.idle,
      );
      return;
    }
    applyFilter(filter);
  }

  /// `다시 시도하기`·당겨서 새로고침. 지금 조건으로 첫 페이지부터 다시 읽는다.
  Future<void> refresh() => _loadFirst(state.filter);

  /// 목록 끝에 닿았다. 읽는 중이거나 더 없으면 무시한다.
  Future<void> loadMore() async {
    final current = state;
    if (current.status != RecruitPostListStatus.ready ||
        !current.hasNext ||
        current.loadingMore) {
      return;
    }
    final request = _request;
    final page = current.page + 1;
    state = current.copyWith(loadingMore: true, loadMoreFailed: false);
    try {
      final result = await ref
          .read(recruitPostListRepositoryProvider)
          .fetchPage(current.filter, page: page);
      if (!ref.mounted || request != _request) return;
      // 페이지 사이에 새 공고가 올라오면 같은 공고가 다시 올 수 있어 이미 있는 것은 뺀다.
      final known = {for (final post in state.items) post.recruitPostId};
      state = state.copyWith(
        items: [
          ...state.items,
          for (final post in result.items)
            if (!known.contains(post.recruitPostId)) post,
        ],
        totalCount: result.totalCount,
        page: page,
        hasNext: result.hasNext,
        loadingMore: false,
      );
    } catch (error) {
      if (!ref.mounted || request != _request) return;
      if (kDebugMode) debugPrint('[RecruitPostList] 다음 페이지 실패: $error');
      state = state.copyWith(loadingMore: false, loadMoreFailed: true);
    }
  }

  /// 찜을 켜고 끈다. 먼저 바꿔 보이고, 실패하면 되돌린다. 같은 공고는 응답이 올 때까지 다시 누를 수 없다.
  Future<void> toggleFavorite(int recruitPostId) async {
    if (state.favoritePending.contains(recruitPostId)) return;
    final post = state.items
        .where((item) => item.recruitPostId == recruitPostId)
        .firstOrNull;
    if (post == null) return;
    final favorite = !post.favorite;
    final request = _request;
    state = state.copyWith(
      items: _replaceFavorite(state.items, recruitPostId, favorite),
      favoritePending: {...state.favoritePending, recruitPostId},
    );
    try {
      await ref
          .read(recruitPostListRepositoryProvider)
          .setFavorite(recruitPostId, favorite: favorite);
      if (!ref.mounted) return;
      state = state.copyWith(
        favoritePending: {...state.favoritePending}..remove(recruitPostId),
      );
    } catch (error) {
      if (!ref.mounted) return;
      if (kDebugMode) debugPrint('[RecruitPostList] 찜 실패: $error');
      final reason = error is RecruitPostFailure
          ? error.reason
          : RecruitPostFailureReason.failed;
      // 그사이 목록을 다시 읽었으면 새 값이 서버 값이라 되돌리지 않는다.
      final items = request != _request
          ? state.items
          : reason == RecruitPostFailureReason.postMissing
          ? [
              for (final item in state.items)
                if (item.recruitPostId != recruitPostId) item,
            ]
          : _replaceFavorite(state.items, recruitPostId, !favorite);
      state = state.copyWith(
        items: items,
        totalCount:
            request == _request &&
                reason == RecruitPostFailureReason.postMissing
            ? state.totalCount - 1
            : null,
        favoritePending: {...state.favoritePending}..remove(recruitPostId),
        favoriteFailure: () => reason,
      );
    }
  }

  /// 다른 화면(공고 상세)에서 바꾼 찜을 카드에 옮긴다. 서버에는 보내지 않는다.
  /// 상세가 누른 순간과 실패해 되돌릴 때 부른다.
  /// 목록에 없거나 이 화면에서 찜을 보내는 중인 공고는 그대로 둔다.
  @override
  void applyFavorite(int recruitPostId, {required bool favorite}) {
    // 계정이 바뀌는 등으로 이 목록이 이미 사라졌으면 아무것도 하지 않는다.
    if (!ref.mounted) return;
    if (state.favoritePending.contains(recruitPostId)) return;
    if (!state.items.any((item) => item.recruitPostId == recruitPostId)) {
      return;
    }
    state = state.copyWith(
      items: _replaceFavorite(state.items, recruitPostId, favorite),
    );
  }

  /// 다른 화면(공고 상세)에서 지운 공고를 목록에서 뺀다. 조건·검색어·스크롤은 그대로 둔다.
  @override
  void applyDeleted(int recruitPostId) => _removeLocally(recruitPostId);

  /// 다른 화면(공고 상세)에서 마감한 공고를 옮긴다. 마감 숨기기 조건이면 빼고, 아니면 `마감`으로 바꾼다.
  @override
  void applyClosed(int recruitPostId) {
    if (!ref.mounted) return;
    if (state.filter.hideClosed) return _removeLocally(recruitPostId);
    if (!state.items.any((item) => item.recruitPostId == recruitPostId)) {
      return;
    }
    state = state.copyWith(
      items: [
        for (final item in state.items)
          item.recruitPostId == recruitPostId
              ? item.copyWith(closed: true)
              : item,
      ],
    );
  }

  void _removeLocally(int recruitPostId) {
    if (!ref.mounted) return;
    final items = [
      for (final item in state.items)
        if (item.recruitPostId != recruitPostId) item,
    ];
    if (items.length == state.items.length) return;
    state = state.copyWith(items: items, totalCount: state.totalCount - 1);
  }

  /// 찜 실패 안내를 닫았다.
  void dismissFavoriteFailure() {
    if (state.favoriteFailure == null) return;
    state = state.copyWith(favoriteFailure: () => null);
  }

  Future<void> _loadFirst(RecruitPostFilter filter) async {
    final request = ++_request;
    state = RecruitPostListState(
      filter: filter,
      status: RecruitPostListStatus.loading,
      // 다시 읽는 동안 찜 요청 표시는 남겨 두 번 누르지 않게 한다.
      favoritePending: state.favoritePending,
    );
    try {
      final result = await ref
          .read(recruitPostListRepositoryProvider)
          .fetchPage(filter, page: 1);
      if (!ref.mounted || request != _request) return;
      state = state.copyWith(
        status: RecruitPostListStatus.ready,
        items: result.items,
        totalCount: result.totalCount,
        page: 1,
        hasNext: result.hasNext,
      );
    } catch (error) {
      if (!ref.mounted || request != _request) return;
      if (kDebugMode) debugPrint('[RecruitPostList] 목록 실패: $error');
      state = state.copyWith(status: RecruitPostListStatus.failed);
    }
  }

  static List<RecruitPostSummary> _replaceFavorite(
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
