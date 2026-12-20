import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/utils/date_format.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_list_row.dart';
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
/// 위에서부터 전체·우리 팀 칩과 정렬(최신순·오래된순), 공지사항(최신 2개를 가로로 넘김, 더 있으면 더보기), 글 카드.
/// 글쓰기 버튼은 공연 페이지가 띄운다. 카드·공지를 누르면 글 상세가 열린다.
/// 카드 더보기는 내 글이면 공지(대표자만)·수정·삭제, 남의 글이면 신고다.
/// 공지는 위 공지사항에만 보이고 아래 카드에는 없다 (서버 글 목록이 공지를 뺀다). 카드는 끝에 닿으면 다음 페이지를 읽는다.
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

  /// 글 상세(댓글)를 연다. null이면 카드·공지가 눌리지 않는다.
  final ValueChanged<int>? onOpenPost;

  /// 아래 글쓰기 버튼에 마지막 카드가 가리지 않도록 남기는 여백.
  static const _bottomInset = 96.0;

  static ValueKey<String> cardKey(int feedId) =>
      ValueKey('feedTab_card_$feedId');
  static const loadMoreRetryKey = ValueKey('feedTab_loadMoreRetry');
  static const allChipKey = ValueKey('feedTab_all');
  static const teamChipKey = ValueKey('feedTab_team');
  static const sortKey = ValueKey('feedTab_sort');
  static ValueKey<String> sortOptionKey(FeedSort sort) =>
      ValueKey('feedTab_sort_${sort.name}');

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
            : const LoadingView.cardList(),
      );
    }

    final notices = state.notices;
    final feed = posts;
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
              sort: state.sort,
              onSelected: notifier.selectScope,
              onSort: notifier.selectSort,
            ),
          ),
          if (notices.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpacing.x4),
                child: _Notices(
                  notices: notices,
                  now: now,
                  onMore: state.hasMoreNotices ? onOpenNotices : null,
                  onTap: (notice) => switch (onOpenPost) {
                    final open? => () => open(notice.feedId),
                    null => null,
                  },
                ),
              ),
            ),
          if (feed.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyView.inline(
                message: state.scope == FeedScope.team
                    ? '우리 팀 글이 아직 없어요.'
                    : '아직 글이 없어요. 첫 글을 남겨 보세요.',
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.only(top: AppSpacing.x4),
              sliver: SliverList.separated(
                // 카드들 + 맨 아래 다음 페이지 표시.
                itemCount: feed.length + 1,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.x3),
                itemBuilder: (context, index) {
                  if (index == feed.length) return _footer(state, notifier);
                  final post = feed[index];
                  return FeedPostCard(
                    key: cardKey(post.feedId),
                    post: post,
                    now: now,
                    reacting: state.busyIds.contains(post.feedId),
                    onReact: () => notifier.toggleReaction(post),
                    onMore: post.isMine
                        ? () => _manage(context, ref, post)
                        : () => reportFeedContent(context),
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

  Future<void> _manage(BuildContext context, WidgetRef ref, FeedPost post) {
    final notifier = ref.read(feedListProvider(concertId).notifier);
    return manageFeedPost(
      context,
      post: post,
      isHostLeader: isHostLeader,
      onEditPost: onEditPost,
      onSetNotice: (notice) => notifier.setNotice(post, notice: notice),
      onDelete: () => notifier.delete(post),
    );
  }

  /// 마지막 카드 아래. 다음 페이지가 있으면 보일 때 읽고, 실패하면 `더 불러오기`.
  Widget _footer(FeedListState state, FeedListViewModel notifier) {
    if (state.loadMoreFailed) {
      return Center(
        child: AppButton(
          key: loadMoreRetryKey,
          label: '더 불러오기',
          onPressed: notifier.retryLoadMore,
          variant: AppButtonVariant.weak,
          size: AppButtonSize.medium,
        ),
      );
    }
    if (!state.hasNext) return const SizedBox.shrink();
    return _LoadMoreTrigger(
      onVisible: notifier.loadMore,
      child: const Padding(
        padding: EdgeInsets.all(AppSpacing.x4),
        child: LoadingView(),
      ),
    );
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

/// 목록 끝 표시. 화면 가까이 만들어지면(공연 페이지 스크롤이 끝에 닿으면) [onVisible]을 부른다.
/// 피드 탭은 공연 페이지 스크롤 안의 sliver라 스크롤 알림을 직접 받지 못해 이렇게 한다.
class _LoadMoreTrigger extends StatefulWidget {
  const _LoadMoreTrigger({required this.onVisible, required this.child});

  final VoidCallback onVisible;
  final Widget child;

  @override
  State<_LoadMoreTrigger> createState() => _LoadMoreTriggerState();
}

class _LoadMoreTriggerState extends State<_LoadMoreTrigger> {
  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(_LoadMoreTrigger oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 다음 페이지를 붙인 뒤에도 끝 표시가 아직 보이면 이어서 읽는다. 겹친 요청은 ViewModel이 거른다.
    _schedule();
  }

  void _schedule() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) widget.onVisible();
  });

  @override
  Widget build(BuildContext context) => widget.child;
}

/// 전체·우리 팀 칩과 정렬 버튼 (`∨ 최신순`, 누르면 최신순·오래된순 시트).
class _ScopeBar extends StatelessWidget {
  const _ScopeBar({
    required this.scope,
    required this.sort,
    required this.onSelected,
    required this.onSort,
  });

  final FeedScope scope;
  final FeedSort sort;
  final ValueChanged<FeedScope> onSelected;
  final ValueChanged<FeedSort> onSort;

  /// 정렬 고르기 Figma가 없어 공용 시트에 두 줄로 보인다. 고른 줄에 체크.
  Future<void> _pickSort(BuildContext context) async {
    final picked = await showAppBottomSheet<FeedSort>(
      context,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final option in FeedSort.values)
            AppListRow(
              key: FeedTab.sortOptionKey(option),
              title: option.label,
              trailing: option == sort
                  ? AppIcon(
                      AppIcons.check,
                      size: 20,
                      color: context.colors.labelStrong,
                    )
                  : null,
              onTap: () => Navigator.of(context).pop(option),
            ),
        ],
      ),
    );
    if (picked != null) onSort(picked);
  }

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
        InkWell(
          key: FeedTab.sortKey,
          onTap: () => _pickSort(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.x2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.x0_5,
              children: [
                AppIcon(
                  AppIcons.chevronDown,
                  size: 16,
                  color: colors.labelNeutral,
                ),
                Text(
                  sort.label,
                  style: context.textStyles.caption1Regular.copyWith(
                    color: colors.labelNeutral,
                  ),
                ),
              ],
            ),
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
    required this.onTap,
  });

  final List<FeedPost> notices;
  final DateTime now;
  final VoidCallback? onMore;

  /// 공지 줄을 누를 때 할 일. null을 돌려주면 눌리지 않는다.
  final VoidCallback? Function(FeedPost notice) onTap;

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
                    onTap: onTap(notice),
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
