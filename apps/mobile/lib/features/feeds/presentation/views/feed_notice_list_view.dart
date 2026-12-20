import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/utils/date_format.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/empty_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../../shared/widgets/show/show_pinned_post.dart';
import '../providers/feed_providers.dart';
import '../view_models/feed_notice_list_view_model.dart';

/// 공지사항 전체 (Figma `공지사항` 1372:9498). 피드 탭의 더보기로 들어온다. 칩과 상관없이 모든 공지를 최신순으로 보인다.
/// 공지를 누르면 글 상세가 열린다 (관리는 상세의 더보기에서). 끝에 닿으면 다음 페이지를 읽는다.
class FeedNoticeListView extends ConsumerWidget {
  const FeedNoticeListView({
    super.key,
    required this.concertId,
    required this.onBack,
    this.onOpenPost,
  });

  /// 주소의 공연 ID. null이면 주소가 잘못된 것으로 보고 안내한다.
  final int? concertId;
  final VoidCallback onBack;

  /// 글 상세(댓글)를 연다. null이면 눌리지 않는다.
  final ValueChanged<int>? onOpenPost;

  static const loadMoreRetryKey = ValueKey('feedNoticeList_loadMoreRetry');

  /// 끝에서 이만큼 남으면 다음 페이지를 부른다 (팀 모집 목록과 같다).
  static const _loadMoreExtent = 300.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final concertId = this.concertId;
    return Scaffold(
      backgroundColor: context.colors.backgroundNormal,
      appBar: AppTopBar(
        title: '공지사항',
        leading: AppIconButton(
          icon: const AppIcon(AppIcons.arrowBack),
          tooltip: '뒤로',
          onPressed: onBack,
        ),
      ),
      body: SafeArea(
        top: false,
        child: concertId == null
            ? const EmptyView(message: '공연을 찾을 수 없어요.')
            : _body(ref, concertId),
      ),
    );
  }

  Widget _body(WidgetRef ref, int concertId) {
    final provider = feedNoticeListProvider(concertId);
    final state = ref.watch(provider);
    final viewModel = ref.read(provider.notifier);
    final notices = state.notices;
    if (notices == null) {
      return state.loadFailed
          ? ErrorView(
              message: '공지사항을 불러오지 못했어요. 다시 시도해 주세요.',
              actionLabel: '다시 시도',
              onAction: viewModel.reload,
            )
          : const LoadingView.cardList();
    }
    if (notices.isEmpty) return const EmptyView(message: '아직 공지가 없어요.');
    final now = ref.watch(feedClockProvider)();
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.extentAfter < _loadMoreExtent) {
          viewModel.loadMore();
        }
        return false;
      },
      child: ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.x5),
        // 공지들 + 맨 아래 다음 페이지 표시.
        itemCount: notices.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.x3),
        itemBuilder: (context, index) {
          if (index == notices.length) {
            if (state.loadingMore) return const LoadingView();
            if (!state.loadMoreFailed) return const SizedBox.shrink();
            return Center(
              child: AppButton(
                key: loadMoreRetryKey,
                label: '더 불러오기',
                onPressed: viewModel.retryLoadMore,
                variant: AppButtonVariant.weak,
                size: AppButtonSize.medium,
              ),
            );
          }
          final notice = notices[index];
          return ShowPinnedPost(
            key: ValueKey('feedNoticeList_${notice.feedId}'),
            icon: AppIcons.megaphone,
            title: notice.headline,
            details: [
              notice.author.nickname,
              formatRelativeTime(notice.createdAt, now),
            ],
            onTap: switch (onOpenPost) {
              final open? => () => open(notice.feedId),
              null => null,
            },
          );
        },
      ),
    );
  }
}
