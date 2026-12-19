import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../view_models/recruit_post_list_view_model.dart';
import '../view_models/recruit_recent_searches_view_model.dart';
import '../widgets/recruit_results_pane.dart';

/// 하단 탭 팀 모집 첫 화면 (Figma `팀 모집 탭-공고목록` 1946:17693).
/// 상단 바(검색) → 필터 줄 → 공고·팀 탭 → 목록.
class RecruitmentListView extends ConsumerWidget {
  const RecruitmentListView({
    super.key,
    this.onSearch,
    this.onOpenFavorites,
    this.onOpenPost,
    this.bandInquiryAction,
    this.onOpenBand,
  });

  /// 검색 아이콘. null이면 아이콘이 없다.
  final VoidCallback? onSearch;

  /// 저장(찜) 아이콘 → 저장한 공고 (Figma 1946:17693 오른쪽 위). null이면 아이콘이 없다.
  final VoidCallback? onOpenFavorites;

  /// 공고 카드를 누르면 공고 ID를 넘긴다. null이면 카드를 눌러도 아무것도 하지 않는다.
  final ValueChanged<int>? onOpenPost;
  final Widget Function(int bandId)? bandInquiryAction;

  /// 팀을 누르면 그 밴드의 프로필을 연다. null이면 눌리지 않는다.
  final ValueChanged<int>? onOpenBand;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 최근 검색어를 이 탭이 살아 있는 동안 붙잡아 둔다(검색 화면을 닫아도 남게).
    ref.listen(recruitRecentSearchesProvider, (_, _) {});
    final onSearch = this.onSearch;
    final onOpenFavorites = this.onOpenFavorites;
    return Scaffold(
      appBar: AppTopBar(
        title: '팀 모집',
        trailing: onSearch == null && onOpenFavorites == null
            ? null
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (onSearch != null)
                    AppIconButton(
                      key: const ValueKey('recruitList_search'),
                      icon: const AppIcon(AppIcons.search),
                      tooltip: '검색',
                      onPressed: onSearch,
                    ),
                  if (onOpenFavorites != null)
                    AppIconButton(
                      key: const ValueKey('recruitList_favorites'),
                      icon: const AppIcon(AppIcons.bookmarkLine),
                      tooltip: '저장한 공고',
                      onPressed: onOpenFavorites,
                    ),
                ],
              ),
      ),
      body: SafeArea(
        top: false,
        child: RecruitResultsPane(
          mode: RecruitPostListMode.browse,
          onOpenPost: onOpenPost,
          bandInquiryAction: bandInquiryAction,
          onOpenBand: onOpenBand,
        ),
      ),
    );
  }
}
