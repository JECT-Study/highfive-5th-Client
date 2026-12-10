import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/entry_ticket.dart';
import '../../models/live_entry.dart';
import '../providers/live_entry_providers.dart';
import 'entry_status_display.dart';

final _endedEntryStatusProvider = FutureProvider.autoDispose
    .family<LiveEntryStatus, int>(
      (ref, id) => ref.watch(liveEntryRepositoryProvider).status(id),
      retry: (_, _) => null,
      dependencies: [liveEntryRepositoryProvider],
    );

/// 종료된 공연의 입장 현황만 한 번 읽는다.
class EndedEntrySummary extends ConsumerWidget {
  const EndedEntrySummary({super.key, required this.concertId});

  final int concertId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = _endedEntryStatusProvider(concertId);
    return ref
        .watch(provider)
        .when(
          loading: () => const LoadingView(),
          error: (error, _) => switch (error) {
            ApiException(statusCode: 401 || 403) ||
            ApiException(
              code: 'TICKET_001' || 'CONCERT_001',
            ) => const AppNotice(
              key: ValueKey('endedEntry_denied'),
              message: '이 공연의 입장 현황을 볼 수 없어요.',
            ),
            _ => ErrorView(
              message: '입장 현황을 불러오지 못했어요.',
              actionLabel: '입장 현황 다시 조회',
              actionKey: const ValueKey('endedEntry_retry'),
              onAction: () => ref.invalidate(provider),
            ),
          },
          data: (status) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.x2,
            children: [
              EntryStatusDisplay(
                totals: EntryTotals(
                  entered: status.enteredCount,
                  confirmed: status.confirmedCount,
                ),
              ),
              if (status.overLimit)
                AppNotice(
                  message: '판매 한도 ${status.salesLimit}매를 초과했어요.',
                  type: AppNoticeType.warning,
                ),
            ],
          ),
        );
  }
}
