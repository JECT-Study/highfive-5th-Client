import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../thumbnail_image.dart';
import 'show_team_avatar.dart';

/// Figma `ProgressCard공고열람` (1954:18824). 목록에서 공고를 열었을 때 모집 현황:
/// 확정된 팀 사진을 겹쳐 보이고, 남은 자리는 점선 원으로 보인다.
class ShowRecruitProgressCard extends StatelessWidget {
  const ShowRecruitProgressCard({
    super.key,
    required this.title,
    required this.teamImages,
    required this.openSlots,
  });

  /// 카드 제목 (예: 3팀 확정, 1팀 더 모집 중).
  final String title;

  /// 확정된 팀마다 하나. 사진이 없으면 null (회색 원).
  final List<ImageProvider?> teamImages;

  /// 남은 자리 수. 점선 원으로 보인다.
  final int openSlots;

  static const _size = 40.0; // Figma: Image 지름
  static const _overlap = 10.0; // Figma: mr -10
  static const _dashedStroke = 2.0; // Figma: border-2 dashed

  /// 원이 너무 많으면 카드를 넘친다. 이만큼만 그린다 (확정 팀을 먼저).
  static const maxCircles = 8;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final filled = teamImages.take(maxCircles).toList();
    final open = (maxCircles - filled.length).clamp(0, openSlots);
    final count = filled.length + open;
    const step = _size - _overlap;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.backgroundNormal,
        border: Border.all(color: colors.labelNormal),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.x3_5,
          vertical: AppSpacing.x5,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.x3_5,
          children: [
            if (count > 0)
              Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: step * (count - 1) + _size,
                  height: _size,
                  // 뒤에 오는 원이 앞 원 위에 겹친다 (Figma 순서).
                  child: Stack(
                    children: [
                      for (final (i, image) in filled.indexed)
                        Positioned(
                          left: step * i,
                          child: Container(
                            width: _size,
                            height: _size,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: colors.fillStrong,
                              image: image == null
                                  ? null
                                  : DecorationImage(
                                      image: thumbnailImage(
                                        context,
                                        image,
                                        _size,
                                      ),
                                      fit: BoxFit.cover,
                                    ),
                            ),
                          ),
                        ),
                      for (var i = 0; i < open; i++)
                        Positioned(
                          left: step * (filled.length + i),
                          child: Container(
                            width: _size,
                            height: _size,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: colors.backgroundAlternative,
                            ),
                            child: CustomPaint(
                              painter: DashedCirclePainter(
                                color: colors.lineStrong,
                                strokeWidth: _dashedStroke,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x2),
              child: Text(
                title,
                style: context.textStyles.title2Bold.copyWith(
                  color: colors.labelNormal,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
