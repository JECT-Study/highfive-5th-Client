import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/utils/date_format.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/empty_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../../shared/widgets/show/show_pinned_post.dart';
import '../../models/feed_failure.dart';
import '../../models/feed_post.dart';
import '../providers/feed_providers.dart';
import '../view_models/feed_list_view_model.dart';
import 'feed_post_card.dart';
import 'feed_post_manage_sheet.dart';

/// 공연 페이지의 피드 탭 내용 (Figma `피드 탭-수정` 1372:9547). 공연 페이지 스크롤 안에 들어가는 sliver다.
///
/// 위에서부터 전체·우리 팀 칩, 공지사항(가로로 넘김, 더보기), 글 카드. 글쓰기 버튼은 공연 페이지가 띄운다.
/// 내 글만 더보기로 공지(대표자만)·수정·삭제를 고른다.
class FeedTab extends ConsumerWidget {
  const FeedTab({
    super.key,
    required this.concertId,
    required this.isHostLeader,
    this.onEditPost,
    this.onOpenNotices,
    this.onOpenPost,
  });

  final int concertId;

  /// 공연 대표자. 내 글을 공지로 올리거나 내릴 수 있다.
  final bool isHostLeader;

  /// 내 글 수정 화면을 열고, 닫힐 때 끝나는 Future를 돌려준다. null이면 수정을 고를 수 없다.
  final Future<void> Function(int feedId)? onEditPost;

  /// 공지사항 전체 목록을 연다. null이면 더보기를 보이지 않는다.
  final VoidCallback? onOpenNotices;

  /// 글 상세(댓글)를 연다. Figma가 나오기 전이라 null이면 카드가 눌리지 않는다.
  final ValueChanged<int>? onOpenPost;

  /// 아래 글쓰기 버튼에 마지막 카드가 가리지 않도록 남기는 여백.
  static const _bottomInset = 96.0;

  static ValueKey<String> cardKey(int feedId) =>
      ValueKey('feedTab_card_$feedId');
  static const allChipKey = ValueKey('feedTab_all');
  static const teamChipKey = ValueKey('feedTab_team');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = feedListProvider(concertId);
    ref.listen(provider.select((state) => state.failure), (previous, next) {
      if (previous == null && next != null) {
        _showFailure(context, ref, next);
      }
    });
    final state = ref.watch(provider);
    final notifier = ref.read(provider.notifier);
    final posts = state.posts;
    final now = ref.watch(feedClockProvider)();

