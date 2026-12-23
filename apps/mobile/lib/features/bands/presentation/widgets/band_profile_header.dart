import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/photo_viewer.dart';
import '../../../../shared/widgets/show/show_meta_text.dart';
import '../../../../shared/widgets/thumbnail_image.dart';
import '../../models/band_profile.dart';
import 'band_invite_share.dart';

/// 합류 코드를 시스템 공유 시트로 보낸다. 코드가 없으면(다른 팀) 아무것도 하지 않는다.
/// [context]는 누른 버튼의 것이다. iPad에서 시트가 그 버튼에 붙는다.
Future<void> shareBandInviteCode(
  BuildContext context,
  WidgetRef ref,
  BandProfile profile,
) =>
    shareBandInvite(context, ref, name: profile.name, code: profile.inviteCode);

/// Figma `Profile`(2216:137737)과 내 밴드의 버튼 줄 `Row`(2292:34218).
///
/// 사진·이름 아래 정보 두 줄은 Figma가 화면마다 다르다.
/// 내 밴드는 `장르` / `연주 기간 · 지역`, 다른 팀은 `장르 · 지역` / `연주 기간 · 팀원 N명`이다.
class BandProfileHeader extends ConsumerWidget {
  const BandProfileHeader({super.key, required this.profile, this.onEdit});

  final BandProfile profile;

  /// 프로필 수정하기. null이면 버튼이 꺼진다.
  final VoidCallback? onEdit;

  static const _avatarSize = 80.0; // Figma: 밴드 프로필 사진 지름

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final imageUrl = profile.profileImageUrl;
    final genres = profile.genres.join('/');
    final (firstLine, secondLine) = profile.isMyBand
        ? (
            [if (genres.isNotEmpty) genres],
            [?profile.careerLevel, ?profile.region],
          )
        : (
            [if (genres.isNotEmpty) genres, ?profile.region],
            [?profile.careerLevel, '팀원 ${profile.members.length}명'],
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x5,
      children: [
        Row(
          spacing: AppSpacing.x4,
          children: [
            ZoomablePhoto(
              photos: [if (imageUrl != null) NetworkImage(imageUrl)],
              child: ClipOval(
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
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.x2,
                children: [
                  Text(
                    profile.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textStyles.title1Bold.copyWith(
                      color: colors.labelNormal,
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpacing.x1_5,
                    children: [
                      if (firstLine.isNotEmpty) ShowMetaText(firstLine),
                      if (secondLine.isNotEmpty) ShowMetaText(secondLine),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        if (profile.isMyBand)
          Row(
            spacing: AppSpacing.x2_5,
            children: [
              Expanded(
                child: AppButton(
                  label: '프로필 수정하기',
                  variant: AppButtonVariant.weak,
                  size: AppButtonSize.medium,
                  onPressed: onEdit,
                ),
              ),
              Expanded(
                child: Builder(
                  builder: (buttonContext) => AppButton(
                    label: '코드 공유하기',
                    variant: AppButtonVariant.weak,
                    size: AppButtonSize.medium,
                    onPressed: profile.inviteCode == null
                        ? null
                        : () =>
                              shareBandInviteCode(buttonContext, ref, profile),
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
