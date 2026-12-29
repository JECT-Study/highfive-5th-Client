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

/// 설정 화면의 "탈퇴하기" 줄. 누르면 서버에 탈퇴할 수 있는지 묻고 팝업을 띄운다.
///
/// - 팀원이 있는 밴드의 대표자: 위임 제한 팝업 (Figma 2183:18387)
/// - 혼자인 밴드의 공연이 끝나지 않았거나 환불이 남음: 같은 모양의 제한 팝업, 닫기만 (Figma 없음)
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

  // Figma 3216:55405 문구 (QA).
  static const _notice =
      '회원정보와 소속 밴드, 찜, 채팅 권한이 모두 삭제돼요.\n'
      '작성한 글, 댓글, 메시지는 "탈퇴한 사용자"로 남아요.\n'
      '같은 계정으로 바로 다시 가입할 수 있어요.';

  /// 위임 제한 팝업의 밴드 줄. 예: "소음공장 (팀원 3명)" (Figma 3216:55437). 팀원 수를 모르면 이름만.
  static String _leaderBandLine(WithdrawalBlocker blocker) =>
      switch (blocker.memberCount) {
        final count? => '${blocker.bandName} (팀원 $count명)',
        null => blocker.bandName,
      };

  /// 제한 팝업 안내 띠의 한 줄. 예: "겨울 합동공연 (롹롹): 공연이 끝나지 않았어요".
  static String _blockerLine(WithdrawalBlocker blocker) {
    final reason = switch (blocker.type) {
      WithdrawalBlockerType.concertNotEnded => '공연이 끝나지 않았어요',
      WithdrawalBlockerType.refundPending => '환불 처리가 남았어요',
      WithdrawalBlockerType.leaderHasMembers => '대표자를 위임해야 해요',
      WithdrawalBlockerType.unknown => '정리할 항목이 남았어요',
    };
    final where = switch ((blocker.concertTitle, blocker.bandName)) {
      (final concert?, final band) when band.isNotEmpty => '$concert ($band)',
      (final concert?, _) => concert,
      (null, final band) when band.isNotEmpty => band,
      (null, _) => null,
    };
    return where == null ? reason : '$where: $reason';
  }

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
          AccountFailureReason.blocked => '탈퇴할 수 없는 항목이 생겼어요. 다시 확인해 주세요.',
          AccountFailureReason.unknown => '잠시 후 다시 시도해 주세요.',
        });

    // 서버가 팀원 수를 주지 않아 Figma의 "(팀원 3명)"은 빼고 밴드 이름만 보인다.
    Future<void> openLeaderBlocked(List<WithdrawalBlocker> blockers) async {
      final go = await showAppDialog(
        context,
        icon: alertIcon,
        title: '대표자를 먼저 위임해 주세요',
        message: '대표자는 위임하기 전에 탈퇴할 수 없어요.',
        notice: [
          for (final blocker in blockers) _leaderBandLine(blocker),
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
        open(blockers.first.bandId);
      }
    }

    // 위임이 먼저다. 위임할 밴드가 없으면 공연·환불 이유를 보인다. 갈 화면이 없어 닫기만 둔다.
    Future<void> openBlocked(WithdrawalCheck check) async {
      final leaders = check.leaderBlockers;
      if (leaders.isNotEmpty) return openLeaderBlocked(leaders);
      await showAppDialog(
        context,
        icon: alertIcon,
        title: '아직 탈퇴할 수 없어요',
        message: '끝나지 않은 공연이나 남은 환불을 먼저 정리해 주세요.',
        notice: [for (final blocker in check.blockers) _blockerLine(blocker)]
            .join('\n'),
        confirmLabel: '닫기',
      );
    }

    // 확인과 탈퇴 사이에 막는 항목이 생겼다(USER_006). 다시 물어 제한 팝업을 보인다.
    Future<void> recheck() async {
      final WithdrawalCheck? check;
      try {
        check = await viewModel.check();
      } on AccountFailure catch (failure) {
        if (context.mounted) showFailure(failure);
        return;
      }
      if (check == null || !context.mounted) return;
      if (check.blocked) {
        await openBlocked(check);
      } else {
        showFailure(const AccountFailure(AccountFailureReason.blocked));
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
        if (!context.mounted) return;
        if (failure.reason == AccountFailureReason.blocked) {
          await recheck();
        } else {
          showFailure(failure);
        }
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
        await openBlocked(check);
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
