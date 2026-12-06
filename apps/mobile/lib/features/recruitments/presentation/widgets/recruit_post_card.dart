import 'package:flutter/material.dart';

import '../../../../shared/widgets/app_tag.dart';
import '../../../../shared/widgets/list/show_list_item.dart';
import '../../models/recruit_post_summary.dart';

/// 공고 카드 한 장 (Figma `List`). 팀 모집 탭·검색 결과·저장한 공고가 같이 쓴다.
class RecruitPostCard extends StatelessWidget {
  const RecruitPostCard({
    super.key,
    required this.post,
    required this.today,
    required this.onFavorite,
    this.onTap,
  });

  final RecruitPostSummary post;
  final DateTime today;
  final VoidCallback onFavorite;

  /// 카드를 누를 때 (공고 상세). null이면 눌리지 않는다.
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
          (label: '마감', style: AppTagStyle.neutral)
        else if (daysLeft != null)
          (
            label: daysLeft == 0 ? 'D-DAY' : 'D-$daysLeft',
            style: AppTagStyle.outlined,
          ),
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
