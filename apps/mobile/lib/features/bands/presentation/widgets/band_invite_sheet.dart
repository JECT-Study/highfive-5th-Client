import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../models/band_failure.dart';
import '../view_models/band_join_view_model.dart';

/// 합류 확인 시트를 띄운다 (Figma `2216:139970`).
/// Figma는 밴드 요약을 보이지만 코드로 밴드를 찾는 API가 없어 입력한 코드만 보인다.
/// 닫히면(다시 입력하기·바깥 누르기·뒤로 가기) 입력칸으로 돌아간다.
///
/// 합류하는 중에는 닫히지 않는다. 끌어내리기는 `PopScope`가 막지 못해 끈다.
Future<void> showBandInviteSheet(BuildContext context) =>
    showAppBottomSheet<void>(
      context,
      enableDrag: false,
      builder: (_) => const BandInviteSheet(),
    );

/// 시트 내용: 입력한 코드와 [다시 입력하기]·[다음(합류)].
/// [BandJoinState.confirming]이 꺼지면(없는 코드·이미 합류) 스스로 닫는다.
class BandInviteSheet extends ConsumerWidget {
  const BandInviteSheet({super.key});

  static const retryButtonKey = ValueKey('band_invite_retry');
  static const joinButtonKey = ValueKey('band_invite_join');
  static const codeKey = ValueKey('band_invite_code');

  /// 합류 실패 안내. 없는 코드·이미 합류는 입력칸 아래로 옮기고, 회원 없음은 세션이 끝나 라우터가 옮긴다.
  static String? _joinFailureMessage(BandFailureReason reason) =>
      switch (reason) {
        BandFailureReason.network => '네트워크 상태를 확인하고 다시 시도해 주세요.',
        BandFailureReason.userNotFound ||
        BandFailureReason.inviteNotFound ||
        BandFailureReason.alreadyMember => null,
        BandFailureReason.invalidInput ||
        BandFailureReason.unknown => '잠시 후 다시 시도해 주세요.',
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(bandJoinViewModelProvider, (previous, next) {
      // 합류했다: 시트를 닫으면 밴드 시작 화면이 완료 팝업을 띄운다.
      if (previous?.joined == null && next.joined != null) {
        Navigator.of(context).pop();
        return;
      }
      if ((previous?.confirming ?? false) && !next.confirming) {
        // 이미 닫히는 중(다시 입력하기 → cancelConfirm)이면 한 번 더 닫으면 밴드 시작 화면이 닫힌다.
        if (ModalRoute.of(context)?.isCurrent ?? false) {
          Navigator.of(context).pop();
        }
        return;
      }
      if (next.joinFailure case final failure?
          when previous?.joinFailure != failure) {
        final message = _joinFailureMessage(failure);
        if (message == null) return;
        showAppDialog(
          context,
          title: '밴드에 합류하지 못했어요',
          message: message,
          confirmLabel: '확인',
        );
      }
    });
    final state = ref.watch(bandJoinViewModelProvider);
    final viewModel = ref.read(bandJoinViewModelProvider.notifier);
    final colors = context.colors;
    final busy = state.joining || state.joined != null;

    return PopScope(
      canPop: !busy,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.x4,
        children: [
          const AppModalHeader(
            title: '이 코드로 합류할까요?',
            subtitle: '합류하면 바로 팀원이 돼요.',
          ),
          Container(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.x5),
            decoration: BoxDecoration(
              color: colors.fillAlternative,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Text(
              state.code,
              key: codeKey,
              textAlign: TextAlign.center,
              style: context.textStyles.title1Bold.copyWith(
                color: colors.labelNormal,
              ),
            ),
          ),
          Row(
            spacing: AppSpacing.x2,
            children: [
              Expanded(
                child: AppButton(
                  key: retryButtonKey,
                  label: '다시 입력하기',
                  variant: AppButtonVariant.weak,
                  onPressed: busy ? null : () => Navigator.of(context).pop(),
                ),
              ),
              Expanded(
                child: AppButton(
                  key: joinButtonKey,
                  label: '다음',
                  loading: busy,
                  onPressed: busy ? null : viewModel.join,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
