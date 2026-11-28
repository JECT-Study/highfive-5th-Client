import 'package:flutter/material.dart';

import '../../../../shared/widgets/home/home_show_card.dart';
import '../../models/home_show_phase.dart';

/// 홈은 표시값과 콜백만 받는다. 입금·입장 기능과 원장은 app에서 조립한다.
class HomeConcertCard extends StatelessWidget {
  const HomeConcertCard({
    super.key,
    required this.phase,
    required this.title,
    required this.details,
    required this.bands,
    required this.stats,
    required this.canReadStatus,
    required this.canReadSales,
    this.nextSchedule,
    this.onApplication,
    this.onEntry,
    this.entryLabel = '현장 입장',
  });

  final HomeShowPhase phase;
  final String title;
  final List<String> details;
  final List<HomeShowBand> bands;
  final List<HomeShowStat> stats;
  final bool canReadStatus;
  final bool canReadSales;
  final HomeShowStat? nextSchedule;
  final VoidCallback? onApplication;
  final VoidCallback? onEntry;
  final String entryLabel;

  @override
  Widget build(BuildContext context) {
    final day =
        phase == HomeShowPhase.dayOpen || phase == HomeShowPhase.dayClosed;
    return HomeShowCard(
      key: ValueKey('home_card_${phase.name}'),
      title: title,
      statusLabel: !canReadStatus && !canReadSales
          ? '권한 없음'
          : switch (phase) {
              HomeShowPhase.beforeSales => '티켓 판매 전',
              HomeShowPhase.selling => '티켓 판매 중',
              HomeShowPhase.dayOpen => '공연 당일',
              HomeShowPhase.dayClosed => '현장 판매 마감',
            },
      roleLabel: canReadStatus
          ? '주최'
          : canReadSales
          ? '현장 입금 담당'
          : null,
      type: switch (phase) {
        HomeShowPhase.beforeSales => HomeShowCardType.ticket,
        HomeShowPhase.selling => HomeShowCardType.summary,
        HomeShowPhase.dayOpen ||
        HomeShowPhase.dayClosed => HomeShowCardType.dDay,
      },
      details: details,
      bandsTitle: phase == HomeShowPhase.beforeSales && canReadStatus
          ? '함께 공연하는 밴드'
          : null,
      bands: phase == HomeShowPhase.beforeSales && canReadStatus
          ? bands
          : const [],
      stats: canReadStatus && phase != HomeShowPhase.beforeSales
          ? stats
          : const [],
      nextSchedule: canReadStatus && phase == HomeShowPhase.selling
          ? nextSchedule
          : null,
      secondaryLabel: day
          ? (phase == HomeShowPhase.dayClosed ? '현장 신청 마감' : '현장 신청 QR')
          : null,
      onSecondaryPressed: phase == HomeShowPhase.dayOpen ? onApplication : null,
      primaryLabel: day ? entryLabel : null,
      onPrimaryPressed: day ? onEntry : null,
    );
  }
}
