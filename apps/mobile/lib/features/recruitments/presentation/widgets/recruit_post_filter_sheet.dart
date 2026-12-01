import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../../shared/widgets/app_chip_group.dart';
import '../../../../shared/widgets/app_selection_controls.dart';
import '../../models/recruit_post_filter.dart';
import '../../models/recruit_post_options.dart';
import '../providers/recruit_post_providers.dart';

/// 공고 목록 필터 시트(Figma `필터` 1770:20012)를 띄운다.
/// `공고 N개 보기`를 누르면 고른 조건을, 그냥 닫으면 null을 돌려준다.
Future<RecruitPostFilter?> showRecruitPostFilterSheet(
  BuildContext context, {
  required RecruitPostFilter filter,
}) => showAppBottomSheet<RecruitPostFilter>(
  context,
  scrollable: true,
  builder: (_) => RecruitPostFilterSheet(initial: filter),
);

/// 공연 지역·연주 장르·연주 기간·마감 숨기기를 고른다. 고르는 값은 시트 안에만 두고,
/// `공고 N개 보기`를 눌러야 목록에 반영한다.
class RecruitPostFilterSheet extends ConsumerStatefulWidget {
  const RecruitPostFilterSheet({super.key, required this.initial});

  final RecruitPostFilter initial;

  @override
  ConsumerState<RecruitPostFilterSheet> createState() =>
      _RecruitPostFilterSheetState();
}

class _RecruitPostFilterSheetState
    extends ConsumerState<RecruitPostFilterSheet> {
  late RecruitPostFilter _filter = widget.initial;
  int? _lastCount;

  /// Figma 연주 기간 칩. `전체`는 조건 없음이고, 무관 공고는 서버가 늘 함께 준다.
  static const _careerLevels = [
    RecruitCareerLevel.under1Year,
    RecruitCareerLevel.oneToThreeYears,
    RecruitCareerLevel.over3Years,
  ];

  void _toggleGenre(RecruitGenre genre) {
    final genres = {..._filter.genres};
    if (!genres.remove(genre)) genres.add(genre);
    setState(() => _filter = _filter.copyWith(genres: genres));
  }

  void _toggleCareerLevel(RecruitCareerLevel level) {
    final levels = {..._filter.careerLevels};
    if (!levels.remove(level)) levels.add(level);
    setState(() => _filter = _filter.copyWith(careerLevels: levels));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final regions = ref.watch(recruitRegionsProvider);
    // 조건을 바꾸는 동안은 직전 개수를 두어 버튼 글자가 깜빡이지 않게 한다.
    final count = _lastCount =
        ref.watch(recruitPostCountProvider(_filter)).value ?? _lastCount;

    Widget title(String text, {String? hint, bool hintBelow = false}) {
      final heading = Text(
        text,
        style: textStyles.title2SemiBold.copyWith(color: colors.labelNormal),
      );
      if (hint == null) return heading;
      final hintText = Text(
        hint,
        style: textStyles.caption1Regular.copyWith(
          color: colors.labelAlternative,
        ),
      );
      return hintBelow
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.x1_5,
              children: [heading, hintText],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              spacing: AppSpacing.x2,
              children: [heading, hintText],
            );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x5,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.x2,
          children: [
            title('공연 지역'),
            switch (regions) {
              AsyncData(:final value) => AppChipGroup(
                labels: ['전체', for (final region in value) region.name],
                selectedIndexes: {
                  _filter.region == null
                      ? 0
                      : value.indexOf(_filter.region!) + 1,
                },
                onTap: (index) => setState(
                  () => _filter = _filter.copyWith(
                    region: () => index == 0 ? null : value[index - 1],
                  ),
                ),
              ),
              AsyncError() => Align(
                alignment: Alignment.centerLeft,
                child: AppButton(
                  key: const ValueKey('recruitFilter_regionsRetry'),
                  label: '지역 다시 불러오기',
                  onPressed: () => ref.invalidate(recruitRegionsProvider),
                  variant: AppButtonVariant.weak,
                  size: AppButtonSize.medium,
                ),
              ),
              _ => const Padding(
                padding: EdgeInsets.all(AppSpacing.x2),
                child: LoadingView(),
              ),
            },
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.x2,
          children: [
            title('연주 장르', hint: '여러 개 선택'),
            AppChipGroup(
              labels: [for (final genre in RecruitGenre.values) genre.label],
              selectedIndexes: {
                for (final (i, genre) in RecruitGenre.values.indexed)
                  if (_filter.genres.contains(genre)) i,
              },
              onTap: (index) => _toggleGenre(RecruitGenre.values[index]),
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.x2,
          children: [
            title('연주 기간', hint: '주최 팀이 원하는 팀의 연주 기간이에요', hintBelow: true),
            AppChipGroup(
              labels: ['전체', for (final level in _careerLevels) level.label],
              selectedIndexes: {
                if (_filter.careerLevels.isEmpty) 0,
                for (final (i, level) in _careerLevels.indexed)
                  if (_filter.careerLevels.contains(level)) i + 1,
              },
              onTap: (index) => index == 0
                  ? setState(
                      () => _filter = _filter.copyWith(careerLevels: const {}),
                    )
                  : _toggleCareerLevel(_careerLevels[index - 1]),
            ),
          ],
        ),
        Row(
          children: [
            AppCheckbox(
              checked: _filter.hideClosed,
              semanticLabel: '마감된 공고 숨기기',
              onChanged: (value) =>
                  setState(() => _filter = _filter.copyWith(hideClosed: value)),
            ),
            Text(
              '마감된 공고 숨기기',
              style: textStyles.body1Regular.copyWith(
                color: colors.labelAlternative,
              ),
            ),
          ],
        ),
        Row(
          spacing: AppSpacing.x2,
          children: [
            Expanded(
              child: AppButton(
                key: const ValueKey('recruitFilter_reset'),
                label: '초기화',
                onPressed: () =>
                    setState(() => _filter = _filter.clearFilters()),
                variant: AppButtonVariant.weak,
              ),
            ),
            // Figma: 초기화(117)와 보기(218) 폭 비율.
            Expanded(
              flex: 2,
              child: AppButton(
                key: const ValueKey('recruitFilter_apply'),
                label: count == null ? '공고 보기' : '공고 $count개 보기',
                onPressed: () => Navigator.of(context).pop(_filter),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
