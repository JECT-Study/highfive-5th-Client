import 'package:flutter/material.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/home/home_show_card.dart';

/// 선택한 실제 공연의 표시값을 그린다. 이동 콜백은 현재 공연과 권한을 아는 쪽이 제공한다.
class LiveHomeConcertCard extends StatelessWidget {
  const LiveHomeConcertCard({
    super.key,
    required this.title,
    required this.statusLabel,
    required this.type,
    required this.isHost,
    required this.onOpenDetail,
    this.details = const [],
    this.poster,
    this.bands = const [],
    this.stats = const [],
    this.nextSchedule,
    this.onOpenTickets,
    this.onOpenEntry,
    this.exceededSalesLimit,
    this.notice,
    this.onRetry,
  });

  final String title;
  final String statusLabel;
  final HomeShowCardType type;
  final bool isHost;
  final VoidCallback onOpenDetail;
  final List<String> details;
  final ImageProvider? poster;
  final List<HomeShowBand> bands;
  final List<HomeShowStat> stats;
  final HomeShowStat? nextSchedule;
  final VoidCallback? onOpenTickets;
  final VoidCallback? onOpenEntry;
  final int? exceededSalesLimit;
  final String? notice;
  final VoidCallback? onRetry;

  static const retryKey = ValueKey('homeOperations_retryCard');

  @override
  Widget build(BuildContext context) {
    final hasEntry = onOpenEntry != null;
    final hasTickets = onOpenTickets != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x2,
      children: [
        HomeShowCard(
          title: title,
          statusLabel: statusLabel,
          roleLabel: isHost ? '주최' : '참여',
          type: type,
          details: details,
          poster: poster,
          bandsTitle: bands.isEmpty ? null : '함께 공연하는 밴드',
          bands: bands,
          stats: stats,
          nextSchedule: nextSchedule,
          onTap: onOpenDetail,
          primaryLabel: hasEntry ? '입장 QR 스캔' : (hasTickets ? '티켓 관리' : null),
          onPrimaryPressed: onOpenEntry ?? onOpenTickets,
          secondaryLabel: hasEntry && hasTickets ? '티켓 관리' : null,
          onSecondaryPressed: hasEntry ? onOpenTickets : null,
        ),
        if (exceededSalesLimit case final limit?)
          Semantics(
            liveRegion: true,
            child: AppNotice(
              message: '판매 한도 $limit매를 초과했어요.',
              type: AppNoticeType.warning,
            ),
          ),
        if (notice case final message?)
          Semantics(
            liveRegion: true,
            child: AppNotice(
              message: message,
              actionLabel: onRetry == null ? null : '다시 시도',
              actionKey: retryKey,
              onAction: onRetry,
            ),
          ),
      ],
    );
  }
}
