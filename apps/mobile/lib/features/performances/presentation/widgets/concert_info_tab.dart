import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/utils/date_format.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/show/show_header.dart';
import '../../../../shared/widgets/show/show_progress_card.dart';
import '../../models/concert_access.dart';
import '../../models/concert_detail.dart';
import '../../models/concert_status.dart';
import '../../models/concert_venue.dart';
import '../../models/recruitment_status.dart';
import '../providers/concert_participants_providers.dart';
import 'concert_delete_button.dart';
import 'concert_participants_preview.dart';
import 'concert_recruitment_overview.dart';
import 'concert_section.dart';
import 'concert_venue_map.dart';

/// 합동공연 페이지의 정보 탭 (Figma `정보탭_*`, 2217:122814·2217:123232).
/// 모집 요약·공연 정보·참여 밴드를 보인다. 순서 변경·셋리스트는 라인업 기능이 다룬다.
class ConcertInfoTab extends StatelessWidget {
  const ConcertInfoTab({
    super.key,
    required this.detail,
    this.ticketOverview,
    this.nativeAppKey,
    this.onBandTap,
    this.onViewLineup,
    this.teamDurationBuilder,
    this.onStartRecruitPost,
    this.onManageRecruitPost,
    this.onViewRecruitPost,
    this.onOpenReceivedInquiries,
    this.sectioned = false,
  });

  /// 상세 화면에서는 이 box를 공연 정보로 한정하고 나머지는 별도 sliver에 둔다.
  final bool sectioned;

  final ConcertDetail detail;
  final Widget? ticketOverview;
  final String? nativeAppKey;
  final ValueChanged<int>? onBandTap;

  /// 정보 탭에서 선택한 팀의 전체 셋리스트 길이를 읽는다.
  final Widget Function(int bandId)? teamDurationBuilder;
  final VoidCallback? onViewLineup;

  /// 공고가 없을 때 "모집 공고 올리기"를 누르면 부른다. null이면 카드를 보이지 않는다.
  final VoidCallback? onStartRecruitPost;

  /// 공고가 있을 때 "공고 관리"를 누르면 부른다. null이면 버튼을 보이지 않는다.
  final VoidCallback? onManageRecruitPost;

  /// 공고가 있을 때 "공고 보기"를 누르면 부른다. null이면 버튼을 보이지 않는다.
  final VoidCallback? onViewRecruitPost;
  final VoidCallback? onOpenReceivedInquiries;

  static const viewLineupKey = ValueKey('concertInfo_viewLineup');
  static const startRecruitPostKey = ValueKey('concertInfo_startRecruitPost');

  // Figma: 정보 줄의 이름 칸 40 + 간격 12. 주소도 오른쪽 값과 같은 곳에서 시작한다.
  static const _valueInset = 40.0 + AppSpacing.x3;

  // Figma 2217:123259에서 지정한 공연장 지도 미리보기 높이.
  static const _venueMapHeight = 120.0;

  bool get _hasVenueMap =>
      detail.coordinates != null &&
      detail.place != null &&
      nativeAppKey != null;

