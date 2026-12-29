import 'dart:io';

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
import '../../../../shared/widgets/photo_source_sheet.dart';

/// Figma 사진 원 지름·카메라 버튼 지름 (개인 프로필 사진 화면과 같다).
const _avatarSize = 136.0;
const _cameraButtonSize = 44.0;
const _cameraIconSize = 16.0;

/// 카메라 버튼이 원 아래로 나온 만큼.
const _cameraButtonOverhang = 5.0;

/// 온보딩 새 밴드 만들기의 사진 화면. 밴드 정보 2 위에 쌓여 같은 [bandCreateViewModelProvider]를 본다.
///
/// 사진을 고르면 "다음", 아니면 "건너뛰기"(기본 이미지)로 만든다. 사진은 만들기 직전에 올린다.
/// 고르는 흐름은 개인 프로필 사진 화면과 같다. 만들면 방 코드 팝업(코드 복사·공유)을 띄운다.
class BandPhotoView extends ConsumerWidget {
  const BandPhotoView({
    super.key,
    required this.onBack,
    required this.onCreated,
    this.showSteps = true,
  });

  /// 온보딩 단계 표시(N / 3 단계). 마이페이지 내 밴드 "+"로 열면 끈다.
  final bool showSteps;

  /// 밴드 정보 2로 돌아간다.
  final VoidCallback onBack;

  /// 밴드를 만들고 방 코드 팝업을 닫았다. 라우터가 홈으로 옮긴다.
  final ValueChanged<CreatedBand> onCreated;

  static const pickButtonKey = ValueKey('band_pick_photo');
  static const submitButtonKey = ValueKey('band_photo_submit');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(bandCreateViewModelProvider);
    final viewModel = ref.read(bandCreateViewModelProvider.notifier);
    final colors = context.colors;
    final textStyles = context.textStyles;

    Future<void> choosePhoto() async {
      final source = await pickPhotoSource(context);
      if (source != null) await viewModel.pickPhoto(source);
    }

    ref.listen(bandCreateViewModelProvider.select((s) => s.photoProblem), (
      _,
      problem,
    ) {
      if (problem != null) {
        showPhotoProblem(context, problem, retry: choosePhoto);
      }
    });
    ref.listen(bandCreateViewModelProvider, (previous, next) {
      if (previous?.creating != true || next.creating) return;
      if (next.created case final band?) {
        _showCreated(context, band);
      } else if (next.failure case final failure?) {
        _showCreateFailure(context, failure);
      }
    });

    final photo = state.photo;
    final onPick = state.canPickPhoto ? choosePhoto : null;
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
                  '밴드 사진을 선택해주세요!',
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
                        _Avatar(photoPath: photo?.path, onTap: onPick),
                        Text(
                          state.name.trim(),
                          textAlign: TextAlign.center,
                          style: textStyles.title1Bold.copyWith(
                            color: colors.labelNormal,
                          ),
                        ),
                        InkWell(
                          key: pickButtonKey,
                          onTap: onPick,
                          child: Text(
                            // Figma 3216:61753: 사진이 있으면 다시 고른다.
                            photo != null ? '다시 고르기' : '사진 고르기',
                            style: textStyles.body1Medium.copyWith(
                              color: colors.labelNormal,
                              decoration: TextDecoration.underline,
                            ),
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
                          label: photo == null ? '건너뛰기' : '다음',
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
  Future<void> _showCreated(BuildContext context, CreatedBand band) async {
    await showBandCreatedDialog(context, band: band);
    onCreated(band);
  }

  /// 생성 실패 안내. 회원 없음은 세션이 끝나 라우터가 옮기므로 알리지 않는다.
  Future<void> _showCreateFailure(
    BuildContext context,
    BandFailureReason failure,
  ) async {
    final (title, message) = switch (failure) {
      BandFailureReason.invalidInput => ('밴드를 만들지 못했어요', '입력한 정보를 다시 확인해 주세요.'),
      BandFailureReason.photoRejected => (
        '사진을 올리지 못했어요',
        '사진은 10MB까지 올릴 수 있어요. 다시 시도해 주세요.',
      ),
      BandFailureReason.photoUploadFailed => (
        '사진을 올리지 못했어요',
        '잠시 후 다시 시도해 주세요.',
      ),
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
  }
}

/// 사진 원 + 오른쪽 아래 카메라 버튼. 사진이 없으면 빈 원(기본 이미지)이다.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.photoPath, required this.onTap});

  final String? photoPath;

  /// 사진 고르기. 만드는 중·고르는 중에는 null이다.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final photoPath = this.photoPath;
    return GestureDetector(
      onTap: onTap,
      child: SizedBox.square(
        dimension: _avatarSize,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            ClipOval(
              child: SizedBox.square(
                dimension: _avatarSize,
                child: photoPath == null
                    ? ColoredBox(color: colors.fillStrong)
                    : Image.file(
                        File(photoPath),
                        fit: BoxFit.cover,
                        // 임시 파일이 지워졌으면 빈 원으로 둔다.
                        errorBuilder: (_, _, _) =>
                            ColoredBox(color: colors.fillStrong),
                      ),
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
                  color: colors.labelSupporting,
                ),
                child: AppIcon(
                  AppIcons.camera,
                  size: _cameraIconSize,
                  color: colors.onEmphasis,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
