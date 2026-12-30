import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/utils/date_format.dart';
import '../../../../shared/widgets/app_badge.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/empty_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../../shared/widgets/photo_viewer.dart';
import '../../../../shared/widgets/thumbnail_image.dart';
import '../../models/feed_comment.dart';
import '../../models/feed_failure.dart';
import '../../models/feed_post.dart';
import '../providers/feed_providers.dart';
import '../view_models/feed_post_detail_view_model.dart';
import '../widgets/feed_post_manage_sheet.dart';
import '../widgets/feed_warning_toast.dart';

/// 피드 글 상세와 댓글 (Figma `피드-게시글상세_댓글` 2655:70806).
///
/// 글쓴이 · `밴드 · 2시간 전`, 공지 태그와 제목, 본문, 사진, 링크·파일, `공감 N   댓글 N`, 댓글 목록, 아래 댓글 입력.
/// 글 더보기는 내 글이면 공지(대표자만)·수정·삭제, 남의 글이면 신고. 댓글 더보기는 내 댓글이면 삭제
/// (2655:70834 시트 → 2655:70870 확인), 남의 댓글이면 신고. 하트는 피드 카드에서만 누른다 (Figma 상세에는 수만 있다).
class FeedPostDetailView extends ConsumerStatefulWidget {
  const FeedPostDetailView({
    super.key,
    required this.concertId,
    required this.feedId,
    required this.onBack,
    this.onEditPost,
  });

  /// 주소의 공연·글 ID. 하나라도 null이면 주소가 잘못된 것으로 보고 요청 없이 안내한다.
  final int? concertId;
  final int? feedId;

  /// 뒤로 가기. 글을 지운 뒤에도 부른다.
  final VoidCallback onBack;

  /// 내 글 수정 화면을 열고, 닫힐 때 끝나는 Future를 돌려준다. null이면 수정을 고를 수 없다.
  final Future<void> Function(int feedId)? onEditPost;

  static const moreKey = ValueKey('feedPostDetail_more');
  static const commentInputKey = ValueKey('feedPostDetail_commentInput');
  static const commentSubmitKey = ValueKey('feedPostDetail_commentSubmit');
  static const countsKey = ValueKey('feedPostDetail_counts');
  static const backToFeedKey = ValueKey('feedPostDetail_backToFeed');
  static ValueKey<String> commentKey(int commentId) =>
      ValueKey('feedPostDetail_comment_$commentId');
  static ValueKey<String> commentMoreKey(int commentId) =>
      ValueKey('feedPostDetail_commentMore_$commentId');

  @override
  ConsumerState<FeedPostDetailView> createState() => _FeedPostDetailViewState();
}

class _FeedPostDetailViewState extends ConsumerState<FeedPostDetailView> {
  final _comment = TextEditingController();
  final _scroll = ScrollController();

  /// 끝에서 이만큼 남으면 다음 댓글 페이지를 부른다 (다른 목록과 같다).
  static const _loadMoreExtent = 300.0;

  @override
  void dispose() {
    _comment.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final concertId = widget.concertId;
    final feedId = widget.feedId;
    return Scaffold(
      backgroundColor: context.colors.backgroundNormal,
      appBar: AppTopBar(
        title: '게시글',
        leading: AppIconButton(
          icon: const AppIcon(AppIcons.arrowBack),
          tooltip: '뒤로',
          onPressed: widget.onBack,
        ),
      ),
      body: SafeArea(
        top: false,
        child: concertId == null || feedId == null
            ? const EmptyView(message: '글을 찾을 수 없어요.')
            : _body((concertId, feedId)),
      ),
    );
  }

