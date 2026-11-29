import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_tag.dart';
import '../../models/band_invite.dart';

/// Figma `BandInfo`: 밴드 사진·이름·대표자·장르와 연주 기간 태그, 아래에 소개.
/// "이 밴드가 맞나요?" 시트(`2216:139970`)와 합류 완료 팝업(`2216:139522`, 소개 없음)에 쓴다.
class BandInviteSummary extends StatelessWidget {
  const BandInviteSummary({
    super.key,
    required this.invite,
    this.showIntroduction = true,
  });

  final BandInvite invite;
  final bool showIntroduction;

  static const _imageSize = 83.0; // Figma: image 원 지름

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final image = switch (invite.profileImageUrl) {
      final url? => NetworkImage(url),
      null => null,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x5,
      children: [
        Row(
          spacing: AppSpacing.x2_5,
          children: [
            Container(
              width: _imageSize,
              height: _imageSize,
              decoration: BoxDecoration(
                color: colors.fillStrong,
                shape: BoxShape.circle,
                image: image == null
                    ? null
                    : DecorationImage(image: image, fit: BoxFit.cover),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.x1_5,
                children: [
                  Text(
                    invite.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textStyles.title2Bold.copyWith(
                      color: colors.labelNormal,
                    ),
                  ),
                  DefaultTextStyle(
                    style: textStyles.body1Medium.copyWith(
                      color: colors.labelNormal,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    child: Row(
                      spacing: AppSpacing.x1_5,
                      children: [
                        const Text('대표자'),
                        Flexible(child: Text(invite.leaderNickname)),
                      ],
                    ),
                  ),
                  Wrap(
                    spacing: AppSpacing.x1_5,
                    runSpacing: AppSpacing.x1_5,
                    children: [
                      for (final label in [
                        ...invite.genreNames,
                        invite.careerLevelName,
                      ])
                        AppRoundTag(label: label, size: AppRoundTagSize.small),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        if (showIntroduction)
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.fillStrong,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.x3_5),
              child: Text(
                invite.introduction,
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
