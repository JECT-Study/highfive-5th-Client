import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/utils/date_format.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/empty_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../../shared/widgets/show/show_pinned_post.dart';
import '../providers/feed_providers.dart';
import '../view_models/feed_list_view_model.dart';

/// 공지사항 전체 (Figma `공지사항` 1372:9498). 피드 탭의 더보기로 들어온다. 칩과 상관없이 모든 공지를 보인다.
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

  /// 글 상세(댓글)를 연다. Figma가 나오기 전이라 null이면 눌리지 않는다.
  final ValueChanged<int>? onOpenPost;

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
      body: concertId == null
          ? const EmptyView(message: '공연을 찾을 수 없어요.')
          : _body(ref, concertId),
    );
  }

  Widget _body(WidgetRef ref, int concertId) {
    final state = ref.watch(feedListProvider(concertId));
    final posts = state.posts;
    if (posts == null) {
      return state.loadFailed
          ? ErrorView(
              message: '공지사항을 불러오지 못했어요. 다시 시도해 주세요.',
              actionLabel: '다시 시도',
              onAction: ref.read(feedListProvider(concertId).notifier).reload,
            )
          : const LoadingView();
    }
    final notices = [
      for (final post in posts)
        if (post.isNotice) post,
    ];
    if (notices.isEmpty) return const EmptyView(message: '아직 공지가 없어요.');
    final now = ref.watch(feedClockProvider)();
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.x5),
      itemCount: notices.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.x3),
      itemBuilder: (context, index) {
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
    );
  }
}
