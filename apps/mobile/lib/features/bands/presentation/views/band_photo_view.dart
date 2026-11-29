import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_progress_bar.dart';
import '../../models/band_failure.dart';
import '../../models/created_band.dart';
import '../view_models/band_create_view_model.dart';
import '../widgets/band_created_dialog.dart';

/// Figma 사진 원 지름·카메라 버튼 지름 (개인 프로필 사진 화면과 같다).
const _avatarSize = 136.0;
const _cameraButtonSize = 44.0;
const _cameraIconSize = 20.0;

/// 카메라 버튼이 원 아래로 나온 만큼.
const _cameraButtonOverhang = 5.0;

/// 온보딩 새 밴드 만들기의 사진 화면. 밴드 정보 2 위에 쌓여 같은 [bandCreateViewModelProvider]를 본다.
///
/// 밴드 사진 업로드 용도(`purpose`)가 서버에 아직 없어 "사진 고르기"는 꺼 두고
/// "건너뛰기"(기본 이미지)로만 만든다 (docs/api/band-create.md "확인 필요").
/// 용도가 생기면 사진 고르기를 켜고 생성 전에 업로드한다.
/// 만들면 방 코드 팝업(코드 복사·공유)을 띄운다.
class BandPhotoView extends ConsumerWidget {
  const BandPhotoView({
    super.key,
    required this.onBack,
    required this.onNameTaken,
    required this.onCreated,
    this.showSteps = true,
  });

  /// 밴드 정보 2로 돌아간다.
  final VoidCallback onBack;

  /// 만드는 사이 이름을 다른 밴드가 가져갔다. 밴드 정보 1로 돌려보낸다.
  final VoidCallback onNameTaken;

  /// 밴드를 만들고 방 코드 팝업을 닫았다. 라우터가 홈으로 옮긴다.
  final ValueChanged<CreatedBand> onCreated;

  /// 온보딩 단계 표시(진행 막대·"n / 3 단계"). 마이페이지에서 열면 false다.
  final bool showSteps;

  static const pickButtonKey = ValueKey('band_pick_photo');
  static const submitButtonKey = ValueKey('band_photo_submit');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(bandCreateViewModelProvider);
    final viewModel = ref.read(bandCreateViewModelProvider.notifier);
    final colors = context.colors;
    final textStyles = context.textStyles;

    ref.listen(bandCreateViewModelProvider, (previous, next) {
      if (previous?.creating != true || next.creating) return;
      if (next.created case final band?) {
        _showCreated(context, band, next.memberCount);
      } else if (next.failure case final failure?) {
        _showCreateFailure(context, failure);
      }
    });

    return PopScope(
      // 만드는 중·만든 뒤에는 뒤로 가지 않는다 (같은 밴드를 다시 만들지 않게).
      canPop: !state.locked,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: AppSpacing.x5),
                if (showSteps) ...[
                  const AppStepProgress(current: 3, total: 3),
                  Text(
                    '3 / 3 단계',
                    style: textStyles.caption1Regular.copyWith(
                      color: colors.labelAlternative,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.x8 + AppSpacing.x4),
                Text(
                  '프로필 사진을 선택해주세요!',
                  style: textStyles.head.copyWith(color: colors.labelNormal),
                ),
                const SizedBox(height: AppSpacing.x3),
                Text(
                  '나중에 언제든 바꿀 수 있어요.',
                  style: textStyles.body1Medium.copyWith(
                    color: colors.labelAlternative,
                  ),
                ),
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: AppSpacing.x5,
                      children: [
                        const _Avatar(),
                        Text(
                          state.name,
                          textAlign: TextAlign.center,
                          style: textStyles.title1Bold.copyWith(
                            color: colors.labelNormal,
                          ),
                        ),
                        // 업로드 용도가 생기기 전까지 꺼 둔다.
                        Text(
                          '사진 고르기',
                          key: pickButtonKey,
                          style: textStyles.body1Medium.copyWith(
                            color: colors.labelDisable,
                            decoration: TextDecoration.underline,
                            decorationColor: colors.labelDisable,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.x2),
                  child: Row(
                    spacing: AppSpacing.x2_5,
                    children: [
                      Expanded(
                        child: AppButton(
                          label: '이전',
                          variant: AppButtonVariant.weak,
                          onPressed: state.locked ? null : onBack,
                        ),
                      ),
                      Expanded(
                        child: AppButton(
                          key: submitButtonKey,
                          label: '건너뛰기',
                          loading: state.creating,
                          onPressed: state.canCreate && !state.locked
                              ? viewModel.create
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 방 코드 팝업을 이 화면 위에 띄우고, "다음"으로 닫히면 [onCreated]를 부른다.
  /// Figma는 홈 위에 그렸지만 홈(다른 기능)이 밴드 팝업을 열 수 없어 여기서 띄운다.
  Future<void> _showCreated(
    BuildContext context,
    CreatedBand band,
    int memberCount,
  ) async {
    await showBandCreatedDialog(context, band: band, memberCount: memberCount);
    onCreated(band);
  }

  /// 생성 실패 안내. 회원 없음은 세션이 끝나 라우터가 옮기므로 알리지 않는다.
  Future<void> _showCreateFailure(
    BuildContext context,
    BandFailureReason failure,
  ) async {
    final (title, message) = switch (failure) {
      BandFailureReason.nameTaken => ('이미 사용 중인 밴드 이름이에요', '밴드 이름을 다시 정해 주세요.'),
      BandFailureReason.invalidInput => ('밴드를 만들지 못했어요', '입력한 정보를 다시 확인해 주세요.'),
      BandFailureReason.network => (
        '밴드를 만들지 못했어요',
        '네트워크 상태를 확인하고 다시 시도해 주세요.',
      ),
      // 합류 실패 이유는 생성에서 오지 않는다.
      BandFailureReason.unknown ||
      BandFailureReason.inviteNotFound ||
      BandFailureReason.alreadyMember => ('밴드를 만들지 못했어요', '잠시 후 다시 시도해 주세요.'),
      BandFailureReason.userNotFound => (null, null),
    };
    if (title == null) return;
    await showAppDialog(
      context,
      title: title,
      message: message,
      confirmLabel: '확인',
    );
    // 다른 밴드가 가져간 이름: 밴드 정보 1에서 다시 확인하게 한다.
    if (failure == BandFailureReason.nameTaken) onNameTaken();
  }
}

/// 빈 사진 원(기본 이미지) + 오른쪽 아래 카메라 표시. 사진 고르기가 꺼져 있어 누를 수 없다.
class _Avatar extends StatelessWidget {
  const _Avatar();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SizedBox.square(
      dimension: _avatarSize,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ClipOval(
            child: SizedBox.square(
              dimension: _avatarSize,
              child: ColoredBox(color: colors.fillStrong),
            ),
          ),
          Positioned(
            right: 0,
            bottom: -_cameraButtonOverhang,
            child: Container(
              width: _cameraButtonSize,
              height: _cameraButtonSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.lineStrong,
              ),
              child: AppIcon(
                AppIcons.camera,
                size: _cameraIconSize,
                color: colors.labelDisable,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
