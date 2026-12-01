import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_tab_list.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/empty_view.dart';
import '../view_models/recruit_post_list_view_model.dart';
import '../widgets/recruit_post_filter_bar.dart';
import '../widgets/recruit_post_filter_sheet.dart';
import '../widgets/recruit_post_list_body.dart';

/// 하단 탭 팀 모집 첫 화면 (Figma `팀 모집 탭-공고목록` 1946:17693).
/// 상단 바(검색) → 필터 줄 → 공고·팀 탭 → 목록.
class RecruitmentListView extends ConsumerStatefulWidget {
  const RecruitmentListView({super.key, this.onSearch});

  /// 검색 아이콘. null이면 아이콘이 없다.
  final VoidCallback? onSearch;

  @override
  ConsumerState<RecruitmentListView> createState() =>
      _RecruitmentListViewState();
}

class _RecruitmentListViewState extends ConsumerState<RecruitmentListView> {
  /// 0 = 공고, 1 = 팀.
  int _tab = 0;

  static final _provider = recruitPostListProvider(RecruitPostListMode.browse);

  Future<void> _openFilter() async {
    final filter = await showRecruitPostFilterSheet(
      context,
      filter: ref.read(_provider).filter,
    );
    if (filter == null || !mounted) return;
    ref.read(_provider.notifier).applyFilter(filter);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(_provider);
    final onSearch = widget.onSearch;
    return Scaffold(
      appBar: AppTopBar(
        title: '팀 모집',
        trailing: onSearch == null
            ? null
            : AppIconButton(
                key: const ValueKey('recruitList_search'),
                icon: const AppIcon(AppIcons.search),
                tooltip: '검색',
                onPressed: onSearch,
              ),
      ),
      body: Column(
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
              '팀',
            ],
            selectedIndex: _tab,
            onSelected: (index) => setState(() => _tab = index),
          ),
          Expanded(
            child: _tab == 0
                ? const RecruitPostListBody(mode: RecruitPostListMode.browse)
                : const EmptyView(message: '팀 목록을 준비하고 있어요.'),
          ),
        ],
      ),
    );
  }
}