  Widget _body((int, int) ids) {
    final provider = feedPostDetailProvider(ids);
    ref.listen(provider, (previous, next) {
      if (next.deleted && !(previous?.deleted ?? false)) {
        showAppToast(context, '글을 삭제했어요.');
        widget.onBack();
      }
      if (next.failure != null && previous?.failure == null) {
        _showFailure(next.failure!);
      }
    });
    final state = ref.watch(provider);
    final viewModel = ref.read(provider.notifier);
    final post = state.post;

    switch (state.loadFailure) {
      case FeedFailureReason.postMissing:
        return _UnavailablePost(
          message: '삭제되었거나 운영 정책에 따라 숨겨진 게시물이에요.',
          onBack: widget.onBack,
        );
      case FeedFailureReason.forbidden:
        return _UnavailablePost(
          message: '이 글을 볼 수 있는 팀이 아니에요.',
          onBack: widget.onBack,
        );
      case FeedFailureReason.concertMissing:
        return const EmptyView(message: '공연을 찾을 수 없어요.');
      case final _? when post == null:
        return ErrorView(
          message: '글을 불러오지 못했어요. 다시 시도해 주세요.',
          actionLabel: '다시 시도',
          onAction: viewModel.reload,
        );
      default:
        if (post == null) return const LoadingView.detail();
    }

    final now = ref.watch(feedClockProvider)();
    final comments = state.comments;
    return Column(
      children: [
        Expanded(
          child: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification.metrics.extentAfter < _loadMoreExtent) {
                viewModel.loadMoreComments();
              }
              return false;
            },
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.x5,
                vertical: AppSpacing.x3,
              ),
              children: [
                _PostSection(
                  post: post,
                  now: now,
                  commentCount: state.commentCount,
                  onMore: state.busy ? null : () => _onPostMore(ids, post),
                  onOpenLink: _openLink,
                ),
                const SizedBox(height: AppSpacing.x3_5),
                const AppSectionDivider(),
                const SizedBox(height: AppSpacing.x3_5),
                Text(
                  '댓글 ${state.commentCount}',
                  style: context.textStyles.title2SemiBold.copyWith(
                    color: context.colors.labelNormal,
                  ),
                ),
                const SizedBox(height: AppSpacing.x2),
                if (comments == null)
                  state.commentsFailed
                      ? _CommentsRetry(onRetry: viewModel.retryComments)
                      : const Padding(
                          padding: EdgeInsets.all(AppSpacing.x4),
                          child: LoadingView(),
                        )
                else if (comments.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.x6,
                    ),
                    child: Text(
                      '첫 댓글을 남겨 보세요.',
                      textAlign: TextAlign.center,
                      style: context.textStyles.caption1Regular.copyWith(
                        color: context.colors.labelAlternative,
                      ),
                    ),
                  )
                else ...[
                  for (final comment in comments)
                    _CommentRow(
                      key: FeedPostDetailView.commentKey(comment.commentId),
                      comment: comment,
                      now: now,
                      onMore:
                          state.deletingCommentIds.contains(comment.commentId)
                          ? null
                          : () => _onCommentMore(viewModel, comment),
                    ),
                  if (state.loadingMoreComments)
                    const Padding(
                      padding: EdgeInsets.all(AppSpacing.x4),
                      child: LoadingView(),
                    )
                  else if (state.commentsFailed)
                    _CommentsRetry(onRetry: viewModel.retryComments),
                ],
              ],
            ),
          ),
        ),
        _CommentInputBar(
          controller: _comment,
          sending: state.sendingComment,
          onSend: () async {
            if (!await viewModel.addComment(_comment.text) || !mounted) return;
            _comment.clear();
            // 새 댓글은 맨 아래에 있다. 다시 그린 뒤 끝까지 내린다.
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (_scroll.hasClients) {
                _scroll.animateTo(
                  _scroll.position.maxScrollExtent,
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOut,
                );
              }
            });
          },
        ),
      ],
    );
  }

  Future<void> _onPostMore((int, int) ids, FeedPost post) async {
    if (!post.isMine) return reportFeedContent(context);
    final viewModel = ref.read(feedPostDetailProvider(ids).notifier);
    await manageFeedPost(
      context,
      post: post,
      onEditPost: widget.onEditPost,
      onSetNotice: (notice) => viewModel.setNotice(notice: notice),
      onDelete: viewModel.delete,
    );
  }

  Future<void> _onCommentMore(
    FeedPostDetailViewModel viewModel,
    FeedComment comment,
  ) async {
    if (!comment.isMine) return reportFeedContent(context);
    if (await confirmFeedCommentDelete(context)) {
      await viewModel.deleteComment(comment);
    }
  }

  Future<void> _openLink(String url) async {
    final opened = await ref.read(feedLinkOpenerProvider).openWeb(url);
    if (!opened && mounted) showAppToast(context, '링크를 열 수 없어요.');
  }

  void _showFailure(FeedDetailFailure failure) {
    final viewModel = ref.read(
      feedPostDetailProvider((widget.concertId!, widget.feedId!)).notifier,
    );
    final message = switch (failure) {
      // 서버가 받지 않은 댓글(금지어 등)은 서버 문구를 그대로 보인다. 입력값은 남는다.
      FeedDetailFailure(reason: FeedFailureReason.invalid, :final message?) =>
        message,
      FeedDetailFailure(reason: FeedFailureReason.invalid) => '댓글을 다시 확인해 주세요.',
      FeedDetailFailure(reason: FeedFailureReason.postMissing) =>
        '이미 삭제된 글이에요.',
      FeedDetailFailure(reason: FeedFailureReason.commentMissing) =>
        '이미 삭제된 댓글이에요.',
      FeedDetailFailure(reason: FeedFailureReason.forbidden) =>
        '이 글에 대한 권한이 없어요.',
      FeedDetailFailure(reason: FeedFailureReason.concertMissing) =>
        '공연을 찾을 수 없어요.',
      FeedDetailFailure(action: FeedDetailAction.comment) =>
        '댓글을 달지 못했어요. 잠시 후 다시 시도해 주세요.',
      FeedDetailFailure(action: FeedDetailAction.deleteComment) =>
        '댓글을 삭제하지 못했어요. 잠시 후 다시 시도해 주세요.',
      _ => '잠시 후 다시 시도해 주세요.',
    };
    if (failure.action
        case FeedDetailAction.comment || FeedDetailAction.deleteComment) {
      // 서버가 받지 않은 댓글(금지어 등)은 경고 안내 (Figma 3104:58957), 그 밖은 일반 안내.
      if (failure.reason == FeedFailureReason.invalid) {
        showFeedWarningToast(context, message);
      } else {
        showAppToast(context, message);
      }
      viewModel.acknowledge();
      return;
    }
    showAppDialog(
      context,
      title: '요청을 처리하지 못했어요',
      message: message,
      confirmLabel: '확인',
    ).then((_) {
      if (mounted) viewModel.acknowledge();
    });
  }
}

