import 'package:flutter/material.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/utils/date_format.dart';
import '../../../../shared/widgets/app_band_card.dart';
import '../../../../shared/widgets/app_tag.dart';
import '../../models/band_profile.dart';
import 'band_profile_sections.dart';

/// Figma `우리 밴드 공연`(2216:137759). 공연마다 공통 `AppBandCard` 한 장.
class BandConcertsSection extends StatelessWidget {
  const BandConcertsSection({
    super.key,
    required this.concerts,
    required this.today,
    this.onConcertTap,
  });

  final List<BandConcert> concerts;

  /// D-day 기준 날짜. 시각은 보지 않는다.
  final DateTime today;

  /// 카드를 누르면 그 공연 페이지로 간다. null이면 카드를 누를 수 없다.
  final ValueChanged<int>? onConcertTap;

  @override
  Widget build(BuildContext context) {
    final onTap = onConcertTap;
    return BandProfileSection(
      title: '우리 밴드 공연',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.x2_5,
        children: [
          for (final concert in concerts)
            AppBandCard(
              title: concert.title,
              date: formatLocalMonthDay(concert.performDate) ?? '날짜 미정',
              time: formatLocalTime(concert.startTime),
              place: _place(concert),
              tags: _tags(concert),
              poster: switch (concert.posterImageUrl) {
                final url? => NetworkImage(url),
                null => null,
              },
              onTap: onTap == null ? null : () => onTap(concert.concertId),
            ),
        ],
      ),
    );
  }

  /// Figma `서울 마포구 · 3팀`. 카드의 구분 점 뒤 한 칸에 지역과 팀 수를 함께 넣는다.
  static String? _place(BandConcert concert) {
    final parts = [
      ?concert.region,
      if (concert.teamCount case final count?) '$count팀',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  /// 태그 순서는 Figma대로 티켓 상태 → 주최 → D-day.
  /// 마감 상태와 공연 당일 표기는 시안에 없어 달지 않는다 (내 공연 목록과 같다).
  List<AppBandCardTag> _tags(BandConcert concert) {
    final days = daysUntilLocalDate(concert.performDate, today);
    return [
      ?switch (concert.ticketStatus) {
        BandConcertTicketStatus.onSale => (
          label: '티켓 판매 중',
          style: AppTagStyle.filled,
        ),
        BandConcertTicketStatus.beforeSale => (
          label: '티켓 전',
          style: AppTagStyle.outlined,
        ),
        BandConcertTicketStatus.closed => null,
      },
      if (concert.isHost) (label: '주최', style: AppTagStyle.neutral),
      if (days != null && days > 0)
        (label: 'D - $days', style: AppTagStyle.neutral),
    ];
  }
}