    if (posts == null) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: state.loadFailed
            ? ErrorView(
                message: '피드를 불러오지 못했어요. 다시 시도해 주세요.',
                actionLabel: '다시 시도',
                onAction: notifier.reload,
              )
            : const LoadingView(),
      );
    }

    final notices = state.notices;
    final feed = state.feed;
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.x5,
        AppSpacing.x4,
        AppSpacing.x5,
        _bottomInset,
      ),
      sliver: SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: _ScopeBar(
              scope: state.scope,
              onSelected: notifier.selectScope,
            ),
          ),
          if (notices.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpacing.x4),
                child: _Notices(
                  notices: notices,
                  now: now,
                  onMore: onOpenNotices,
                  onOpenPost: onOpenPost,
                ),
              ),
            ),
          if (feed.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyView.inline(
                message: state.scope == FeedScope.team
                    ? '우리 팀에만 공개한 글이 없어요.'
                    : '아직 글이 없어요. 첫 글을 남겨 보세요.',
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.only(top: AppSpacing.x4),
              sliver: SliverList.separated(
                itemCount: feed.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.x3),
                itemBuilder: (context, index) {
                  final post = feed[index];
                  return FeedPostCard(
                    key: cardKey(post.feedId),
                    post: post,
                    now: now,
                    reacting: state.busyIds.contains(post.feedId),
                    onReact: () => notifier.toggleReaction(post),
                    onMore: post.isMine
                        ? () => _manage(context, ref, post)
                        : null,
                    onTap: switch (onOpenPost) {
                      final open? => () => open(post.feedId),
                      null => null,
                    },
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  /// 내 글 더보기 (Figma 1372:5666) → 공지 전환, 수정 화면, 삭제 확인.
  Future<void> _manage(
    BuildContext context,
    WidgetRef ref,
    FeedPost post,
  ) async {
    final notifier = ref.read(feedListProvider(concertId).notifier);
    final choice = await showFeedPostManageSheet(
      context,
      canNotice: isHostLeader,
      isNotice: post.isNotice,
    );
    if (!context.mounted || choice == null) return;
    switch (choice) {
      case FeedPostManageChoice.notice:
        await notifier.setNotice(post, notice: !post.isNotice);
      case FeedPostManageChoice.edit:
        await onEditPost?.call(post.feedId);
      case FeedPostManageChoice.delete:
        // 삭제 확인 Figma가 없어 공용 팝업을 쓴다 (docs/api/concert-feed.md).
        if (await showAppDialog(
          context,
          title: '글을 삭제할까요?',
          message: '댓글과 하트도 함께 지워지고 되돌릴 수 없어요.',
          cancelLabel: '취소',
          confirmLabel: '삭제하기',
          destructive: true,
        )) {
          await notifier.delete(post);
        }
    }
  }

  void _showFailure(
    BuildContext context,
    WidgetRef ref,
    FeedFailureReason reason,
  ) {
    final message = switch (reason) {
      FeedFailureReason.postMissing => '이미 삭제된 글이에요.',
      FeedFailureReason.forbidden => '이 글에 대한 권한이 없어요.',
      FeedFailureReason.concertMissing => '공연을 찾을 수 없어요.',
      _ => '잠시 후 다시 시도해 주세요.',
    };
    showAppDialog(
      context,
      title: '요청을 처리하지 못했어요',
      message: message,
      confirmLabel: '확인',
    ).then((_) {
      if (context.mounted) {
        ref.read(feedListProvider(concertId).notifier).acknowledge();
      }
    });
  }
}

/// 전체·우리 팀 칩과 정렬 표시. 정렬은 최신순 하나뿐이다.
class _ScopeBar extends StatelessWidget {
  const _ScopeBar({required this.scope, required this.onSelected});

  final FeedScope scope;
  final ValueChanged<FeedScope> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      spacing: AppSpacing.x2,
      children: [
        AppChip(
          key: FeedTab.allChipKey,
          label: '전체',
          selected: scope == FeedScope.all,
          onTap: () => onSelected(FeedScope.all),
        ),
        AppChip(
          key: FeedTab.teamChipKey,
          label: '우리 팀',
          selected: scope == FeedScope.team,
          onTap: () => onSelected(FeedScope.team),
        ),
        const Spacer(),
        Text(
          '최신순',
          style: context.textStyles.caption1Regular.copyWith(
            color: colors.labelNeutral,
          ),
        ),
      ],
    );
  }
}

/// 공지사항 제목 줄과 가로로 넘기는 공지 카드.
class _Notices extends StatelessWidget {
  const _Notices({
    required this.notices,
    required this.now,
    required this.onMore,
    required this.onOpenPost,
  });

  final List<FeedPost> notices;
  final DateTime now;
  final VoidCallback? onMore;
  final ValueChanged<int>? onOpenPost;

  static const _height = 66.0; // Figma: 공지 카드 높이

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final titleStyle = textStyles.body1SemiBold.copyWith(
      color: colors.labelStrong,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x2_5,
      children: [
        Row(
          children: [
            Expanded(child: Text('공지사항', style: titleStyle)),
            if (onMore case final onMore?)
              InkWell(
                key: const ValueKey('feedTab_noticesMore'),
                onTap: onMore,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpacing.x1,
                  children: [
                    Text('더보기', style: titleStyle),
                    Transform.flip(
                      flipX: true,
                      child: AppIcon(
                        AppIcons.chevronLeft,
                        size: 14,
                        color: colors.labelStrong,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        LayoutBuilder(
          builder: (context, constraints) => SizedBox(
            height: _height,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              // 화면 밖으로 이어지게 잘라 내지 않는다 (Figma: 다음 카드가 오른쪽에 살짝 보인다).
              clipBehavior: Clip.none,
              itemCount: notices.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(width: AppSpacing.x2_5),
              itemBuilder: (context, index) {
                final notice = notices[index];
                return SizedBox(
                  width: constraints.maxWidth,
                  child: ShowPinnedPost(
                    key: ValueKey('feedTab_notice_${notice.feedId}'),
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
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
