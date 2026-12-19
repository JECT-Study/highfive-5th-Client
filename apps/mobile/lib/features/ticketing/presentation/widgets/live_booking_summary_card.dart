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

/// 명단은 선택한 초대 팀의 입금 금액을, 종료 집계는 전체와 팀별 금액을 함께 표시한다.
/// Figma `PaymentStatus` (2216:135004): 입금 확인 합계를 크게 보이고 취소분을 아래에 적는다.
class LiveBookingSummaryCard extends ConsumerWidget {
  const LiveBookingSummaryCard({
    super.key,
    required this.concertId,
    this.compact = false,
    this.band,
  });

  final bool compact;
  final LiveBookingBand? band;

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
          data: (summary) {
            // 명단과 집계의 응답 시점이 다를 수 있어 누락된 팀을 전체 금액이나 0원으로 대체하지 않는다.
            final selected = band;
            final amount = switch (selected) {
              null => summary.total,
              (id: null, label: _) => summary.none,
              (id: final id, label: _) =>
                summary.bands
                    .where((team) => team.bandId == id)
                    .firstOrNull
                    ?.amount,
            };
            return Padding(
              key: const ValueKey('live_booking_summary'),
              padding: compact
                  ? EdgeInsets.zero
                  : const EdgeInsets.all(AppSpacing.x4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.x2_5,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpacing.x2,
                    children: [
                      Text(
                        selected == null ? '입금확인' : '${selected.label} · 입금확인',
                        style: text.body1Medium.copyWith(
                          color: colors.labelAlternative,
                        ),
                      ),
                      if (amount == null)
                        Text('집계 없음', style: text.body1Medium)
                      else
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: formatTicketAmount(amount.amount),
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
                    ],
                  ),
                  if (_canceledNote(amount) case final note?)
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
            );
          },
        );
  }

  String? _canceledNote(LiveBookingAmount? amount) {
    if (amount == null) return null;
    if (amount.canceledQuantity <= 0 && amount.canceledAmount <= 0) return null;
    return '취소 ${amount.canceledQuantity}매 (${formatTicketPrice(amount.canceledAmount)})는 금액에서 빠져요.';
  }
}
