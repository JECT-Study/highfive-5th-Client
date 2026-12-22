import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/show/show_lineup_item.dart';
import '../../models/concert_genre_label.dart';
import '../../models/concert_participant.dart';
import 'concert_section.dart';
import 'concert_thumbnail.dart';

/// 정보 탭의 라인업 (Figma `라인업` Section, 2220:137235). 서버 순서대로 팀 카드를 시간축 옆에 쌓는다.
/// 라인업 응답에는 팀별 시각이 없어 모든 팀이 한 시점(미정)을 함께 쓴다.
/// 목록 응답으로 곡 요약을 그리고, 팀을 누르면 그 팀의 셋리스트를 연다.
class ConcertSetlistPreview extends StatelessWidget {
  const ConcertSetlistPreview({super.key, required this.teams, this.onBandTap});

  final List<ConcertParticipant> teams;
  final ValueChanged<int>? onBandTap;

  static const timeLabelKey = ValueKey('concertLineup_time');
  static const startMarkerKey = ValueKey('concertLineup_startMarker');

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final openBand = onBandTap;
    final cards = [
      for (final team in teams)
        if (team.setlistTotalCount case final count?)
          ShowLineupItem(
            key: ValueKey(team.bandId),
            name: team.name,
            roleLabel: team.isHost ? '주최' : null,
            // Figma `Line up` 2220:137252: 주최 태그 Blue-500, 곡 태그 Background/Normal.
            roleTagBackgroundColor: colors.fillEmphasis,
            roleTagForegroundColor: colors.labelNormal,
            setListTagBackgroundColor: colors.backgroundNormal,
            // 응답에 있는 장르·인원·곡 수만 싣는다.
            details: [
              ...team.genres
                  .map(
                    (code) => concertGenreLabel(
                      code,
                      genreCustomName: team.genreCustomName,
                    ),
                  )
                  .nonNulls,
              if (team.memberCount case final members?) '$members명',
              '$count곡',
            ],
            image: concertBandThumbnail(context, team.profileImageUrl),
            setList: team.setlistPreview,
            setListMoreLabel: count > team.setlistPreview.length
                ? '+${count - team.setlistPreview.length}'
                : null,
            onTap: openBand == null ? null : () => openBand(team.bandId),
          ),
    ];
    if (cards.isEmpty) return const SizedBox.shrink();
    return ConcertSection(
      title: '라인업',
      summary: '${cards.length}팀 · 시간 미정',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, card) in cards.indexed)
            _TimelineRow(
              showTime: i == 0,
              gap: i < cards.length - 1
                  ? AppSpacing.x3_5
                  : 0, // Figma: 카드 사이 14
              child: card,
            ),
        ],
      ),
    );
  }
}

// Figma 2220:137235 WrapList에서 구역 여백 20을 뺀 위치.
const _cardInset = 70.0; // 카드 시작 (x90)
const _timeWidth = 42.0; // 시간 글자 칸. 42 + 간격 6 + 점 반지름 4 = 점 가운데 52 (x72).
const _markerSize = 8.0; // Figma: 점 8
const _markerCenter = 24.5; // Figma: 첫 점 y20.5 + 반지름 4. 첫 카드의 이름 줄 높이다.

/// 라인업 한 줄. 모든 팀이 한 시점을 함께 써서 시간과 점은 첫 줄([showTime])에만 둔다.
class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.showTime,
    required this.gap,
    required this.child,
  });

  final bool showTime;
  final double gap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Padding(
          padding: EdgeInsets.only(left: _cardInset, bottom: gap),
          child: child,
        ),
        if (showTime)
          Positioned(
            left: 0,
            top: 0,
            height: _markerCenter * 2,
            child: Row(
              spacing: AppSpacing.x1_5,
              children: [
                SizedBox(
                  width: _timeWidth,
                  child: Text(
                    '미정',
                    key: ConcertSetlistPreview.timeLabelKey,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textStyles.body1Regular.copyWith(
                      color: colors.labelNeutral,
                    ),
                  ),
                ),
                SizedBox.square(
                  key: ConcertSetlistPreview.startMarkerKey,
                  dimension: _markerSize,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.staticWhite,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
