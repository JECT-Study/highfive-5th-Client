import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/utils/date_format.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/photo_viewer.dart';
import '../../../../shared/widgets/show/show_meta_text.dart';
import '../../../../shared/widgets/thumbnail_image.dart';
import '../../models/feed_post.dart';
import '../../models/feed_post_draft.dart';

/// 피드 글 카드 (Figma 3104:58680·58833, QA).
///
/// 회색 채움 카드. 글쓴이 · `10분 전 · 전체`(우리 팀 글은 `1일 전 · 소음공장 팀만`), 대표 사진 1장,
/// (있으면) 제목, 본문, 하트 수·`댓글 N`.
/// 제목은 선택 입력이라 쓴 글에만 본문 위에 보인다.
/// 사진이 여러 장이어도 명세대로 대표(첫 번째) 1장만 보인다.
class FeedPostCard extends StatelessWidget {
  const FeedPostCard({
    super.key,
    required this.post,
    required this.now,
    this.reacting = false,
    this.onReact,
    this.onMore,
    this.onTap,
  });

  final FeedPost post;

  /// 글 시간 기준 시각.
  final DateTime now;

  /// 하트 요청 중. 버튼이 눌리지 않는다.
  final bool reacting;
  final VoidCallback? onReact;

  /// 더보기(점 3개). 내 글은 관리, 남의 글은 신고. null이면 보이지 않는다.
  final VoidCallback? onMore;
  final VoidCallback? onTap;

  static const reactionKey = ValueKey('feedPostCard_reaction');

  static const _profileSize = 32.0; // Figma: 글쓴이 사진
  static const _imageHeight = 100.0; // Figma 3104:58680: 첨부 사진 높이
  static const _reactionIconSize = 16.0; // Figma: 하트

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final profile = post.author.profileImageUrl;
    final photo = post.thumbnailUrl;
    final details = [
      formatRelativeTime(post.createdAt, now),
      switch (post.visibility) {
        FeedVisibility.all => '전체',
        FeedVisibility.team when post.bands.isNotEmpty =>
          '${post.bands.map((band) => band.name).join(', ')} 팀만',
        FeedVisibility.team => '우리 팀',
      },
    ];

    return Material(
      color: colors.fillStrong,
      borderRadius: BorderRadius.circular(AppRadius.md),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.x4,
            AppSpacing.x3_5,
            AppSpacing.x1_5,
            AppSpacing.x3_5,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.x2_5,
            children: [
              Row(
                spacing: AppSpacing.x2_5,
                children: [
                  Container(
                    width: _profileSize,
                    height: _profileSize,
                    decoration: BoxDecoration(
                      color: colors.fillStrong,
                      shape: BoxShape.circle,
                      image: profile == null
                          ? null
                          : DecorationImage(
                              image: thumbnailImage(
                                context,
                                NetworkImage(profile),
                                _profileSize,
                              ),
                              fit: BoxFit.cover,
                            ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: AppSpacing.x1,
                      children: [
                        Text(
                          post.author.nickname,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textStyles.body1Medium.copyWith(
                            color: colors.labelNormal,
                          ),
                        ),
                        ShowMetaText(details),
                      ],
                    ),
                  ),
                  if (onMore case final onMore?)
                    AppIconButton(
                      icon: AppIcon(
                        AppIcons.moreHorizontal,
                        color: colors.labelNormal,
                      ),
                      tooltip: '더보기',
                      onPressed: onMore,
                    )
                  else
                    const SizedBox(height: AppIconButton.extent),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.x2_5),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.x2_5,
                  children: [
                    if (photo != null)
                      ZoomablePhoto(
                        photos: [NetworkImage(photo)],
                        child: ClipRRect(
                          key: const ValueKey('feedPostCard_photo'),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          child: Container(
                            height: _imageHeight,
                            color: colors.fillEmphasis,
                            child: Image.network(
                              photo,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const SizedBox(),
                            ),
                          ),
                        ),
                      ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpacing.x1,
                      children: [
                        if (post.title.trim().isNotEmpty)
                          Text(
                            post.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textStyles.body1SemiBold.copyWith(
                              color: colors.labelNormal,
                            ),
                          ),
                        Text(
                          post.body,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: textStyles.body1Medium.copyWith(
                            color: colors.labelNormal,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      spacing: AppSpacing.x3,
                      children: [
                        _ReactionButton(
                          key: reactionKey,
                          reacted: post.reacted,
                          count: post.reactionCount,
                          onPressed: reacting ? null : onReact,
                        ),
                        // Figma: 아이콘 없이 '댓글'과 수.
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '댓글 ',
                                style: textStyles.caption1Medium,
                              ),
                              TextSpan(
                                text: '${post.commentCount}',
                                style: textStyles.tag2,
                              ),
                            ],
                          ),
                          style: TextStyle(color: colors.labelSupporting),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 하트 버튼과 수. 누르는 영역은 숫자까지 포함한다.
class _ReactionButton extends StatelessWidget {
  const _ReactionButton({
    super.key,
    required this.reacted,
    required this.count,
    required this.onPressed,
  });

  final bool reacted;
  final int count;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      toggled: reacted,
      enabled: onPressed != null,
      label: '하트 $count',
      onTap: onPressed,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onPressed,
        radius: 20,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.x1),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.x1,
            children: [
              AppIcon(
                reacted ? AppIcons.heartFill : AppIcons.heart,
                size: FeedPostCard._reactionIconSize,
                color: reacted ? colors.labelStrong : colors.labelSupporting,
              ),
              Text(
                '$count',
                style: context.textStyles.tag2.copyWith(
                  color: colors.labelSupporting,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
