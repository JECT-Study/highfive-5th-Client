import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/recruit_band_summary.dart';
import '../../models/recruit_post_filter.dart';
import '../providers/recruit_post_providers.dart';
import 'recruit_post_list_view_model.dart';

/// `팀` 탭 상태. 읽는 상태는 공고 목록과 같은 [RecruitPostListStatus]를 쓴다.
class RecruitBandListState {
  const RecruitBandListState({
    required this.filter,
    this.status = RecruitPostListStatus.loading,
    this.items = const [],
    this.totalCount = 0,
    this.page = 0,
    this.hasNext = false,
    this.loadingMore = false,
    this.loadMoreFailed = false,
  });

  /// 공고 탭과 같은 조건. 검색어는 밴드 이름에서 찾는다.
  final RecruitPostFilter filter;
  final RecruitPostListStatus status;
  final List<RecruitBandSummary> items;

  /// 조건에 맞는 팀 전체 수 (`팀 8`).
  final int totalCount;
  final int page;
  final bool hasNext;
  final bool loadingMore;
  final bool loadMoreFailed;

  RecruitBandListState copyWith({
    RecruitPostListStatus? status,
    List<RecruitBandSummary>? items,
    int? totalCount,
    int? page,
    bool? hasNext,
    bool? loadingMore,
    bool? loadMoreFailed,
  }) => RecruitBandListState(
    filter: filter,
    status: status ?? this.status,
    items: items ?? this.items,
    totalCount: totalCount ?? this.totalCount,
    page: page ?? this.page,
    hasNext: hasNext ?? this.hasNext,
    loadingMore: loadingMore ?? this.loadingMore,
    loadMoreFailed: loadMoreFailed ?? this.loadMoreFailed,
  );
}

/// 팀 모집 탭·검색 화면의 `팀` 목록. 조건은 공고 목록 ViewModel의 것을 그대로 따라가고,
/// 조건이 바뀌면 처음부터 다시 읽는다. 화면을 떠나면 버리고 늦은 응답은 반영하지 않는다.
final recruitBandListProvider = NotifierProvider.autoDispose
    .family<
      RecruitBandListViewModel,
      RecruitBandListState,
      RecruitPostListMode
    >(
      RecruitBandListViewModel.new,
      dependencies: [
        recruitPostListRepositoryProvider,
        recruitPostListProvider,
      ],
    );

class RecruitBandListViewModel extends Notifier<RecruitBandListState> {
  RecruitBandListViewModel(this.mode);

  final RecruitPostListMode mode;

  /// 첫 페이지 요청 번호. 조건이 바뀌거나 다시 읽으면 올라가고, 이전 번호의 응답은 버린다.
  int _request = 0;

  @override
  RecruitBandListState build() {
    final filter = ref.watch(
      recruitPostListProvider(mode).select((state) => state.filter),
    );
    _request++;
    // 검색 화면에서 검색어를 넣기 전에는 읽지 않는다.
    if (mode == RecruitPostListMode.search && filter.keyword.isEmpty) {
      return RecruitBandListState(
        filter: filter,
        status: RecruitPostListStatus.idle,
      );
    }
    Future.microtask(refresh);
    return RecruitBandListState(filter: filter);
  }

  /// `다시 시도하기`·당겨서 새로고침. 지금 조건으로 첫 페이지부터 다시 읽는다.
  Future<void> refresh() async {
    if (!ref.mounted || state.status == RecruitPostListStatus.idle) return;
    final request = ++_request;
    final filter = state.filter;
    state = RecruitBandListState(filter: filter);
    try {
      final result = await ref
          .read(recruitPostListRepositoryProvider)
          .fetchBandPage(filter, page: 1);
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
      if (kDebugMode) debugPrint('[RecruitBandList] 목록 실패: $error');
      state = state.copyWith(status: RecruitPostListStatus.failed);
    }
  }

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
          .fetchBandPage(current.filter, page: page);
      if (!ref.mounted || request != _request) return;
      final known = {for (final band in state.items) band.bandId};
      state = state.copyWith(
        items: [
          ...state.items,
          for (final band in result.items)
            if (!known.contains(band.bandId)) band,
        ],
        totalCount: result.totalCount,
        page: page,
        hasNext: result.hasNext,
        loadingMore: false,
      );
    } catch (error) {
      if (!ref.mounted || request != _request) return;
      if (kDebugMode) debugPrint('[RecruitBandList] 다음 페이지 실패: $error');
      state = state.copyWith(loadingMore: false, loadMoreFailed: true);
    }
  }
}
