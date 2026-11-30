import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../models/ticket_applicant.dart';
import '../../models/ticket_reversal.dart';
import '../../models/ticket_roster_scope.dart';
import '../providers/ticket_account_owner_providers.dart';
import '../providers/ticket_preview_session_provider.dart';
import '../view_models/ticket_reversal_view_model.dart';
import 'ticket_refund_action.dart';

/// Figma 2216:134754/134860/135002. 합성 행의 취소·복원·환불 기록만 한다.
/// Layout: 기존 신청 행 아래에 놓고 부모의 세로 스크롤을 공유한다.
class TicketReversalActions extends ConsumerWidget {
  const TicketReversalActions({
    super.key,
    required this.scope,
    required this.applicant,
  });

  final TicketRosterScope scope;
  final TicketApplicant applicant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final row = applicant;
    final actor = ref.watch(ticketAccountActorProvider(scope));
    final provider = ticketReversalViewModelProvider(scope);
    final command = ref.watch(provider);
    final session = ref.watch(ticketPreviewSessionProvider);
    final renderGeneration = session.generation;
    final pending = command.result.isLoading;
    final thisCommand = command.applicationId == row.id;
    final action = switch (row.cancellation) {
      TicketCancellationStatus.requested =>
        TicketReversalAction.acceptCancellation,
      TicketCancellationStatus.refundRequired =>
        TicketReversalAction.recordRefund,
      TicketCancellationStatus.none =>
        row.status == TicketApplicationStatus.confirmed
            ? TicketReversalAction.returnToPending
            : null,
      TicketCancellationStatus.paymentReview ||
      TicketCancellationStatus.completed => null,
    };
    final enabled =
        action != null &&
        ticketReversalFor(actor, row, action) != null &&
        !pending;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x2,
      children: [
        TicketRefundAction(scope: scope, applicant: row),
        if (action != null)
          AppButton(
            key: ValueKey('ticketReversal_${action.name}_${row.id}'),
            label: switch (action) {
              TicketReversalAction.returnToPending => '확인 취소하기',
              TicketReversalAction.acceptCancellation => '티켓 취소 요청',
              TicketReversalAction.recordRefund => '환불 필요',
            },
            variant: AppButtonVariant.weak,
            loading: pending && thisCommand,
            onPressed: !enabled
                ? null
                : () async {
                    final generation = session.generation;
                    final requested = scope;
                    if (!row.isReadable ||
                        generation != renderGeneration ||
                        !session.isCurrent(requested)) {
                      return;
                    }
                    final confirmed = await showAppDialog(
                      context,
                      title: switch (action) {
                        TicketReversalAction.returnToPending => '입금 확인을 취소할까요?',
                        TicketReversalAction.acceptCancellation => '신청을 취소할까요?',
                        TicketReversalAction.recordRefund => '환불을 마쳤나요?',
                      },
                      message: switch (action) {
                        TicketReversalAction.returnToPending =>
                          '입금 대기로 돌아가고 티켓이 비활성화돼요.',
                        TicketReversalAction.acceptCancellation =>
                          '티켓이 비활성화돼요. 입금 내역이 있으면 앱 밖에서 환불해 주세요.',
                        TicketReversalAction.recordRefund =>
                          '앱 밖에서 환불을 마쳤을 때만 기록해 주세요. 취소 완료로 바꾸면 되돌릴 수 없어요.',
                      },
                      cancelLabel: '닫기',
                      confirmLabel: switch (action) {
                        TicketReversalAction.returnToPending => '복원',
                        TicketReversalAction.acceptCancellation => '취소',
                        TicketReversalAction.recordRefund => '완료',
                      },
                      destructive: true,
                    );
                    if (confirmed &&
                        row.isReadable &&
                        context.mounted &&
                        session.generation == generation &&
                        session.isCurrent(requested)) {
                      await ref.read(provider.notifier).reverse(row.id, action);
                    }
                  },
          ),
        if (action != null && !enabled && !pending)
          Text(
            row.enteredCount > 0
                ? '입장한 신청은 취소하거나 되돌릴 수 없어요.'
                : '현재 담당 권한으로 처리할 수 없어요.',
            style: context.textStyles.caption1Regular,
          ),
        if (row.cancellation == TicketCancellationStatus.paymentReview)
          const AppNotice(message: '입금 여부 확인이 필요해요. 확인 전에는 환불 완료로 바꿀 수 없어요.'),
        if (thisCommand && command.result.hasError)
          const AppNotice(message: '처리하지 못했어요. 현재 권한과 신청 상태를 다시 확인해 주세요.'),
      ],
    );
  }
}
