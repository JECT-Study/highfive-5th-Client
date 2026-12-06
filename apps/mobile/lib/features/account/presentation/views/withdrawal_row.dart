import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/list/notification_row.dart';
import '../../models/account_failure.dart';
import '../../models/withdrawal_check.dart';
import '../view_models/withdrawal_view_model.dart';

/// 설정 화면의 "탈퇴하기" 줄. 누르면 대표자인 밴드를 확인하고 팝업을 띄운다.
///
/// - 팀원이 있는 밴드의 대표자: 위임 제한 팝업 (Figma 2183:18387)
/// - 그 밖에: 탈퇴 확인 팝업 (Figma 2183:18200). 혼자인 밴드는 "함께 삭제되는 밴드"로 보인다.
///
/// 세션을 지우는 일과 밴드 화면으로 가는 일은 다른 기능이라 라우터가 넣는다.
class WithdrawalRow extends ConsumerWidget {
  const WithdrawalRow({super.key, required this.onWithdrawn, this.onOpenBand});

  /// 탈퇴에 성공하면 부른다. 세션을 지우면 라우터가 로그인 화면으로 보낸다.
  final Future<void> Function() onWithdrawn;

  /// 위임하러 가기. 밴드 화면이 아직 없으면 null이라 "준비 중" 안내만 보인다.
  final ValueChanged<int>? onOpenBand;

  static const rowKey = ValueKey('settings_withdraw');

  static const _iconSlot = 60.0; // Figma: Dialog 아이콘 Slot

  // 명세 문구. Figma(2183:18200)보다 길다 (docs/api/account-withdraw.md).
  static const _notice =
      '회원정보와 소속 밴드, 찜, 채팅 권한이 모두 삭제되며 복구할 수 없어요.\n'
      '작성한 글, 댓글, 메시지는 삭제되지 않고 "탈퇴한 사용자"로 남아요.\n'
      '같은 계정으로 바로 다시 가입할 수 있지만 새 계정으로 시작해요.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(withdrawalViewModelProvider);
    final viewModel = ref.read(withdrawalViewModelProvider.notifier);
    // Figma: 원 없이 빨간 느낌표만.
    final alertIcon = SizedBox.square(
      dimension: _iconSlot,
      child: Center(
        child: AppIcon(
          AppIcons.exclamation,
          color: context.colors.statusDestructive,
        ),
      ),
    );

    void showFailure(AccountFailure failure) =>
        showAppToast(context, switch (failure.reason) {
          AccountFailureReason.network => '인터넷 연결을 확인한 뒤 다시 시도해 주세요.',
          AccountFailureReason.notReady => '탈퇴 기능은 준비 중이에요.',
          AccountFailureReason.unknown => '잠시 후 다시 시도해 주세요.',
        });

    Future<void> openBlockedBand(List<WithdrawalBand> bands) async {
      final go = await showAppDialog(
        context,
        icon: alertIcon,
        title: '대표자를 먼저 위임해 주세요',
        message: '대표자는 위임하기 전에 탈퇴할 수 없어요.',
        notice: [
          for (final band in bands) '${band.name} (팀원 ${band.teammateCount}명)',
          '내 밴드에서 팀원에게 대표자를 위임한 뒤\n다시 시도해 주세요.',
        ].join('\n'),
        cancelLabel: '닫기',
        confirmLabel: '위임하러 가기',
      );
      if (!go || !context.mounted) return;
      final open = onOpenBand;
      if (open == null) {
        showAppToast(context, '준비 중이에요.');
      } else {
        open(bands.first.id);
      }
    }

    Future<void> confirmWithdrawal(WithdrawalCheck check) async {
      final deleted = check.deletedBands;
      final confirmed = await showAppDialog(
        context,
        icon: alertIcon,
        title: '정말 탈퇴할까요?',
        message: '탈퇴하면 되돌릴 수 없어요.',
        warning: deleted.isEmpty
            ? null
            : '함께 삭제되는 밴드: ${deleted.map((band) => band.name).join(', ')}',
        notice: _notice,
        cancelLabel: '취소',
        confirmLabel: '탈퇴하기',
        destructive: true,
      );
      if (!confirmed || !context.mounted) return;
      try {
        await viewModel.withdraw(signOut: onWithdrawn);
      } on AccountFailure catch (failure) {
        if (context.mounted) showFailure(failure);
      }
    }

    Future<void> start() async {
      final WithdrawalCheck? check;
      try {
        check = await viewModel.check();
      } on AccountFailure catch (failure) {
        if (context.mounted) showFailure(failure);
        return;
      }
      if (check == null || !context.mounted) return;
      if (check.blocked) {
        await openBlockedBand(check.blockingBands);
      } else {
        await confirmWithdrawal(check);
      }
    }

    return NotificationSettingRow.next(
      key: rowKey,
      title: '탈퇴하기',
      onTap: pending == WithdrawalPending.none ? start : null,
    );
  }
}
