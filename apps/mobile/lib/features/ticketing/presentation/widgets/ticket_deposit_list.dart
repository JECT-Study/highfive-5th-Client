import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/app_selection_controls.dart';
import '../../models/ticket_applicant.dart';
import '../../models/ticket_deposit_confirmation.dart';
import '../../models/ticket_entry_preview.dart';
import '../../models/ticket_roster_scope.dart';
import '../providers/ticket_account_owner_providers.dart';
import '../view_models/ticket_deposit_view_model.dart';
import 'ticket_applicant_row.dart';
import 'ticket_reversal_actions.dart';

/// Figma 2216:134788/134898. 부모 명단의 필터 결과만 받는다.
/// Layout: 부모 세로 스크롤을 공유하며 체크박스·신청 행·명령을 순서대로 배치한다.
/// 우선순위: 전체 선택 → 신청 상태 → 단건/일괄 확인. 실제 QR은 만들지 않는다.
class TicketDepositList extends ConsumerStatefulWidget {
  const TicketDepositList({
    super.key,
    required this.scope,
    required this.applicants,
  });

  final TicketRosterScope scope;
  final List<TicketApplicant> applicants;

  @override
  ConsumerState<TicketDepositList> createState() => _TicketDepositListState();
}

class _TicketDepositListState extends ConsumerState<TicketDepositList> {
  final _selected = <String>{};

  @override
  void didUpdateWidget(covariant TicketDepositList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scope != widget.scope) _selected.clear();
    _selected.retainAll(widget.applicants.map((row) => row.id));
  }

  @override
  Widget build(BuildContext context) {
    final actor = ref.watch(ticketAccountActorProvider(widget.scope));
    final provider = ticketDepositViewModelProvider(widget.scope);
    final command = ref.watch(provider);
    final vm = ref.read(provider.notifier);
    final eligible = {
      for (final row in widget.applicants)
        if (ticketDepositRestriction(actor, row) == null) row.id,
    };
    _selected.retainAll(eligible);
    final selected = Set<String>.of(_selected);
    final selectedRows = widget.applicants
        .where((row) => selected.contains(row.id))
        .toList();
    final failure = command.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            AppCheckbox(
              key: const ValueKey('ticketDeposit_selectAll'),
              semanticLabel: '확인 가능한 신청 전체 선택',
              checked:
                  eligible.isNotEmpty && selected.length == eligible.length,
              onChanged: eligible.isEmpty || command.isLoading
                  ? null
                  : (checked) => setState(() {
                      _selected
                        ..clear()
                        ..addAll(checked ? eligible : <String>{});
                    }),
            ),
            Text('전체선택 (${selected.length}/${eligible.length})'),
          ],
        ),
        for (final row in widget.applicants) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppCheckbox(
                key: ValueKey('ticketDeposit_select_${row.id}'),
                semanticLabel: '${row.maskedLabel} 입금 확인 선택',
                checked: selected.contains(row.id),
                onChanged: !eligible.contains(row.id) || command.isLoading
                    ? null
                    : (checked) => setState(() {
                        if (checked) {
                          _selected.add(row.id);
                        } else {
                          _selected.remove(row.id);
                        }
                      }),
              ),
              Expanded(
                child: TicketApplicantRow(
                  key: ValueKey(row.id),
                  applicant: row,
                ),
              ),
            ],
          ),
          if (row.status == TicketApplicationStatus.pending) ...[
            AppButton(
              key: ValueKey('ticketDeposit_confirm_${row.id}'),
              label: '입금 확인하기',
              variant: AppButtonVariant.weak,
              onPressed: eligible.contains(row.id) && !command.isLoading
                  ? () {
                      if (row.isReadable) vm.confirm({row.id});
                    }
                  : null,
            ),
            if (ticketDepositRestriction(actor, row) case final reason?)
              Text(
                ticketDepositFailureMessage(reason),
                style: context.textStyles.caption1Regular,
              ),
          ],
          Text(
            TicketEntryPreview.fromApplicant(row).qrEligible
                ? 'QR 활성화 대상 · 실제 QR 미발급'
                : 'QR 비활성',
            key: ValueKey('ticketDeposit_qr_${row.id}'),
            style: context.textStyles.caption1Regular,
          ),
          const SizedBox(height: AppSpacing.x3),
          TicketReversalActions(scope: widget.scope, applicant: row),
          const SizedBox(height: AppSpacing.x3),
        ],
        if (failure is TicketDepositFailure)
          AppNotice(
            key: const ValueKey('ticketDeposit_failure'),
            message: ticketDepositFailureMessage(failure.reason),
          ),
        AppButton(
          key: const ValueKey('ticketDeposit_confirmSelected'),
          label: '${selected.length}건 입금 확인',
          loading: command.isLoading,
          onPressed: selected.isEmpty || command.isLoading
              ? null
              : () {
                  if (selectedRows.every((row) => row.isReadable)) {
                    vm.confirm(selected);
                  }
                },
        ),
      ],
    );
  }
}
