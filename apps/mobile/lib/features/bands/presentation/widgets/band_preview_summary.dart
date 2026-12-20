import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_tag.dart';
import '../../../../shared/widgets/thumbnail_image.dart';
import '../../models/band_preview.dart';

/// 방 코드로 찾은 밴드 요약 (Figma `BandInfo`, 확인 시트 `2216:139970`·합류 완료 팝업 `2216:139522`).
/// 사진·이름·대표자·태그(장르, 연주 기간) 한 줄과 아래 소개.
/// 대표자가 없으면(프로필 만들기 전) 그 줄을, 소개가 비었으면 소개 칸을 숨긴다.
class BandPreviewSummary extends StatelessWidget {
  const BandPreviewSummary({
    super.key,
    required this.band,
    this.showIntroduction = true,
  });

  final BandPreview band;

  /// 소개 칸을 보일지. 합류 완료 팝업은 Figma에 소개가 없어 끈다.
  final bool showIntroduction;

  static const _avatarSize = 83.0; // Figma: 밴드 사진 지름

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final imageUrl = band.profileImageUrl;
    final leader = band.leaderNickname;
    final tags = [
      if (band.genres.isNotEmpty) band.genres.join('/'),
      ?band.careerLevel,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x5,
      children: [
        Row(
          spacing: AppSpacing.x2_5,
          children: [
            ClipOval(
              child: SizedBox.square(
                dimension: _avatarSize,
                child: ColoredBox(
                  color: colors.fillStrong,
                  child: imageUrl == null
                      ? null
                      : Image(
                          image: thumbnailImage(
                            context,
                            NetworkImage(imageUrl),
                            _avatarSize,
                          ),
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              const SizedBox.expand(),
                        ),
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.x1_5,
                children: [
                  Text(
                    band.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textStyles.title2Bold.copyWith(
                      color: colors.labelNormal,
                    ),
                  ),
                  if (leader != null)
                    Row(
                      spacing: AppSpacing.x1_5,
                      children: [
                        Text(
                          '대표자',
                          style: textStyles.body1Medium.copyWith(
                            color: colors.labelNormal,
                          ),
                        ),
                        Flexible(
                          child: Text(
                            leader,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textStyles.body1Medium.copyWith(
                              color: colors.labelNormal,
                            ),
                          ),
                        ),
                      ],
                    ),
                  if (tags.isNotEmpty)
                    Wrap(
                      spacing: AppSpacing.x1_5,
                      runSpacing: AppSpacing.x1_5,
                      children: [
                        for (final tag in tags)
                          AppRoundTag(label: tag, size: AppRoundTagSize.small),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
        if (showIntroduction && band.introduction.isNotEmpty)
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.fillStrong,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.x3_5),
              child: Text(
                band.introduction,
                style: textStyles.body1Regular.copyWith(
                  color: colors.labelNormal,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
