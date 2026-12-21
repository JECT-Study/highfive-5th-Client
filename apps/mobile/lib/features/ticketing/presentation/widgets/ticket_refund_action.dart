import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/replay_mask.dart';
import '../../models/ticket_applicant.dart';
import '../../models/ticket_reversal.dart';
import '../../models/ticket_roster_scope.dart';
import '../providers/ticket_account_owner_providers.dart';
import '../providers/ticket_preview_session_provider.dart';
import '../view_models/ticket_refund_view_model.dart';

/// Layout: 취소 행의 보조 동작이며 명시적으로 누른 뒤에만 Dialog 하나를 연다.
class TicketRefundAction extends ConsumerWidget {
  const TicketRefundAction({
    super.key,
    required this.scope,
    required this.applicant,
  });
  final TicketRosterScope scope;
  final TicketApplicant applicant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actor = ref.watch(ticketAccountActorProvider(scope));
    if (!applicant.isReadable ||
        ticketReversalFor(
              actor,
              applicant,
              TicketReversalAction.recordRefund,
            ) ==
            null) {
      return const SizedBox.shrink();
    }
    final provider = ticketRefundViewModelProvider(scope);
    ref.watch(provider);
    final session = ref.watch(ticketPreviewSessionProvider);
    final generation = session.generation;
    return Align(
      alignment: Alignment.centerRight,
      child: AppButton(
        key: ValueKey('ticketRefund_open_${applicant.id}'),
        label: '환불 계좌 보기',
        variant: AppButtonVariant.weak,
        size: AppButtonSize.medium,
        onPressed: () async {
          if (!applicant.isReadable ||
              session.generation != generation ||
              !session.isCurrent(scope)) {
            return;
          }
          final vm = ref.read(provider.notifier);
          final detail = vm.open(applicant.id);
          if (detail == null) {
            return;
          }
          try {
            await showDialog<bool>(
              context: context,
              useRootNavigator: false,
              barrierColor: context.colors.materialDimmer,
              builder: (_) => Consumer(
                builder: (context, ref, _) {
                  final current = ref.watch(provider);
                  final placeholder = identical(current, detail)
                      ? detail.placeholder
                      : null;
                  return ReplayMask(
                    child: AppDialog(
                      key: ValueKey(
                        placeholder == null
                            ? 'ticketRefund_unavailable'
                            : 'ticketRefund_detail',
                      ),
                      title: placeholder == null ? '환불 계좌를 볼 수 없어요' : '환불 계좌',
                      message:
                          placeholder?.label ?? '현재 담당 권한과 공연 종료 여부를\n확인해 주세요.',
                      confirmLabel: '닫기',
                    ),
                  );
                },
              ),
            );
          } finally {
            vm.close(detail);
          }
        },
      ),
    );
  }
}
