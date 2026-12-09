import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../view_models/live_booking_view_model.dart';

/// 관객 개인정보를 조회하지 않고 티켓 관리 탭에 전체·밴드별 정산 금액을 표시한다.
class LiveBookingSummaryCard extends ConsumerWidget {
  const LiveBookingSummaryCard({super.key, required this.concertId});

  final int concertId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = liveBookingSummaryProvider(concertId);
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
          data: (summary) => Container(
            key: const ValueKey('live_booking_summary'),
            padding: const EdgeInsets.all(AppSpacing.x4),
            decoration: BoxDecoration(
              color: context.colors.backgroundAlternative,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.x2,
              children: [
                Text('입금 집계', style: context.textStyles.title2SemiBold),
                for (final (label, value) in [
                  ('전체', summary.total),
                  for (final band in summary.bands)
                    (band.bandName, band.amount),
                  ('초대 밴드 없음', summary.none),
                ]) ...[
                  Text(
                    '$label  ${value.amount}원',
                    style: context.textStyles.body1Medium,
                  ),
                  if (value.canceledQuantity > 0 || value.canceledAmount > 0)
                    Text(
                      '취소 ${value.canceledQuantity}매(${value.canceledAmount}원)는 금액에서 빠져요.',
                      style: context.textStyles.caption1Regular,
                    ),
                ],
              ],
            ),
          ),
        );
  }
}