  /// 지도는 eager adapter에 유지하되, 긴 참여자 본문과 합성 경계를 공유하지 않는다.
  Widget buildSlivers(BuildContext context) => !_hasVenueMap
      ? SliverToBoxAdapter(child: RepaintBoundary(child: this))
      : SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(
              child: RepaintBoundary(child: _buildSummary(context)),
            ),
            SliverToBoxAdapter(child: RepaintBoundary(child: this)),
            SliverToBoxAdapter(
              child: RepaintBoundary(child: _buildParticipants(context)),
            ),
          ],
        );

  @override
  Widget build(BuildContext context) => sectioned && _hasVenueMap
      ? _buildVenue(context)
      : Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildSummary(context),
            _buildVenue(context),
            _buildParticipants(context),
          ],
        );

  Widget _buildSummary(BuildContext context) {
    final date = formatLocalDate(detail.performDate);
    final time = _timeRange(detail.startTime, detail.endTime);
    final ended = detail.status == ConcertStatus.ended;
    final hasTicketOverview = !ended && ticketOverview != null;
    final canManage = ConcertAccess(detail).canManage;
    final onStartRecruitPost = this.onStartRecruitPost;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ended)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.x5),
            child: _EndedConcertCard(
              concertId: detail.concertId,
              date: date,
              time: time,
            ),
          )
        else if (ticketOverview case final overview?) ...[
          overview,
          if (detail.recruitment != null &&
              (onManageRecruitPost != null ||
                  onViewRecruitPost != null ||
                  onOpenReceivedInquiries != null))
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.x5,
                0,
                AppSpacing.x5,
                AppSpacing.x3,
              ),
              child: Wrap(
                spacing: AppSpacing.x2,
                runSpacing: AppSpacing.x1,
                children: [
                  if (canManage && onManageRecruitPost != null)
                    AppButton(
                      label: '공고 관리',
                      size: AppButtonSize.small,
                      variant: AppButtonVariant.weak,
                      onPressed: onManageRecruitPost,
                    ),
                  if (onViewRecruitPost != null)
                    AppButton(
                      label: '공고 보기',
                      size: AppButtonSize.small,
                      variant: AppButtonVariant.weak,
                      onPressed: onViewRecruitPost,
                    ),
                  if (canManage &&
                      onOpenReceivedInquiries != null &&
                      detail.recruitment!.newInquiryCount > 0)
                    AppButton(
                      label: '새 문의 ${detail.recruitment!.newInquiryCount}건',
                      size: AppButtonSize.small,
                      onPressed: onOpenReceivedInquiries,
                    ),
                ],
              ),
            ),
        ] else if (detail.recruitment case final recruitment?)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.x5),
            child: ConcertRecruitmentOverview(
              recruitment: recruitment,
              concertStatus: detail.status,
              // 주최 대표자만 공고를 수정·마감·삭제한다 (기능명세서 13). 최종 판단은 서버가 한다.
              onManage: canManage ? onManageRecruitPost : null,
              onView: onViewRecruitPost,
              onOpenReceivedInquiries: canManage
                  ? onOpenReceivedInquiries
                  : null,
            ),
          )
        // 공연당 공고는 하나. 공고를 쓸 수 있는지는 서버가 최종 판단한다 (RECRUIT_002·006, AUTH_005).
        else if (onStartRecruitPost != null && canManage)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.x5),
            // Figma `정보탭_팀 모집 전` 1372:3929.
            child: ShowProgressCard(
              stage: ShowProgressStage.beforeRecruit,
              title: '함께할 팀을 모집해보세요',
              description: '공고를 올리면 팀 모집 탭에 노출되고, 관심 있는 팀이 문의할 수 있어요.',
              actions: [
                (label: '모집 공고 올리기', onPressed: onStartRecruitPost, icon: null),
              ],
            ),
          ),
        if (hasTicketOverview)
          Divider(
            key: const ValueKey('concertInfo_ticketDivider'),
            height: AppSpacing.x2_5,
            thickness: AppSpacing.x2_5,
            color: context.colors.fillStrong,
          ),
      ],
    );
  }

  Widget _buildVenue(BuildContext context) {
    final date = formatLocalDate(detail.performDate);
    final time = _timeRange(detail.startTime, detail.endTime);
    final place = detail.place;
    final coordinates = detail.coordinates;
    final mapKey = nativeAppKey;
    final hasTicketOverview =
        detail.status != ConcertStatus.ended && ticketOverview != null;
    return ConcertSection(
      key: const ValueKey('concertInfo_venue'),
      title: '공연 정보',
      compact: hasTicketOverview,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: hasTicketOverview ? AppSpacing.x1_5 : AppSpacing.x2_5,
        children: [
          ShowHeaderInfoRow(
            label: '날짜',
            value: date ?? _undecided,
            pending: date == null,
          ),
          ShowHeaderInfoRow(
            label: '시간',
            value: time ?? _undecided,
            pending: time == null,
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.x1,
            children: [
              ShowHeaderInfoRow(
                label: '장소',
                value: place ?? _undecided,
                pending: place == null,
              ),
              if (detail.address case final address?
                  when address.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: _valueInset),
                  child: Text(
                    address,
                    style: context.textStyles.caption1Medium.copyWith(
                      color: context.colors.labelNeutral,
                    ),
                  ),
                ),
              if (coordinates != null && place != null && mapKey != null)
                Padding(
                  padding: const EdgeInsets.only(left: _valueInset),
                  // Figma 2217:123259 — 주소와 정렬한 지도 미리보기.
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    child: ColoredBox(
                      color: context.colors.raisedSurface,
                      child: SizedBox(
                        height: _venueMapHeight,
                        child: Semantics(
                          label: '$place 위치 지도',
                          child: ConcertVenueMap(
                            embedded: true,
                            nativeAppKey: mapKey,
                            venue: ConcertVenue(
                              name: place,
                              address: detail.address ?? '',
                              latitude: coordinates.latitude,
                              longitude: coordinates.longitude,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (detail.rentalFee case final fee?) ...[
            ShowHeaderInfoRow(label: '대관비', value: _won(fee)),
            if (detail.recruitTeamCount >= 0)
              Padding(
                padding: const EdgeInsets.only(left: _valueInset),
                child: Text(
                  '팀당 약 ${_won(fee ~/ (detail.recruitTeamCount + 1))}',
                  style: context.textStyles.caption1Regular.copyWith(
                    color: context.colors.labelAlternative,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildParticipants(BuildContext context) {
    final ended = detail.status == ConcertStatus.ended;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConcertParticipantsPreview(
          concertId: detail.concertId,
          recruitTeamCount: detail.recruitTeamCount,
          readOnly: ended,
          recruiting:
              (detail.status == ConcertStatus.recruiting ||
                  detail.status == ConcertStatus.preparing) &&
              detail.recruitment?.status == RecruitmentStatus.recruiting,
          onBandTap: onBandTap,
          teamDurationBuilder: teamDurationBuilder,
          // 라인업의 "팀 추가하기"는 요약 카드와 같은 공고 작성·받은 문의 경로를 쓴다.
          onStartRecruitPost: onStartRecruitPost,
          onOpenReceivedInquiries: onOpenReceivedInquiries,
        ),
        if (onViewLineup case final openLineup?)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
            child: AppButton(
              key: viewLineupKey,
              label: '라인업 보기',
              onPressed: openLineup,
              variant: AppButtonVariant.weak,
            ),
          ),
        if (!ended)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.x5),
            child: ConcertDeleteButton(concertId: detail.concertId),
          ),
      ],
    );
  }
}

class _EndedConcertCard extends ConsumerWidget {
  const _EndedConcertCard({
    required this.concertId,
    required this.date,
    required this.time,
  });

  final int concertId;
  final String? date;
  final String? time;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teamCount = ref.watch(
      concertParticipantsProvider(concertId)
          .select((state) => state.asData?.value.teams.length),
    );
    final dateTime = [?date, ?time].join(' ');
    final summary = [
      if (dateTime.isNotEmpty) dateTime,
      if (teamCount != null) '$teamCount팀 참여',
    ].join(' · ');
    return Container(
      key: const ValueKey('concertInfo_ended'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.x3_5 + AppSpacing.x2,
        vertical: AppSpacing.x5,
      ),
      decoration: BoxDecoration(
        color: context.colors.raisedSurface,
        borderRadius: BorderRadius.circular(AppRadius.xxl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.x2,
        children: [
          Text(
            '공연이 끝났어요',
            style: context.textStyles.title2Bold.copyWith(
              color: context.colors.labelNormal,
            ),
          ),
          Text(
            [
              if (summary.isNotEmpty) summary,
              '지난 공연은 정보를 수정할 수 없어요. 기록으로 남아요.',
            ].join('\n'),
            style: context.textStyles.body1Regular.copyWith(
              color: context.colors.labelNeutral,
            ),
          ),
        ],
      ),
    );
  }
}

/// Figma: 정해지지 않은 값.
const _undecided = '미정';

/// 시작·종료가 모두 있으면 `19:00 – 21:00`(Figma 2217:123232), 시작만 있으면 시작 시간. 시작이 없으면 미정(null).
String? _timeRange(String? start, String? end) {
  final from = formatLocalTime(start);
  if (from == null) return null;
  final to = formatLocalTime(end);
  return to == null ? from : '$from – $to';
}

/// 원 단위 금액을 천 단위 쉼표와 함께 표시한다.
String _won(int value) =>
    '${value.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (match) => '${match[1]},')}원';