/// 글 부분: 글쓴이 줄, 공지 태그·제목, 본문, 사진, 링크·파일, 공감·댓글 수. 줄 사이 14 (Figma).
/// 지워졌거나 볼 수 없는 글 (Figma 3104:59171). 가운데 금지 아이콘, 제목·이유, 피드로 돌아가기.
class _UnavailablePost extends StatelessWidget {
  const _UnavailablePost({required this.message, required this.onBack});

  final String message;
  final VoidCallback onBack;

  static const _circleSize = 64.0; // Figma: Icon 원
  static const _iconSize = 32.0; // Figma: ban 31.92

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.x5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.x2,
          children: [
            Container(
              width: _circleSize,
              height: _circleSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.fillEmphasis,
                shape: BoxShape.circle,
              ),
              // Figma는 금지 아이콘을 -45도 돌려 가로 막대로 보인다.
              child: Transform.rotate(
                angle: -math.pi / 4,
                child: AppIcon(
                  AppIcons.ban,
                  size: _iconSize,
                  color: colors.labelSupporting,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.x2),
            Text(
              '볼 수 없는 게시물이에요',
              textAlign: TextAlign.center,
              style: textStyles.title1Bold.copyWith(color: colors.labelNormal),
            ),
            Text(
              message,
              textAlign: TextAlign.center,
              style: textStyles.caption1Regular.copyWith(
                color: colors.labelSupporting,
              ),
            ),
            const SizedBox(height: AppSpacing.x3),
            AppButton(
              key: FeedPostDetailView.backToFeedKey,
              label: '피드로 돌아가기',
              size: AppButtonSize.floating,
              onPressed: onBack,
            ),
          ],
        ),
      ),
    );
  }
}

