import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/live_booking.dart';
import '../view_models/live_booking_view_model.dart';
import 'ticket_price_format.dart';

/// 관객 개인정보를 조회하지 않고 티켓 관리 탭에 전체·밴드별 정산 금액을 표시한다.
/// Figma `PaymentStatus` (2216:135004): 입금 확인 합계를 크게 보이고 취소분을 아래에 적는다.
class LiveBookingSummaryCard extends ConsumerWidget {
  const LiveBookingSummaryCard({
    super.key,
    required this.concertId,
    this.compact = false,
  });

  final bool compact;

  final int concertId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = liveBookingSummaryProvider(concertId);
    final colors = context.colors;
    final text = context.textStyles;
    final secondary = text.body1Regular.copyWith(
      color: colors.labelAlternative,
    );
    return ref
        .watch(provider)
        .when(
          skipLoadingOnReload: false,
          loading: () => const LoadingView(),
          error: (_, _) => ErrorView(
            message: '입금 집계를 불러오지 못했어요.',
            actionLabel: '집계 다시 시도',
            actionKey: const ValueKey('live_booking_summary_retry'),
            onAction: () => ref.invalidate(provider),
          ),
          data: (summary) => Padding(
            key: const ValueKey('live_booking_summary'),
            padding: compact
                ? const EdgeInsets.fromLTRB(
                    AppSpacing.x4,
                    0,
                    AppSpacing.x4,
                    AppSpacing.x3,
                  )
                : const EdgeInsets.all(AppSpacing.x4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.x2_5,
              children: [
                Row(
                  spacing: AppSpacing.x2,
                  children: [
                    Text(
                      '입금 확인',
                      style: text.body1Medium.copyWith(
                        color: colors.labelAlternative,
                      ),
                    ),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: formatTicketAmount(summary.total.amount),
                              style: text.head,
                            ),
                            const WidgetSpan(
                              child: SizedBox(width: AppSpacing.x0_5),
                            ),
                            TextSpan(text: '원', style: text.title1Bold),
                          ],
                        ),
                        textAlign: TextAlign.end,
                        style: TextStyle(color: colors.labelNormal),
                      ),
                    ),
                  ],
                ),
                if (_canceledNote(summary.total) case final note?)
                  Text(
                    note,
                    style: text.caption1Medium.copyWith(
                      color: colors.labelAlternative,
                    ),
                  ),
                if (!compact) ...[
                  Divider(color: colors.lineNeutral),
                  for (final (label, value) in [
                    for (final band in summary.bands)
                      (band.bandName, band.amount),
                    ('초대 밴드 없음', summary.none),
                  ])
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpacing.x1,
                      children: [
                        Row(
                          spacing: AppSpacing.x2,
                          children: [
                            Expanded(child: Text(label, style: secondary)),
                            Text(
                              formatTicketPrice(value.amount),
                              style: text.body1SemiBold,
                            ),
                          ],
                        ),
                        if (_canceledNote(value) case final note?)
                          Text(
                            note,
                            style: text.caption1Regular.copyWith(
                              color: colors.labelAlternative,
                            ),
                          ),
                      ],
                    ),
                ],
              ],
            ),
          ),
        );
  }

  String? _canceledNote(LiveBookingAmount amount) {
    if (amount.canceledQuantity <= 0 && amount.canceledAmount <= 0) return null;
    return '취소 ${amount.canceledQuantity}매 (${formatTicketPrice(amount.canceledAmount)})는 금액에서 빠져요.';
  }
}
