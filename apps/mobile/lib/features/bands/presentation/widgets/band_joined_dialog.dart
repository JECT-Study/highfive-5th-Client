import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../models/band_preview.dart';
import 'band_preview_summary.dart';

/// 코드로 합류한 뒤 띄우는 팝업 (Figma `popup` `2216:139605`, 기능명세서 5 "결과").
/// 바깥 누르기·뒤로 가기로 닫히지 않고 두 버튼으로만 닫힌다.
/// "밴드 프로필 보기"로 닫으면 true, "홈으로 가기"면 false를 돌려준다.
Future<bool> showBandJoinedDialog(
  BuildContext context, {
  required BandPreview band,
}) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: context.colors.materialDimmer,
      builder: (context) => PopScope(
        canPop: false,
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
          child: BandJoinedPopup(
            band: band,
            onHome: () => Navigator.of(context).pop(false),
            onProfile: () => Navigator.of(context).pop(true),
          ),
        ),
      ),
    ) ??
    false;

/// 합류 완료 팝업 본문: 체크 아이콘·"○○에 합류했어요!"·밴드 요약(소개 없음)·[홈으로 가기]·[밴드 프로필 보기].
class BandJoinedPopup extends StatelessWidget {
  const BandJoinedPopup({
    super.key,
    required this.band,
    required this.onHome,
    required this.onProfile,
  });

  /// 확인 시트에서 본 밴드.
  final BandPreview band;
  final VoidCallback onHome;
  final VoidCallback onProfile;

  static const homeButtonKey = ValueKey('band_joined_home');
  static const profileButtonKey = ValueKey('band_joined_profile');

  static const _iconSize = 54.0; // Figma: 체크 원 53.84

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    return Material(
      color: colors.backgroundNormal,
      shape: RoundedRectangleBorder(
        // Figma: 19.23 → 20
        borderRadius: BorderRadius.circular(AppRadius.xxl),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.x4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.x5,
          children: [
            Center(
              child: AppIcon(
                AppIcons.checkCircleLarge,
                size: _iconSize,
                color: colors.labelNormal,
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.x1,
              children: [
                Text(
                  '${band.name}에 합류했어요!',
                  textAlign: TextAlign.center,
                  style: textStyles.head.copyWith(color: colors.labelNormal),
                ),
                Text(
                  '팀원들과 함께 첫 공연을 준비해요',
                  textAlign: TextAlign.center,
                  style: textStyles.body1Medium.copyWith(
                    color: colors.labelAlternative,
                  ),
                ),
              ],
            ),
            BandPreviewSummary(band: band, showIntroduction: false),
            Row(
              spacing: AppSpacing.x2_5,
              children: [
                Expanded(
                  child: AppButton(
                    key: homeButtonKey,
                    label: '홈으로 가기',
                    size: AppButtonSize.medium,
                    onPressed: onHome,
                  ),
                ),
                Expanded(
                  child: AppButton(
                    key: profileButtonKey,
                    label: '밴드 프로필 보기',
                    variant: AppButtonVariant.weak,
                    size: AppButtonSize.medium,
                    onPressed: onProfile,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
