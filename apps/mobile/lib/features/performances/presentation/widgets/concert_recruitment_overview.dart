import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../shared/utils/date_format.dart';
import '../../../../shared/widgets/show/show_action_row.dart';
import '../../../../shared/widgets/show/show_progress_card.dart';
import '../../models/concert_detail.dart';
import '../../models/concert_status.dart';
import '../../models/recruitment_status.dart';

/// 공연 상세의 모집 공고 요약. 공고 보기와, 주최 대표자에게는 공고 관리 버튼을 보인다 (Figma 1297:6169).
/// Figma `ProgressCard`(2217:123232)를 재사용한다.
class ConcertRecruitmentOverview extends StatelessWidget {
  const ConcertRecruitmentOverview({
    super.key,
    required this.recruitment,
    required this.concertStatus,
    this.onManage,
    this.onView,
    this.onOpenReceivedInquiries,
  });

  final ConcertRecruitment recruitment;
  final ConcertStatus concertStatus;

  /// 공고 관리 시트를 연다. null이면 버튼을 보이지 않는다.
  final VoidCallback? onManage;

  /// 공고 상세 화면을 연다. null이면 버튼을 보이지 않는다.
  final VoidCallback? onView;
  final VoidCallback? onOpenReceivedInquiries;

  @override
  Widget build(BuildContext context) {
    final joined = recruitment.joinedTeamCount;
    final remaining = math.max(0, recruitment.recruitTeamCount - joined);
    // API의 joinedTeamCount는 주최 팀을 제외한다.
    final confirmed = joined + 1;
    final title = switch (recruitment.status) {
      RecruitmentStatus.recruiting
          when remaining > 0 &&
              (concertStatus == ConcertStatus.recruiting ||
                  concertStatus == ConcertStatus.preparing) =>
        '$confirmed팀 확정, $remaining팀 더 모집 중',
      RecruitmentStatus.closed => '$confirmed팀 확정, 모집 마감',
      RecruitmentStatus.recruiting ||
      RecruitmentStatus.unknown => '$confirmed팀 확정',
    };
    final deadline = formatLocalDate(recruitment.deadline);
    final newInquiries = '새 문의 ${recruitment.newInquiryCount}건';
    return ShowProgressCard(
      stage: switch (concertStatus) {
        ConcertStatus.preparing
            when recruitment.status == RecruitmentStatus.recruiting =>
          ShowProgressStage.recruiting,
        ConcertStatus.preparing ||
        ConcertStatus.beforeRecruit ||
        ConcertStatus.unknown => ShowProgressStage.beforeRecruit,
        ConcertStatus.recruiting => ShowProgressStage.recruiting,
        ConcertStatus.selling ||
        ConcertStatus.salePaused ||
        ConcertStatus.saleClosed => ShowProgressStage.ticketSales,
        ConcertStatus.ended => ShowProgressStage.showDay,
      },
      title: title,
      // 날짜 자체를 보여 주므로 앱을 켜 둔 채 자정이 지나도 오래된 D-day가 남지 않는다.
      description: deadline == null ? null : '공고 마감 $deadline',
      details: [
        if (recruitment.newInquiryCount > 0 && onOpenReceivedInquiries == null)
          newInquiries,
      ],
      info: recruitment.newInquiryCount > 0 && onOpenReceivedInquiries != null
          ? ShowActionRow(
              type: ShowActionRowType.inquiry,
              title: newInquiries,
              actionLabel: '확인하기',
              onAction: onOpenReceivedInquiries,
            )
          : null,
      actions: [
        if (onManage case final onManage?)
          (label: '공고 관리', onPressed: onManage, icon: null),
        if (onView case final onView?)
          (label: '공고 보기', onPressed: onView, icon: null),
      ],
    );
  }
}
