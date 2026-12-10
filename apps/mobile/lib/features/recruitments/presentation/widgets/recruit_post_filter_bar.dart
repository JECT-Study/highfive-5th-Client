import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_component_tokens.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../models/recruit_post_filter.dart';
import '../../models/recruit_post_options.dart';

/// 목록 위 필터 줄 (Figma `FilterWarp` 1946:17698): 전체 필터 아이콘 → 지역 → 장르 → 연주 기간.
/// 어느 칩을 눌러도 같은 필터 시트를 연다. 고른 조건이 있는 칩은 회색 바탕.
class RecruitPostFilterBar extends StatelessWidget {
  const RecruitPostFilterBar({
    super.key,
    required this.filter,
    required this.onOpenFilter,
  });

  final RecruitPostFilter filter;
  final VoidCallback onOpenFilter;

  static const _chipMaxWidth = 120.0; // Figma: Filter Active 최대 폭, 넘으면 말줄임

  @override
  Widget build(BuildContext context) {
    final region = filter.region;
    // 고른 순서가 아니라 enum 순서(= Figma 칩 순서)로 보인다.
    final genres = [
      for (final genre in RecruitGenre.values)
        if (filter.genres.contains(genre)) genre.label,
    ];
    final levels = [
      for (final level in RecruitCareerLevel.values)
        if (filter.careerLevels.contains(level)) level.label,
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
      child: Row(
        spacing: AppSpacing.x1_5,
        children: [
          _FilterIconChip(selected: filter.hasFilters, onTap: onOpenFilter),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _chipMaxWidth),
            child: AppFilterChip(
              key: const ValueKey('recruitFilter_region'),
              label: region?.name ?? '공연 지역',
              selected: region != null,
              onTap: onOpenFilter,
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _chipMaxWidth),
            child: AppFilterChip(
              key: const ValueKey('recruitFilter_genre'),
              label: genres.isEmpty ? '연주 장르' : genres.join(', '),
              selected: genres.isNotEmpty,
              onTap: onOpenFilter,
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _chipMaxWidth),
            child: AppFilterChip(
              key: const ValueKey('recruitFilter_career'),
              label: levels.isEmpty ? '연주 기간' : levels.join(', '),
              selected: levels.isNotEmpty,
              onTap: onOpenFilter,
            ),
          ),
        ],
      ),
    );
  }
}

/// Figma `Filter` State=Icon/Active: 글자 없이 필터 아이콘만 있는 칩. 전체 필터 시트를 연다.
class _FilterIconChip extends StatelessWidget {
  const _FilterIconChip({required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  static const _iconSize = 20.0; // Figma: filter 아이콘

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      label: '필터',
      child: Material(
        key: const ValueKey('recruitFilter_all'),
        color: selected ? colors.fillStrong : colors.backgroundNormal,
        shape: StadiumBorder(side: BorderSide(color: colors.lineNeutral)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppFilterTokens.paddingX,
              vertical: AppSpacing.x1_5,
            ),
            child: AppIcon(
              AppIcons.filter,
              size: _iconSize,
              color: colors.labelNormal,
            ),
          ),
        ),
      ),
    );
  }
}
