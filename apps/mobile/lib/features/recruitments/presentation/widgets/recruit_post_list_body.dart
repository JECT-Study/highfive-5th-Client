import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/list/show_list_item.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/recruit_post_failure.dart';
import '../../models/recruit_post_summary.dart';
import '../providers/recruit_post_providers.dart';
import '../view_models/recruit_post_list_view_model.dart';
import 'recruit_empty_state.dart';

/// 공고 탭 내용: 정렬 글자 → 카드 목록(당겨서 새로고침·끝에서 다음 페이지) 또는 로딩·오류·빈 상태.
/// 팀 모집 탭과 검색 화면이 [mode]만 바꿔 같이 쓴다.
class RecruitPostListBody extends ConsumerWidget {
  const RecruitPostListBody({
    super.key,
    required this.mode,
    this.onSearchAgain,
    this.onOpenPost,
  });

  final RecruitPostListMode mode;

  /// 검색 결과가 없을 때 `다른 키워드로 검색하기`. null이면 버튼이 없다.
  final VoidCallback? onSearchAgain;

  /// 공고 카드를 누르면 공고 ID를 넘긴다. null이면 카드를 눌러도 아무것도 하지 않는다.
  final ValueChanged<int>? onOpenPost;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = recruitPostListProvider(mode);
    final state = ref.watch(provider);
    final viewModel = ref.read(provider.notifier);

    ref.listen(provider.select((state) => state.favoriteFailure), (_, reason) {
      if (reason == null) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              reason == RecruitPostFailureReason.postMissing
                  ? '삭제된 공고예요.'
                  : '찜을 바꾸지 못했어요. 잠시 후 다시 시도해 주세요.',
            ),
          ),
        );
      viewModel.dismissFavoriteFailure();
    });

    return switch (state.status) {
      RecruitPostListStatus.idle => const SizedBox.shrink(),
      RecruitPostListStatus.loading => const LoadingView(),
      RecruitPostListStatus.failed => RecruitEmptyState(
        icon: AppIcons.emptyNoWifi,
        title: '공고를 불러오지 못했어요',
        message: '네트워크 상태를 확인하고\n다시 시도해 주세요.',
        actionLabel: '다시 시도하기',
        actionKey: const ValueKey('recruitList_retry'),
        actionVariant: AppButtonVariant.weak,
        onAction: viewModel.refresh,
      ),
      RecruitPostListStatus.ready when state.items.isEmpty =>
        state.filter.hasFilters
            ? RecruitEmptyState(
                icon: AppIcons.emptyMenuSearch,
                title: '조건에 맞는 공고가 없어요',
                message: '다른 키워드로 검색하거나\n필터를 변경해 보세요.',
                actionLabel: '필터 초기화',
                actionKey: const ValueKey('recruitList_clearFilters'),
                onAction: viewModel.clearFilters,
              )
            : state.filter.keyword.isNotEmpty
            ? RecruitEmptyState(
                icon: AppIcons.emptySearchX,
                title: '해당 키워드의 공고가 없어요',
                message: '다른 키워드로 검색해보세요.',
                actionLabel: onSearchAgain == null ? null : '다른 키워드로 검색하기',
                actionKey: const ValueKey('recruitList_searchAgain'),
                onAction: onSearchAgain,
              )
            : const RecruitEmptyState(
                icon: AppIcons.emptyMenuSearch,
                title: '아직 올라온 공고가 없어요',
                message: '공고가 올라오면\n여기에서 볼 수 있어요.',
              ),
      RecruitPostListStatus.ready => _PostList(
        state: state,
        viewModel: viewModel,
        onOpenPost: onOpenPost,
      ),
    };
  }
}

class _PostList extends ConsumerWidget {
  const _PostList({
    required this.state,
    required this.viewModel,
    required this.onOpenPost,
  });

  final RecruitPostListState state;
  final RecruitPostListViewModel viewModel;
  final ValueChanged<int>? onOpenPost;

  /// 끝에서 이만큼 남으면 다음 페이지를 부른다.
  static const _loadMoreExtent = 300.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final today = ref.watch(recruitPostTodayProvider)();
    final items = state.items;
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.extentAfter < _loadMoreExtent) {
          viewModel.loadMore();
        }
        return false;
      },
      child: RefreshIndicator(
        onRefresh: viewModel.refresh,
        child: ListView.separated(
          key: const PageStorageKey('recruitPostList'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.x5,
            AppSpacing.x2_5,
            AppSpacing.x5,
            AppSpacing.x5,
          ),
          // 맨 위 정렬 글자 + 카드들 + 맨 아래 다음 페이지 표시.
          itemCount: items.length + 2,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.x2_5),
          itemBuilder: (context, index) {
            if (index == 0) {
              // 서버는 최신 등록순만 준다. Figma `최신순 ▾`의 다른 정렬은 아직 없다.
              return Text(
                '최신순',
                style: context.textStyles.caption1Regular.copyWith(
                  color: colors.labelNeutral,
                ),
              );
            }
            if (index == items.length + 1) return _footer();
            final post = items[index - 1];
            return _PostCard(
              key: ValueKey('recruitPost_${post.recruitPostId}'),
              post: post,
              today: today,
              onFavorite: () => viewModel.toggleFavorite(post.recruitPostId),
              onTap: switch (onOpenPost) {
                final open? => () => open(post.recruitPostId),
                null => null,
              },
            );
          },
        ),
      ),
    );
  }

  Widget _footer() {
    if (state.loadingMore) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.x4),
        child: LoadingView(),
      );
    }
    if (state.loadMoreFailed) {
      return Center(
        child: AppButton(
          key: const ValueKey('recruitList_loadMoreRetry'),
          label: '더 불러오기',
          onPressed: viewModel.loadMore,
          variant: AppButtonVariant.weak,
          size: AppButtonSize.medium,
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

/// 공고 카드 한 장 (Figma `List`). 공고 상세 화면이 아직 없어 카드는 눌리지 않는다.
class _PostCard extends StatelessWidget {
  const _PostCard({
    super.key,
    required this.post,
    required this.today,
    required this.onFavorite,
    required this.onTap,
  });

  final RecruitPostSummary post;
  final DateTime today;
  final VoidCallback onFavorite;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final daysLeft = post.daysLeft(today);
    final careerLevel = post.careerLevel;
    final posterUrl = post.posterImageUrl;
    return ShowListItem(
      title: post.title,
      poster: posterUrl == null ? null : NetworkImage(posterUrl),
      statusTags: [
        if (post.closed)
          '마감'
        else if (daysLeft != null)
          daysLeft == 0 ? 'D-DAY' : 'D-$daysLeft',
      ],
      details: [
        if (post.region.isNotEmpty) post.region,
        if (careerLevel != null) '연주 ${careerLevel.label}',
      ],
      // Figma는 마감 카드에도 남은 팀 수를 보인다.
      summary: post.remainingTeamCount == 0
          ? null
          : '${post.remainingTeamCount}팀 더 모집',
      tags: [for (final genre in post.genres) genre.label],
      bookmarked: post.favorite,
      bookmarkSemanticLabel: post.favorite ? '찜 해제' : '찜하기',
      onBookmarkChanged: (_) => onFavorite(),
      onTap: onTap,
    );
  }
}
