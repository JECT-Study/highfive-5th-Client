import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_tab_list.dart';
import '../view_models/recruit_band_list_view_model.dart';
import '../view_models/recruit_post_list_view_model.dart';
import 'recruit_band_list_body.dart';
import 'recruit_post_filter_bar.dart';
import 'recruit_post_filter_sheet.dart';
import 'recruit_post_list_body.dart';

/// 필터 줄 → 공고·팀 탭 → 목록 (Figma 1946:17693 · 1946:17725).
/// 팀 모집 탭과 검색 결과 화면이 [mode]만 바꿔 같이 쓴다.
class RecruitResultsPane extends ConsumerStatefulWidget {
  const RecruitResultsPane({
    super.key,
    required this.mode,
    this.onSearchAgain,
    this.onOpenPost,
    this.bandInquiryAction,
    this.onOpenBand,
  });

  final RecruitPostListMode mode;

  /// 검색 결과가 없을 때 `다른 키워드로 검색하기`.
  final VoidCallback? onSearchAgain;

  /// 공고 카드를 누르면 공고 ID를 넘긴다. null이면 카드를 눌러도 아무것도 하지 않는다.
  final ValueChanged<int>? onOpenPost;
  final Widget Function(int bandId)? bandInquiryAction;

  /// 팀을 누르면 그 밴드의 프로필을 연다. null이면 눌리지 않는다.
  final ValueChanged<int>? onOpenBand;

  @override
  ConsumerState<RecruitResultsPane> createState() => _RecruitResultsPaneState();
}

class _RecruitResultsPaneState extends ConsumerState<RecruitResultsPane> {
  /// 0 = 공고, 1 = 팀.
  int _tab = 0;

  Future<void> _openFilter() async {
    final provider = recruitPostListProvider(widget.mode);
    final filter = await showRecruitPostFilterSheet(
      context,
      filter: ref.read(provider).filter,
    );
    if (filter == null || !mounted) return;
    ref.read(provider.notifier).applyFilter(filter);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(recruitPostListProvider(widget.mode));
    final bands = ref.watch(recruitBandListProvider(widget.mode));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.x2_5),
        RecruitPostFilterBar(filter: state.filter, onOpenFilter: _openFilter),
        const SizedBox(height: AppSpacing.x2_5),
        AppTabList(
          labels: [
            state.status == RecruitPostListStatus.ready
                ? '공고 ${state.totalCount}'
                : '공고',
            bands.status == RecruitPostListStatus.ready
                ? '팀 ${bands.totalCount}'
                : '팀',
          ],
          selectedIndex: _tab,
          onSelected: (index) => setState(() => _tab = index),
        ),
        Expanded(
          child: _tab == 0
              ? RecruitPostListBody(
                  mode: widget.mode,
                  onSearchAgain: widget.onSearchAgain,
                  onOpenPost: widget.onOpenPost,
                )
              : RecruitBandListBody(
                  bandInquiryAction: widget.bandInquiryAction,
                  onOpenBand: widget.onOpenBand,
                  mode: widget.mode,
                  onSearchAgain: widget.onSearchAgain,
                ),
        ),
      ],
    );
  }
}
