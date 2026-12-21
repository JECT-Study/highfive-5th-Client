import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_tag.dart';
import '../../../../shared/widgets/replay_mask.dart';
import '../../models/ticket_applicant.dart';

/// Figma 2216:134788/134898/134969의 명단 정보 영역.
/// JECT-167/168의 체크박스·명령은 이 조회 행에 아직 추가하지 않는다.
class TicketApplicantRow extends StatelessWidget {
  const TicketApplicantRow({super.key, required this.applicant});

  final TicketApplicant applicant;

  @override
  Widget build(BuildContext context) {
    final row = applicant;
    final depositor = row.depositorLabel;
    final secondary = context.textStyles.caption1Regular.copyWith(
      color: context.colors.labelAlternative,
    );
    final status = switch (row.status) {
      TicketApplicationStatus.pending => '입금 대기',
      TicketApplicationStatus.confirmed => '입금 확인',
      TicketApplicationStatus.entered => '입장',
      TicketApplicationStatus.cancelled => '취소',
    };
    final cancellation = switch (row.cancellation) {
      TicketCancellationStatus.none => null,
      TicketCancellationStatus.requested => '티켓 취소 요청',
      TicketCancellationStatus.refundRequired => '환불 필요',
      TicketCancellationStatus.paymentReview => '입금 확인 필요',
      TicketCancellationStatus.completed => '취소 완료',
    };
    return Container(
      key: ValueKey(row.id),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.x3),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.colors.lineNeutral)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.x2,
        children: [
          Row(
            spacing: AppSpacing.x2,
            children: [
              Expanded(
                child: ReplayMask(
                  child: Text(
                    '${row.maskedLabel}  ${row.phoneSuffix}',
                    style: context.textStyles.body1SemiBold,
                  ),
                ),
              ),
              AppTag(label: status),
            ],
          ),
          Text(
            '신청 ${_amount(row.requestedAmount)}원  ${row.quantity}매',
            style: context.textStyles.title2SemiBold,
          ),
          Text(
            '입금 확인 ${_amount(row.depositedAmount)}원',
            style: context.textStyles.body1Regular,
          ),
          if (depositor != null) Text('입금자명 $depositor', style: secondary),
          Wrap(
            spacing: AppSpacing.x2,
            runSpacing: AppSpacing.x1,
            children: [
              Text(row.bandLabel, style: secondary),
              Text(_date(row.requestedAt), style: secondary),
              Text(switch (row.channel) {
                TicketApplicationChannel.online => '온라인',
                TicketApplicationChannel.onSite => '현장',
              }, style: secondary),
            ],
          ),
          if (row.enteredCount > 0)
            Text('입장 ${row.enteredCount}/${row.quantity}명', style: secondary),
          if (cancellation != null)
            Align(
              alignment: Alignment.centerRight,
              child: AppTag(label: cancellation),
            ),
        ],
      ),
    );
  }

  static String _amount(int amount) => amount.toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
    (match) => '${match[1]},',
  );

  static String _date(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(date.month)}.${two(date.day)}. '
        '${two(date.hour)}:${two(date.minute)}';
  }
}