class _PostSection extends StatelessWidget {
  const _PostSection({
    required this.post,
    required this.now,
    required this.commentCount,
    required this.onMore,
    required this.onOpenLink,
  });

  final FeedPost post;
  final DateTime now;
  final int commentCount;
  final VoidCallback? onMore;
  final ValueChanged<String> onOpenLink;

  static const _photoHeight = 180.0; // Figma: 사진

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final title = post.title.trim();
    final details = [
      if (post.bands.isNotEmpty) post.bands.map((band) => band.name).join(', '),
      formatRelativeTime(post.createdAt, now),
    ].join(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x3_5,
      children: [
        Row(
          spacing: AppSpacing.x2,
          children: [
            _Avatar(url: post.author.profileImageUrl),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.x0_5,
                children: [
                  Text(
                    post.author.nickname,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textStyles.body1SemiBold.copyWith(
                      color: colors.labelNormal,
                    ),
                  ),
                  Text(
                    details,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textStyles.caption1Medium.copyWith(
                      color: colors.labelNeutral,
                    ),
                  ),
                ],
              ),
            ),
            _MoreButton(
              key: FeedPostDetailView.moreKey,
              tooltip: '더보기',
              onPressed: onMore,
            ),
          ],
        ),
        if (post.isNotice || title.isNotEmpty)
          Row(
            spacing: AppSpacing.x2,
            children: [
              if (post.isNotice) const _NoticeTag(),
              if (title.isNotEmpty)
                Expanded(
                  child: Text(
                    title,
                    style: textStyles.title1Bold.copyWith(
                      color: colors.labelNormal,
                    ),
                  ),
                ),
            ],
          ),
        Text(
          post.body,
          style: textStyles.body1Medium.copyWith(color: colors.labelNormal),
        ),
        for (final (index, image) in post.images.indexed)
          ZoomablePhoto(
            photos: [for (final image in post.images) NetworkImage(image.url)],
            index: index,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: Container(
                height: _photoHeight,
                color: colors.raisedSurface,
                child: Image.network(
                  image.url,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox(),
                ),
              ),
            ),
          ),
        for (final url in post.linkUrls)
          _AttachmentRow(
            icon: AppIcons.link,
            label: url,
            onTap: () => onOpenLink(url),
          ),
        for (final file in post.attachments)
          _AttachmentRow(
            icon: AppIcons.clip,
            label: file.fileName,
            onTap: switch (file.url) {
              final url? => () => onOpenLink(url),
              null => null,
            },
          ),
        Text(
          '공감 ${post.reactionCount}   댓글 $commentCount',
          key: FeedPostDetailView.countsKey,
          style: textStyles.caption1Medium.copyWith(color: colors.labelNeutral),
        ),
      ],
    );
  }
}

/// 공지 태그 (Figma TagRound 공지: 주 색 바탕).
class _NoticeTag extends StatelessWidget {
  const _NoticeTag();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.actionFill,
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.x2,
          vertical: AppSpacing.x0_5,
        ),
        child: Text(
          '공지',
          style: context.textStyles.caption1SemiBold.copyWith(
            color: colors.actionForeground,
          ),
        ),
      ),
    );
  }
}

