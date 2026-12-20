import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/utils/date_format.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_list_row.dart';
import '../../../../shared/widgets/home/home_show_card_small.dart';
import '../../../recruitments/models/recruit_post_summary.dart';
import '../view_models/home_recruiting_view_model.dart';

/// 홈 `지금 팀을 모집 중인 공연` (Figma 1371:7389). 제목 줄 + 가로로 넘기는 공고 카드.
///
/// 공고가 없거나 읽는 중·실패면 아무것도 그리지 않는다(명세: 공고가 없으면 섹션 숨김).
/// 이 섹션은 경로를 모르고, 이동은 [onOpenPost]·[onSeeAll]로 넘긴다.
class HomeRecruitingSection extends ConsumerStatefulWidget {
  const HomeRecruitingSection({
    super.key,
    required this.onSeeAll,
    this.onOpenPost,
    this.isActive = true,
    this.hasConcerts = true,
  });

  /// 제목 줄(오른쪽 화살표). 팀 모집 탭으로 간다.
  final VoidCallback onSeeAll;

  /// 카드를 누르면 공고 상세를 연다. null이면 카드가 눌리지 않는다(상세 화면이 앱에 아직 없을 때).
  final void Function(int recruitPostId)? onOpenPost;

  /// 홈이 지금 보이는 화면이다. 다른 탭·화면에서 홈으로 돌아오면(false → true) 다시 읽어
  /// 그사이 올리거나 마감·삭제한 공고를 반영한다.
  final bool isActive;
  final bool hasConcerts;

  static const seeAllKey = ValueKey('homeRecruiting_seeAll');
  static ValueKey<String> cardKey(int recruitPostId) =>
      ValueKey('homeRecruiting_card_$recruitPostId');

  @override
  ConsumerState<HomeRecruitingSection> createState() =>
      _HomeRecruitingSectionState();
}

class _HomeRecruitingSectionState extends ConsumerState<HomeRecruitingSection> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // 홈 탭은 다른 탭에 가도 남아 있어, 앱으로 돌아올 때 마감·새 공고를 다시 읽는다.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (widget.isActive) {
          ref.read(homeRecruitingProvider.notifier).refresh();
        }
      },
    );
  }

  @override
  void didUpdateWidget(HomeRecruitingSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) {
      // 빌드 중에는 상태를 바꿀 수 없어 이번 프레임이 끝난 뒤 읽는다.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.isActive) {
          ref.read(homeRecruitingProvider.notifier).refresh();
        }
      });
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(homeRecruitingProvider);
    if (!state.visible) return const SizedBox.shrink();
    final onOpenPost = widget.onOpenPost;
    // 위 간격도 섹션이 가진다. 섹션을 숨기면 간격도 같이 사라진다.
    return Padding(
      // Figma: 위 카드와 28 → 24
      padding: const EdgeInsets.only(top: AppSpacing.x6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.x4,
        children: [
          // Figma ListRow는 왼쪽 20·오른쪽 10이고 AppListRow는 양쪽 10이라 왼쪽만 더 띄운다.
          Padding(
            padding: const EdgeInsets.only(left: AppSpacing.x2_5),
            child: AppListRow(
              key: HomeRecruitingSection.seeAllKey,
              title: widget.hasConcerts ? '지금 팀을 모집 중인 공연' : '새로 등록된 공고',
              // Figma arrow16은 오른쪽 화살표다. 왼쪽 화살표 아이콘을 뒤집어 쓴다 (HomeListRow와 같다).
              trailing: Transform.flip(
                flipX: true,
                child: AppIcon(
                  AppIcons.chevronLeft,
                  size: _arrowSize,
                  color: context.colors.labelAlternative,
                ),
              ),
              onTap: widget.onSeeAll,
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              // Figma: 9 → 8
              spacing: AppSpacing.x2,
              children: [
                for (final post in state.posts)
                  HomeShowCardSmall(
                    key: HomeRecruitingSection.cardKey(post.recruitPostId),
                    title: post.title,
                    details: _details(post),
                    image: switch (post.posterImageUrl) {
                      final url? => NetworkImage(url),
                      null => null,
                    },
                    onTap: onOpenPost == null
                        ? null
                        : () => onOpenPost(post.recruitPostId),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static const _arrowSize = 16.0; // Figma: arrow16

  /// Figma `10.12(월) · 1팀 남음`. 날짜를 모르거나 모집이 다 찼으면 그 글자만 뺀다.
  /// 맨 아래 `팀당 약 20만원`은 목록 응답에 대관비가 없어 그리지 않는다.
  static List<String> _details(RecruitPostSummary post) => [
    ?formatLocalMonthDay(post.performDate),
    if (post.remainingTeamCount > 0) '${post.remainingTeamCount}팀 남음',
  ];
}
