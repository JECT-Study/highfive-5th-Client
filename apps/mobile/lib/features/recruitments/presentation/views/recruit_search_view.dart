import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_component_tokens.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../view_models/recruit_post_list_view_model.dart';
import '../view_models/recruit_recent_searches_view_model.dart';
import '../widgets/recruit_results_pane.dart';

/// 팀 모집 검색 (Figma `팀모집-검색` 1946:17714 · `팀모집-검색결과` 1946:17725).
/// 검색 전에는 최근 검색어, 검색하면 팀 모집 탭과 같은 필터·탭·목록을 보인다.
class RecruitSearchView extends ConsumerStatefulWidget {
  const RecruitSearchView({
    super.key,
    required this.onBack,
    this.onOpenPost,
    this.bandInquiryAction,
    this.onOpenBand,
  });

  final VoidCallback onBack;

  /// 공고 카드를 누르면 공고 ID를 넘긴다. null이면 카드를 눌러도 아무것도 하지 않는다.
  final ValueChanged<int>? onOpenPost;
  final Widget Function(int bandId)? bandInquiryAction;

  /// 팀을 누르면 그 밴드의 프로필을 연다. null이면 눌리지 않는다.
  final ValueChanged<int>? onOpenBand;

  @override
  ConsumerState<RecruitSearchView> createState() => _RecruitSearchViewState();
}

class _RecruitSearchViewState extends ConsumerState<RecruitSearchView> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  static final _provider = recruitPostListProvider(RecruitPostListMode.search);

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
    // 들어오자마자 입력할 수 있게 한다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _search(String keyword) {
    final trimmed = keyword.trim();
    if (trimmed.isEmpty) return;
    if (_controller.text != trimmed) _controller.text = trimmed;
    ref.read(recruitRecentSearchesProvider.notifier).add(trimmed);
    ref.read(_provider.notifier).search(trimmed);
    _focusNode.unfocus();
  }

  void _clear() {
    _controller.clear();
    ref.read(_provider.notifier).search('');
    _focusNode.requestFocus();
  }

  /// 검색 결과 없음의 `다른 키워드로 검색하기`: 입력창으로 돌아가 지금 글자를 고른다.
  void _searchAgain() {
    _controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _controller.text.length,
    );
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    // 결과를 보는 동안에도 최근 검색어를 붙잡아 둔다(지우기로 돌아오면 다시 보이게).
    ref.listen(recruitRecentSearchesProvider, (_, _) {});
    final status = ref.watch(_provider.select((state) => state.status));
    return Scaffold(
      appBar: _SearchTopBar(
        onBack: widget.onBack,
        field: AppTextField(
          key: const ValueKey('recruitSearch_field'),
          controller: _controller,
          focusNode: _focusNode,
          hintText: '공연 제목이나 밴드 이름 검색',
          textInputAction: TextInputAction.search,
          onSubmitted: _search,
          suffix: _controller.text.isEmpty
              ? null
              : AppIconButton(
                  key: const ValueKey('recruitSearch_clear'),
                  icon: const AppIcon(AppIcons.closeCircle, size: 20),
                  tooltip: '검색어 지우기',
                  onPressed: _clear,
                ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: status == RecruitPostListStatus.idle
            ? _RecentSearches(onSelected: _search)
            : RecruitResultsPane(
                mode: RecruitPostListMode.search,
                onSearchAgain: _searchAgain,
                onOpenPost: widget.onOpenPost,
                bandInquiryAction: widget.bandInquiryAction,
                onOpenBand: widget.onOpenBand,
              ),
      ),
    );
  }
}

/// Figma `Top` 팀모집검색: 뒤로 가기 + 입력창.
class _SearchTopBar extends StatelessWidget implements PreferredSizeWidget {
  const _SearchTopBar({required this.onBack, required this.field});

  final VoidCallback onBack;
  final Widget field;

  @override
  Size get preferredSize => const Size.fromHeight(AppTopBarTokens.height);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.colors.backgroundNormal,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: AppTopBarTokens.height,
          child: Padding(
            padding: const EdgeInsets.only(
              left: AppTopBarTokens.paddingX,
              right: AppSpacing.x5,
            ),
            child: Row(
              spacing: AppSpacing.x2_5,
              children: [
                AppIconButton(
                  key: const ValueKey('recruitSearch_back'),
                  icon: const AppIcon(AppIcons.arrowBack),
                  tooltip: '뒤로 가기',
                  onPressed: onBack,
                ),
                Expanded(child: field),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 최근 검색어 묶음. 없으면 아무것도 보이지 않는다.
class _RecentSearches extends ConsumerWidget {
  const _RecentSearches({required this.onSelected});

  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final keywords = ref.watch(recruitRecentSearchesProvider);
    if (keywords.isEmpty) return const SizedBox.shrink();
    final colors = context.colors;
    final textStyles = context.textStyles;
    final viewModel = ref.read(recruitRecentSearchesProvider.notifier);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.x5,
        AppSpacing.x3,
        AppSpacing.x5,
        AppSpacing.x5,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.x2_5,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '최근 검색어',
                  style: textStyles.title2Bold.copyWith(
                    color: colors.labelStrong,
                  ),
                ),
              ),
              TextButton(
                key: const ValueKey('recruitSearch_clearRecent'),
                onPressed: viewModel.clear,
                child: Text(
                  '전체 삭제',
                  style: textStyles.caption1Regular.copyWith(
                    color: colors.labelAlternative,
                  ),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: AppSpacing.x2,
            runSpacing: AppSpacing.x2,
            children: [
              for (final keyword in keywords)
                _RecentChip(
                  key: ValueKey('recruitSearch_recent_$keyword'),
                  keyword: keyword,
                  onTap: () => onSelected(keyword),
                  onRemove: () => viewModel.remove(keyword),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Figma `Chip` + SuffixIcon(Cancle16): 글자를 누르면 다시 검색, ✕를 누르면 지운다.
class _RecentChip extends StatelessWidget {
  const _RecentChip({
    super.key,
    required this.keyword,
    required this.onTap,
    required this.onRemove,
  });

  final String keyword;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  static const _removeIconSize = 16.0; // Figma: Cancle16

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Material(
      color: colors.backgroundNormal,
      // AppChip 선택 전과 같은 테두리.
      shape: StadiumBorder(side: BorderSide(color: colors.lineStrong)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.only(left: AppSpacing.x3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.x0_5,
            children: [
              Flexible(
                child: Text(
                  keyword,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textStyles.body1Regular.copyWith(
                    color: colors.labelNormal,
                  ),
                ),
              ),
              Semantics(
                button: true,
                label: '$keyword 지우기',
                child: InkWell(
                  key: ValueKey('recruitSearch_remove_$keyword'),
                  onTap: onRemove,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.x1,
                      AppSpacing.x2_5,
                      AppSpacing.x3,
                      AppSpacing.x2_5,
                    ),
                    child: AppIcon(
                      AppIcons.close,
                      size: _removeIconSize,
                      color: colors.labelNormal,
                    ),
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
