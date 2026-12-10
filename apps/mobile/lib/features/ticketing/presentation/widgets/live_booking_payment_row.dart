import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_component_tokens.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_tag.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/show/show_meta_text.dart';
import '../../models/live_booking.dart';

import 'ticket_price_format.dart';

/// 한 신청에 대해 대조할 금액·매수·입금자와 그 신청에 가능한 동작을 함께 놓는다.
class LiveBookingPaymentRow extends StatelessWidget {
  const LiveBookingPaymentRow({
    super.key,
    required this.booking,
    required this.statusLabel,
    required this.expanded,
    required this.onToggleDetails,
    required this.showSelectionColumn,
    this.selection,
    this.action,
    this.confirmation,
    this.phoneAction,
    this.phoneNumber,
  });

  final LiveBooking booking;
  final String statusLabel;
  final bool expanded;
  final VoidCallback onToggleDetails;
  final bool showSelectionColumn;
  final Widget? selection;
  final Widget? action;
  final Widget? confirmation;
  final Widget? phoneAction;
  final String? phoneNumber;

  @override
  Widget build(BuildContext context) {
    final text = context.textStyles;
    final colors = context.colors;
    final band =
        booking.invitedBandName ??
        (booking.invitedBandId == null
            ? '초대 밴드 없음'
            : '밴드 #${booking.invitedBandId}');
    final channel = booking.payType == LiveBookingPayType.online ? '온라인' : '현장';
    final date = _bookingTime(booking.appliedAt);
    final cancelLabel = switch (booking.cancelState) {
      LiveBookingCancelState.refundNeeded => '환불 필요',
      LiveBookingCancelState.paymentCheckNeeded => '입금 확인 필요',
      LiveBookingCancelState.cancelDone => '취소 처리 완료',
      null => null,
    };

    final payment = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.x1,
      children: [
        Wrap(
          spacing: AppSpacing.x2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(formatTicketPrice(booking.amount), style: text.title2Bold),
            Text('${booking.quantity}매', style: text.caption1SemiBold),
          ],
        ),
        if (booking.depositorName.isNotEmpty)
          Text.rich(
            TextSpan(
              style: text.body1Regular.copyWith(color: colors.labelNeutral),
              children: [
                const TextSpan(text: '입금자명  '),
                TextSpan(
                  text: booking.depositorName,
                  style: text.body1Medium.copyWith(color: colors.labelNormal),
                ),
              ],
            ),
          ),
        ShowMetaText([band, date.substring(5), channel]),
        if (cancelLabel != null)
          Text(
            cancelLabel,
            style: text.caption1SemiBold.copyWith(
              color: booking.cancelState == LiveBookingCancelState.cancelDone
                  ? colors.labelNeutral
                  : colors.statusDestructive,
            ),
          ),
      ],
    );

    return Container(
      padding: const EdgeInsets.only(bottom: AppSpacing.x3),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.lineNeutral)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showSelectionColumn)
            SizedBox(width: AppSelectionTokens.touchSize, child: selection),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: AppSpacing.x1_5,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(booking.name, style: text.body1Bold),
                          Semantics(
                            label: '전화번호 끝 네 자리 ${booking.phoneLast4}',
                            excludeSemantics: true,
                            child: Text(
                              booking.phoneLast4,
                              style: text.body1SemiBold.copyWith(
                                color: colors.labelAlternative,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    AppTag(label: statusLabel),
                    Semantics(
                      expanded: expanded,
                      child: AppIconButton(
                        key: ValueKey('live_booking_more_${booking.bookingId}'),
                        tooltip:
                            '${booking.name} 신청 상세 ${expanded ? '닫기' : '보기'}',
                        icon: AppIcon(
                          expanded
                              ? AppIcons.chevronDown
                              : AppIcons.concertMore,
                          size: AppSpacing.x4,
                        ),
                        onPressed: onToggleDetails,
                      ),
                    ),
                  ],
                ),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final button = action;
                    if (button == null) return payment;
                    // 금액·입금자 영역이 좁아지는 큰 글자 환경에서는 버튼을 다음 줄로 내린다.
                    final compact =
                        constraints.maxWidth <
                        MediaQuery.textScalerOf(context)
                                .scale(AppFontSize.body1) *
                            16;
                    if (compact) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: AppSpacing.x2,
                        children: [payment, button],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      spacing: AppSpacing.x2,
                      children: [
                        Expanded(child: payment),
                        button,
                      ],
                    );
                  },
                ),
                if (confirmation case final box?)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.x3),
                    child: box,
                  ),
                if (expanded)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.x3),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.backgroundAlternative,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.x3),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: AppSpacing.x2,
                          children: [
                            for (final (label, value) in [
                              ('초대 밴드', band),
                              ('신청 일시', date),
                              if (booking.paidAt case final at?)
                                ('입금 일시', _bookingTime(at)),
                              if (booking.canceledAt case final at?)
                                ('취소 일시', _bookingTime(at)),
                            ])
                              _DetailLine(label: label, value: value),
                            if (phoneNumber case final number?)
                              _DetailLine(
                                key: ValueKey(
                                  'live_booking_number_${booking.bookingId}',
                                ),
                                label: '연락처',
                                value: number,
                              ),
                            if (phoneAction case final phone?)
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: phone,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({super.key, required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: AppSpacing.x2,
    children: [
      Flexible(
        child: Text(
          label,
          style: context.textStyles.caption1Regular.copyWith(
            color: context.colors.labelAlternative,
          ),
        ),
      ),
      Expanded(
        flex: 2,
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: context.textStyles.caption1Medium,
        ),
      ),
    ],
  );
}

String _bookingTime(DateTime instant) {
  final date = instant.toUtc().add(const Duration(hours: 9));
  String two(int value) => value.toString().padLeft(2, '0');
  return '${date.year}.${two(date.month)}.${two(date.day)} ${two(date.hour)}:${two(date.minute)}';
}
