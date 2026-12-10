import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/show/show_confirm_popup.dart';
import '../../models/concert_access.dart';
import '../providers/concert_detail_providers.dart';
import '../providers/concert_management_providers.dart';
import '../view_models/concert_management_view_model.dart';
import 'concert_management_feedback.dart';
import 'concert_management_popup.dart';

/// 공연 상세와 수정 화면의 삭제 진입점. 확인창 뒤에도 ViewModel이 최신 권한을 검사한다.
class ConcertDeleteButton extends ConsumerWidget {
  const ConcertDeleteButton({
    super.key,
    required this.concertId,
    this.enabled = true,
  });

  final int concertId;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(concertDetailProvider(concertId)).asData?.value;
    if (detail == null || !ConcertAccess(detail).canManage) {
      return const SizedBox.shrink();
    }
    final state = ref.watch(concertManagementViewModelProvider(concertId));
    final local = ref
        .watch(concertManagementRepositoryProvider)
        .usesLocalManagement(concertId);
    return AppButton(
      key: const ValueKey('concert_delete'),
      label: local ? '이 세션에서 공연 숨기기' : '공연 삭제',
      variant: AppButtonVariant.danger,
      loading: state.submitting,
      onPressed: !enabled || state.submitting || state.deleted
          ? null
          : () async {
              final owner = ConcertManagementFeedback.ownerOf(context);
              final confirmed = await showConcertManagementPopup(
                context,
                ref,
                ShowConfirmPopup(
                  title: local ? '이 세션에서 공연을 숨길까요?' : '공연을 삭제할까요?',
                  message: local
                      ? '현재 로그인한 앱에서만 숨겨요.'
                      : '삭제하면 모든 참여 팀의 공연 목록에서 사라져요.',
                  notice: local ? null : '다른 참여 멤버에게 공연 삭제 알림을 보내요.',
                  cancelLabel: '취소',
                  confirmLabel: local ? '숨기기' : '삭제하기',
                  destructive: true,
                ),
              );
              if (!confirmed || !context.mounted) return;
              await ref
                  .read(concertManagementViewModelProvider(concertId).notifier)
                  .deleteConcert(owner: owner);
            },
    );
  }
}
