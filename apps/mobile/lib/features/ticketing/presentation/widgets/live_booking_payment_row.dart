import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_component_tokens.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_tag.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/replay_mask.dart';
import '../../../../shared/widgets/show/show_meta_text.dart';
import '../../models/live_booking.dart';

import 'ticket_price_format.dart';

/// 한 신청에 대해 대조할 금액·매수·입금자와 그 신청에 가능한 동작을 함께 놓는다.
class LiveBookingPaymentRow extends StatelessWidget {
  const LiveBookingPaymentRow({
    super.key,
    required this.booking,
    required this.statusLabel,
    required this.showPaymentDetails,
    required this.expanded,
    required this.onToggleDetails,
    required this.showSelectionColumn,
    this.paymentNote,
    this.selection,
    this.action,
    this.phoneAction,
    this.phoneNumber,
  });

  final LiveBooking booking;
  final String statusLabel;
  final bool showPaymentDetails;
  final bool expanded;

  /// 전체 번호를 볼 수 없는 계정에는 상세를 여는 더보기 버튼을 두지 않는다.
  final VoidCallback? onToggleDetails;
  final bool showSelectionColumn;
  final String? paymentNote;
  final Widget? selection;
  final Widget? action;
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
    final date = formatBookingTime(booking.appliedAt);

    if (!showPaymentDetails) {
      return _MemberBookingRow(booking: booking, statusLabel: statusLabel);
    }

    final amount = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.x2_5,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(formatTicketPrice(booking.amount), style: text.title2SemiBold),
            Text('${booking.quantity}매', style: text.body1Medium),
          ],
        ),
        if (booking.depositorName.isNotEmpty)
          Text(
            '입금자명 ${booking.depositorName}',
            style: text.body1Medium.copyWith(color: colors.labelNeutral),
          ),
      ],
    );
    final indent = showSelectionColumn ? AppSelectionTokens.touchSize : 0.0;
    final metadata = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ShowMetaText([band, date.substring(5), channel]),
        if (paymentNote case final note?)
          Text(
            note,
            style: text.caption1Regular.copyWith(color: colors.labelSupporting),
          ),
      ],
    );
    final tag = AppTag(label: statusLabel);
    final button = action;
    return LayoutBuilder(
      builder: (context, constraints) {
        // 확대 시 체크 칸 아래까지 금액과 매수를 펼친다. 선택 전후에 같은
        // 배치를 써서 하단 바가 나타날 때도 단건 버튼이 움직이지 않는다.
        final compact =
            constraints.maxWidth - indent <
            MediaQuery.textScalerOf(context).scale(AppFontSize.body1) * 18;
        final identity = Row(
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
                    child: ReplayMask(
                      child: Text(
                        booking.phoneLast4,
                        style: text.body1SemiBold.copyWith(
                          color: colors.labelAlternative,
                        ),
                      ),
                    ),
                  ),
                  if (compact) tag,
                ],
              ),
            ),
            if (!compact) tag,
            if (onToggleDetails case final toggle?)
              Semantics(
                expanded: expanded,
                child: AppIconButton(
                  key: ValueKey('live_booking_more_${booking.bookingId}'),
                  tooltip: '${booking.name} 신청 상세 ${expanded ? '닫기' : '보기'}',
                  icon: AppIcon(
                    expanded ? AppIcons.chevronDown : AppIcons.concertMore,
                    size: AppSpacing.x4,
                  ),
                  onPressed: toggle,
                ),
              ),
          ],
        );
        final payment = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.x2,
          children: [
            amount,
            if (compact && paymentNote == null && button != null) button,
            metadata,
            if (compact && paymentNote != null && button != null) button,
          ],
        );
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.x5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (showSelectionColumn)
                    SizedBox(width: indent, child: selection),
                  Expanded(child: identity),
                ],
              ),
              Padding(
                padding: EdgeInsetsDirectional.only(
                  start: compact ? 0 : indent,
                ),
                child: compact || button == null
                    ? payment
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        spacing: AppSpacing.x2,
                        children: [
                          Expanded(child: payment),
                          button,
                        ],
                      ),
              ),
              if (expanded)
                Padding(
                  padding: EdgeInsetsDirectional.only(
                    start: compact ? 0 : indent,
                    top: AppSpacing.x3,
                  ),
                  child: _details(context, band, date),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _details(BuildContext context, String band, String date) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.backgroundAlternative,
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
                ('입금 일시', formatBookingTime(at)),
              if (booking.canceledAt case final at?)
                ('취소 일시', formatBookingTime(at)),
            ])
              _DetailLine(label: label, value: value),
            if (phoneNumber case final number?)
              ReplayMask(
                child: _DetailLine(
                  key: ValueKey('live_booking_number_${booking.bookingId}'),
                  label: '연락처',
                  value: number,
                ),
              ),
            if (phoneAction case final phone?)
              Align(alignment: AlignmentDirectional.centerEnd, child: phone),
          ],
        ),
      ),
    );
  }
}

/// 일반 팀원용 행에는 이름과 상태, 신청 금액과 시각만 사용한다.
class _MemberBookingRow extends StatelessWidget {
  const _MemberBookingRow({required this.booking, required this.statusLabel});
  final LiveBooking booking;
  final String statusLabel;

  @override
  Widget build(BuildContext context) {
    final text = context.textStyles;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.x2_5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.x2_5,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final identity = Wrap(
                spacing: AppSpacing.x1_5,
                runSpacing: AppSpacing.x1,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(booking.name, style: text.title2SemiBold),
                  AppTag(label: statusLabel),
                ],
              );
              final amount = Text(
                formatTicketPrice(booking.amount),
                style: text.title2SemiBold,
              );
              if (constraints.maxWidth <
                  MediaQuery.textScalerOf(context).scale(AppFontSize.title2) *
                      17) {
                return Column(
                  spacing: AppSpacing.x1,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [identity, amount],
                );
              }
              return Row(
                spacing: AppSpacing.x2,
                children: [
                  Expanded(child: identity),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth * .45,
                    ),
                    child: amount,
                  ),
                ],
              );
            },
          ),
          Text(
            formatBookingTime(booking.appliedAt).substring(5),
            style: text.caption1Regular.copyWith(
              color: context.colors.labelNeutral,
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

/// 서버의 신청·입금·취소 시각을 한국 시간 `2026.12.08 13:20` 형식으로 바꾼다.
String formatBookingTime(DateTime instant) {
  final date = instant.toUtc().add(const Duration(hours: 9));
  String two(int value) => value.toString().padLeft(2, '0');
  return '${date.year}.${two(date.month)}.${two(date.day)} ${two(date.hour)}:${two(date.minute)}';
}
