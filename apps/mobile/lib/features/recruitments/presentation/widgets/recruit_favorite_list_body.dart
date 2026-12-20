import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_component_tokens.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/recruit_post_failure.dart';
import '../providers/recruit_post_providers.dart';
import '../view_models/recruit_favorite_list_view_model.dart';
import 'recruit_empty_state.dart';
import 'recruit_post_card.dart';

/// 저장한 공고 목록 (기능명세서 18). 마이페이지 `저장한 공고` 탭에 들어간다 (Figma 1439:10778).
///
/// 찜을 풀면 카드는 선 아이콘으로 남고 "저장을 해제했어요. 되돌리기" 안내(1439:11322)가 뜬다.
/// 되돌리지 않고 안내가 닫히면 목록에서 빠진다.
class RecruitFavoriteListBody extends ConsumerWidget {
  const RecruitFavoriteListBody({super.key, this.onOpenPost, this.onBrowse});

  /// 공고 카드를 누르면 공고 ID를 넘긴다. null이면 카드가 눌리지 않는다.
  final ValueChanged<int>? onOpenPost;

  /// 빈 목록의 `공고 둘러보기` (팀 모집 탭). null이면 버튼이 없다.
  final VoidCallback? onBrowse;

  static const browseKey = ValueKey('recruitFavorites_browse');
  static const retryKey = ValueKey('recruitFavorites_retry');
  static const undoKey = ValueKey('recruitFavorites_undo');
  static const loadMoreRetryKey = ValueKey('recruitFavorites_loadMoreRetry');

  static const _toastDuration = Duration(seconds: 4);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(recruitFavoriteListProvider);
    final viewModel = ref.read(recruitFavoriteListProvider.notifier);

    ref
      ..listen(recruitFavoriteListProvider.select((state) => state.released), (
        _,
        recruitPostId,
      ) {
        if (recruitPostId == null) return;
        viewModel.releaseShown();
        _showUndo(context, recruitPostId, viewModel);
      })
      ..listen(recruitFavoriteListProvider.select((state) => state.failure), (
        _,
        reason,
      ) {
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
        viewModel.dismissFailure();
      });

    return switch (state.status) {
      RecruitFavoriteListStatus.loading => const LoadingView.posterList(),
      RecruitFavoriteListStatus.failed => RecruitEmptyState(
        icon: AppIcons.emptyNoWifi,
        title: '공고를 불러오지 못했어요',
        message: '네트워크 상태를 확인하고\n다시 시도해 주세요.',
        actionLabel: '다시 시도하기',
        actionKey: retryKey,
        actionVariant: AppButtonVariant.weak,
        onAction: viewModel.reload,
      ),
      RecruitFavoriteListStatus.ready when state.items.isEmpty =>
        RecruitEmptyState(
          icon: AppIcons.emptyBookmark,
          title: '아직 저장한 공고가 없어요',
          message: '마음에 드는 공고를 저장하면\n여기서 모아볼 수 있어요.',
          actionLabel: onBrowse == null ? null : '공고 둘러보기',
          actionKey: browseKey,
          onAction: onBrowse,
        ),
      RecruitFavoriteListStatus.ready => _List(
        state: state,
        viewModel: viewModel,
        onOpenPost: onOpenPost,
      ),
    };
  }

  /// Figma `Notice`를 아래 탭 위에 띄운다. 닫히면(되돌리지 않았으면) 목록에서 뺀다.
  void _showUndo(
    BuildContext context,
    int recruitPostId,
    RecruitFavoriteListViewModel viewModel,
  ) {
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    messenger
        .showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            // 띠 모양은 AppNotice가 그린다. 같은 색·모서리로 SnackBar 기본 모양을 감춘다.
            backgroundColor: context.colors.backgroundAlternative,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppNoticeTokens.radius),
            ),
            elevation: 0,
            padding: EdgeInsets.zero,
            // Figma: 좌우 20, 아래 탭과 16 띄운다.
            margin: const EdgeInsets.fromLTRB(
              AppSpacing.x5,
              0,
              AppSpacing.x5,
              AppSpacing.x4,
            ),
            duration: _toastDuration,
            content: AppNotice(
              message: '저장을 해제했어요.',
              actionLabel: '되돌리기',
              actionKey: undoKey,
              onAction: () {
                viewModel.undo(recruitPostId);
                messenger.hideCurrentSnackBar(
                  reason: SnackBarClosedReason.action,
                );
              },
            ),
          ),
        )
        .closed
        .then((_) {
          if (context.mounted) viewModel.removeReleased(recruitPostId);
        });
  }
}

class _List extends ConsumerWidget {
  const _List({
    required this.state,
    required this.viewModel,
    required this.onOpenPost,
  });

  final RecruitFavoriteListState state;
  final RecruitFavoriteListViewModel viewModel;
  final ValueChanged<int>? onOpenPost;

  /// 끝에서 이만큼 남으면 다음 페이지를 부른다 (팀 모집 탭과 같다).
  static const _loadMoreExtent = 300.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
        onRefresh: viewModel.reload,
        child: ListView.separated(
          key: const PageStorageKey('recruitFavoriteList'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.x5),
          // 카드들 + 맨 아래 다음 페이지 표시(끝이면 안내 글자).
          itemCount: items.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.x2_5),
          itemBuilder: (context, index) {
            if (index == items.length) return _footer(context);
            final post = items[index];
            return RecruitPostCard(
              key: ValueKey('recruitFavorite_${post.recruitPostId}'),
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

  Widget _footer(BuildContext context) {
    if (state.loadingMore) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.x4),
        child: LoadingView(),
      );
    }
    if (state.loadMoreFailed) {
      return Center(
        child: AppButton(
          key: RecruitFavoriteListBody.loadMoreRetryKey,
          label: '더 불러오기',
          onPressed: viewModel.retryLoadMore,
          variant: AppButtonVariant.weak,
          size: AppButtonSize.medium,
        ),
      );
    }
    // 다음 페이지가 오기 전(스크롤 전)에는 비워 둔다. 끝에서만 안내한다.
    if (state.hasNext) return const SizedBox.shrink();
    return Text(
      '마감된 공고도 목록에 남아요.',
      textAlign: TextAlign.center,
      style: context.textStyles.caption1Regular.copyWith(
        color: context.colors.labelNeutral,
      ),
    );
  }
}
