import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/list/show_list_item.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/recruit_band_summary.dart';
import '../providers/recruit_post_providers.dart';
import '../view_models/recruit_band_list_view_model.dart';
import '../view_models/recruit_post_list_view_model.dart';
import 'recruit_empty_state.dart';

/// `팀` 탭 내용: 팀 목록(당겨서 새로고침·끝에서 다음 페이지) 또는 로딩·오류·빈 상태.
/// 팀 카드 Figma가 아직 없어 공고 카드([ShowListItem]) 모양을 빌려 쓴다. 밴드 프로필 화면이 없어 눌리지 않는다.
class RecruitBandListBody extends ConsumerWidget {
  const RecruitBandListBody({
    super.key,
    required this.mode,
    this.onSearchAgain,
    this.bandInquiryAction,
    this.onOpenBand,
  });

  final Widget Function(int bandId)? bandInquiryAction;

  /// 팀을 누르면 그 밴드의 프로필을 연다. null이면 눌리지 않는다.
  final ValueChanged<int>? onOpenBand;

  final RecruitPostListMode mode;

  /// 검색 결과가 없을 때 `다른 키워드로 검색하기`. null이면 버튼이 없다.
  final VoidCallback? onSearchAgain;

  /// 끝에서 이만큼 남으면 다음 페이지를 부른다.
  static const _loadMoreExtent = 300.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = recruitBandListProvider(mode);
    final state = ref.watch(provider);
    final viewModel = ref.read(provider.notifier);
    // 필터 초기화는 공고 탭과 같은 조건을 바꾼다.
    final posts = ref.read(recruitPostListProvider(mode).notifier);

    return switch (state.status) {
      RecruitPostListStatus.idle => const SizedBox.shrink(),
      RecruitPostListStatus.loading => const LoadingView.posterList(),
      RecruitPostListStatus.failed => RecruitEmptyState(
        icon: AppIcons.emptyNoWifi,
        title: '팀을 불러오지 못했어요',
        message: '네트워크 상태를 확인하고\n다시 시도해 주세요.',
        actionLabel: '다시 시도하기',
        actionKey: const ValueKey('recruitBands_retry'),
        actionVariant: AppButtonVariant.weak,
        onAction: viewModel.refresh,
      ),
      RecruitPostListStatus.ready when state.items.isEmpty =>
        state.filter.hasFilters
            ? RecruitEmptyState(
                icon: AppIcons.emptyMenuSearch,
                title: '조건에 맞는 팀이 없어요',
                message: '다른 키워드로 검색하거나\n필터를 변경해 보세요.',
                actionLabel: '필터 초기화',
                actionKey: const ValueKey('recruitBands_clearFilters'),
                onAction: posts.clearFilters,
              )
            : state.filter.keyword.isNotEmpty
            ? RecruitEmptyState(
                icon: AppIcons.emptySearchX,
                title: '해당 키워드의 팀이 없어요',
                message: '다른 키워드로 검색해보세요.',
                actionLabel: onSearchAgain == null ? null : '다른 키워드로 검색하기',
                actionKey: const ValueKey('recruitBands_searchAgain'),
                onAction: onSearchAgain,
              )
            : const RecruitEmptyState(
                icon: AppIcons.emptyMenuSearch,
                title: '아직 등록된 팀이 없어요',
                message: '팀이 생기면\n여기에서 볼 수 있어요.',
              ),
      RecruitPostListStatus.ready => NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification.metrics.extentAfter < _loadMoreExtent) {
            viewModel.loadMore();
          }
          return false;
        },
        child: RefreshIndicator(
          onRefresh: viewModel.refresh,
          child: ListView.separated(
            key: const PageStorageKey('recruitBandList'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.x5,
              AppSpacing.x2_5,
              AppSpacing.x5,
              AppSpacing.x5,
            ),
            itemCount: state.items.length + 1,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.x2_5),
            itemBuilder: (context, index) {
              if (index == state.items.length) {
                return _Footer(state: state, onRetry: viewModel.loadMore);
              }
              final band = state.items[index];
              return Column(
                key: ValueKey('recruitBand_${band.bandId}'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _BandRow(band: band, onOpen: onOpenBand),
                  if (bandInquiryAction case final action?) action(band.bandId),
                ],
              );
            },
          ),
        ),
      ),
    };
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.state, required this.onRetry});

  final RecruitBandListState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (state.loadingMore) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.x4),
        child: LoadingView(),
      );
    }
    if (state.loadMoreFailed) {
      return Center(
        child: AppButton(
          key: const ValueKey('recruitBands_loadMoreRetry'),
          label: '더 불러오기',
          onPressed: onRetry,
          variant: AppButtonVariant.weak,
          size: AppButtonSize.medium,
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

/// 팀 한 줄: 프로필 사진 · 이름 · 지역·연주 기간·팀원 수 · 장르.
class _BandRow extends ConsumerWidget {
  const _BandRow({required this.band, this.onOpen});

  final RecruitBandSummary band;
  final ValueChanged<int>? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 지역 이름은 필터 시트가 쓰는 지역 코드 목록에서 찾는다. 못 찾으면 비운다.
    final regionName = ref
        .watch(recruitRegionsProvider)
        .value
        ?.where((region) => region.code == band.regionCode)
        .firstOrNull
        ?.name;
    final careerLabel = band.careerLabel;
    final imageUrl = band.profileImageUrl;
    return ShowListItem(
      title: band.name,
      poster: imageUrl == null ? null : NetworkImage(imageUrl),
      details: [
        ?regionName,
        if (careerLabel != null) '연주 $careerLabel',
        '팀원 ${band.memberCount}명',
      ],
      tags: [for (final genre in band.genres) genre.label],
      showBookmark: false,
      onTap: switch (onOpen) {
        final open? => () => open(band.bandId),
        null => null,
      },
    );
  }
}