/// 링크·파일 한 줄. 누르면 앱 밖에서 연다.
class _AttachmentRow extends StatelessWidget {
  const _AttachmentRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final AppIcons icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Material(
      type: MaterialType.transparency,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: colors.lineNeutral),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.x3_5,
            vertical: AppSpacing.x3,
          ),
          child: Row(
            spacing: AppSpacing.x2,
            children: [
              AppIcon(icon, size: 16, color: colors.labelNeutral),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textStyles.caption1Regular.copyWith(
                    color: colors.labelNeutral,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 댓글 한 줄 (Figma `Feed Tab` 댓글): 사진, 이름, 시간, 더보기, 내용.
class _CommentRow extends StatelessWidget {
  const _CommentRow({
    super.key,
    required this.comment,
    required this.now,
    required this.onMore,
  });

  final FeedComment comment;
  final DateTime now;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.x4,
        vertical: AppSpacing.x3_5,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.x2_5,
        children: [
          Row(
            spacing: AppSpacing.x2_5,
            children: [
              _Avatar(url: comment.author.profileImageUrl),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.x1,
                  children: [
                    Text(
                      comment.author.nickname,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textStyles.body1Medium.copyWith(
                        color: colors.labelNormal,
                      ),
                    ),
                    Text(
                      formatRelativeTime(comment.createdAt, now),
                      style: textStyles.caption1Regular.copyWith(
                        color: colors.labelNeutral,
                      ),
                    ),
                  ],
                ),
              ),
              _MoreButton(
                key: FeedPostDetailView.commentMoreKey(comment.commentId),
                tooltip: '댓글 더보기',
                onPressed: onMore,
              ),
            ],
          ),
          Text(
            comment.body,
            style: textStyles.caption1Medium.copyWith(
              color: colors.labelNormal,
            ),
          ),
        ],
      ),
    );
  }
}

/// 가로 점 3개 더보기 (Figma 24). 세로 점 3개인 AppIcons.more를 눕혀 쓴다 (피드 카드와 같다).
class _MoreButton extends StatelessWidget {
  const _MoreButton({
    super.key,
    required this.tooltip,
    required this.onPressed,
  });

  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => AppIconButton(
    icon: RotatedBox(
      quarterTurns: 1,
      child: AppIcon(AppIcons.more, color: context.colors.labelNeutral),
    ),
    tooltip: tooltip,
    onPressed: onPressed,
  );
}

/// 글쓴이 사진 (32). 없으면 회색 원.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.url});

  final String? url;

  static const _size = 32.0; // Figma: 프로필

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    return Container(
      width: _size,
      height: _size,
      decoration: BoxDecoration(
        color: context.colors.fillStrong,
        shape: BoxShape.circle,
        image: url == null
            ? null
            : DecorationImage(
                image: thumbnailImage(context, NetworkImage(url), _size),
                fit: BoxFit.cover,
              ),
      ),
    );
  }
}

class _CommentsRetry extends StatelessWidget {
  const _CommentsRetry({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.x4),
    child: Column(
      spacing: AppSpacing.x2,
      children: [
        Text(
          '댓글을 불러오지 못했어요.',
          style: context.textStyles.caption1Regular.copyWith(
            color: context.colors.labelAlternative,
          ),
        ),
        AppButton(
          label: '다시 시도',
          variant: AppButtonVariant.weak,
          size: AppButtonSize.medium,
          onPressed: onRetry,
        ),
      ],
    ),
  );
}

/// 아래 댓글 입력 바 (Figma `댓글 입력 바`): 입력칸 + 등록. 공백만 있거나 보내는 중이면 등록이 꺼진다.
class _CommentInputBar extends StatelessWidget {
  const _CommentInputBar({
    required this.controller,
    required this.sending,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: context.colors.backgroundNormal,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.x5,
          vertical: AppSpacing.x1_5,
        ),
        child: Row(
          spacing: AppSpacing.x2,
          children: [
            Expanded(
              child: AppTextField(
                key: FeedPostDetailView.commentInputKey,
                controller: controller,
                hintText: '댓글을 입력하세요',
                enabled: !sending,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
              ),
            ),
            ValueListenableBuilder(
              valueListenable: controller,
              builder: (context, value, _) => AppButton(
                key: FeedPostDetailView.commentSubmitKey,
                label: '등록',
                size: AppButtonSize.compactLarge,
                loading: sending,
                onPressed: value.text.trim().isEmpty || sending ? null : onSend,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
