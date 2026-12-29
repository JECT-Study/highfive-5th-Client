import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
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
    this.selling = false,
    this.details = const [],
    this.poster,
    this.bands = const [],
    this.stats = const [],
    this.nextSchedule,
    this.onOpenTickets,
    this.onOpenEntry,
    this.onOpenApplicationQr,
    this.applicationNotice,
    this.recruiting = false,
    this.startTime,
    this.exceededSalesLimit,
    this.notice,
    this.onRetry,
  });

  final String title;
  final String statusLabel;
  final HomeShowCardType type;
  final bool isHost;
  final bool selling;
  final VoidCallback onOpenDetail;
  final List<String> details;
  final ImageProvider? poster;
  final List<HomeShowBand> bands;
  final List<HomeShowStat> stats;
  final HomeShowStat? nextSchedule;
  final VoidCallback? onOpenTickets;
  final VoidCallback? onOpenEntry;
  final VoidCallback? onOpenApplicationQr;
  final String? applicationNotice;
  final bool recruiting;
  final String? startTime;
  final int? exceededSalesLimit;
  final String? notice;
  final VoidCallback? onRetry;

  static const retryKey = ValueKey('homeOperations_retryCard');

  @override
  Widget build(BuildContext context) {
    final day = type == HomeShowCardType.dDay;
    final beforeSale = type == HomeShowCardType.ticket;
    final showStart = day && startTime != null;
    final create = beforeSale && isHost ? onOpenTickets : null;
    final entry = day ? onOpenEntry : null;
    final qr = day && applicationNotice == null ? onOpenApplicationQr : null;
    // 홈 가로 목록에서는 카드가 같은 높이를 쓰고, 알림은 그 아래에 따로 붙는다.
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x2,
      children: [
        HomeShowCard(
          title: showStart ? '오늘 $startTime 공연이에요!' : title,
          statusLabel: statusLabel,
          roleLabel: day ? null : (isHost ? '주최' : '참여'),
          type: type,
          details: showStart ? [title] : details,
          poster: poster,
          bandsTitle: bands.isNotEmpty || recruiting ? '함께 공연하는 밴드' : null,
          bands: bands,
          openSlotLabel: recruiting ? '모집 중' : null,
          stats: [
            ...stats,
            if (type == HomeShowCardType.summary) ?nextSchedule,
          ],
          onTap: onOpenDetail,
          primaryLabel: entry != null
              ? '현장 입장 시작'
              : create != null
              ? '티켓 신청 페이지 만들기'
              : null,
          onPrimaryPressed: entry ?? create,
          secondaryLabel: qr != null ? '티켓 신청 페이지 QR' : null,
          onSecondaryPressed: qr,
          applicationNotice: day ? applicationNotice : null,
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
    if (!selling || type != HomeShowCardType.summary) return content;

    // 판매 중인 요약 카드의 상태 태그에만 적용한다. 주최·참여 태그는 기본색을 쓴다.
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        extensions: [
          ...theme.extensions.values,
          context.colors.copyWith(
            entryAvailableSurface: AppColors.concertDark.primaryTintSurface,
            entryAvailableLabel: AppColors.concertDark.accentText,
          ),
        ],
      ),
      child: content,
    );
  }
}
