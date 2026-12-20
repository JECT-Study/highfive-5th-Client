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
/// 목록 응답으로 곡 요약을 그리고, 사용자가 선택한 팀의 연주 시간만 불러온다.
class ConcertSetlistPreview extends StatefulWidget {
  const ConcertSetlistPreview({
    super.key,
    required this.teams,
    this.teamDurationBuilder,
    this.showPendingSlot = false,
    this.onAddTeam,
  });

  final List<ConcertParticipant> teams;
  final Widget Function(int bandId)? teamDurationBuilder;

  /// 빈 자리가 남아 있으면 마지막에 합류 대기 줄과 끝 표시를 둔다.
  final bool showPendingSlot;

  /// 대기 줄 아래 "팀 추가하기". [showPendingSlot]일 때만 보인다.
  final VoidCallback? onAddTeam;

  static const timeLabelKey = ValueKey('concertLineup_time');
  static const startMarkerKey = ValueKey('concertLineup_startMarker');
  static const endMarkerKey = ValueKey('concertLineup_endMarker');
  static const axisLineKey = ValueKey('concertLineup_axis');

  @override
  State<ConcertSetlistPreview> createState() => _ConcertSetlistPreviewState();
}

class _ConcertSetlistPreviewState extends State<ConcertSetlistPreview> {
  int? _expandedBandId;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final durationBuilder = widget.teamDurationBuilder;
    final cards = [
      for (final team in widget.teams)
        if (team.setlistTotalCount case final count?)
          Column(
            key: ValueKey(team.bandId),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.x2,
            children: [
              ShowLineupItem(
                name: team.name,
                roleLabel: team.isHost ? '주최' : null,
                // Figma `Line up` 2220:137252: 주최 태그 Blue-500, 곡 태그 Background/Normal.
                roleTagBackgroundColor: colors.fillEmphasis,
                roleTagForegroundColor: colors.labelNormal,
                setListTagBackgroundColor: colors.backgroundNormal,
                // 응답에 있는 장르·인원·곡 수만 싣는다. 팀별 연주 시간은 카드를 눌러야 조회한다.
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
                onTap: durationBuilder == null || count <= 0
                    ? null
                    : () => setState(() {
                        _expandedBandId = _expandedBandId == team.bandId
                            ? null
                            : team.bandId;
                      }),
              ),
              if (durationBuilder != null &&
                  count > 0 &&
                  _expandedBandId == team.bandId)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.x4,
                  ),
                  child: durationBuilder(team.bandId),
                ),
            ],
          ),
    ];
    if (cards.isEmpty) return const SizedBox.shrink();
    final pending = widget.showPendingSlot;
    final onAddTeam = pending ? widget.onAddTeam : null;
    return ConcertSection(
      title: '라인업',
      summary: '${cards.length}팀 · 시간 미정',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, card) in cards.indexed)
            _TimelineRow(
              mark: i == 0 ? _AxisMark.start : _AxisMark.through,
              connected: pending,
              // Figma: 카드 사이 14, 마지막 카드와 안내 사이 10.
              gap: i < cards.length - 1
                  ? AppSpacing.x3_5
                  : pending
                  ? AppSpacing.x2_5
                  : 0,
              child: card,
            ),
          if (pending)
            _TimelineRow(
              mark: _AxisMark.end,
              connected: true,
              gap: onAddTeam == null ? 0 : AppSpacing.x2,
              child: const ShowLineupPlaceholder(
                message: '합류한 팀이 순서대로 여기에 쌓여요',
                filled: true,
              ),
            ),
          if (onAddTeam != null)
            Padding(
              padding: const EdgeInsets.only(left: _cardInset),
              child: ShowLineupAddButton(label: '팀 추가하기', onTap: onAddTeam),
            ),
        ],
      ),
    );
  }
}

// Figma 2220:137235 WrapList에서 구역 여백 20을 뺀 위치.
const _cardInset = 70.0; // 카드·안내·팀 추가 시작 (x90)
const _axisCenter = 52.0; // 세로 선과 점의 가운데 (x72)
const _timeWidth = 42.0; // 시간 글자 칸. 42 + 간격 6 + 점 반지름 4 = 선 가운데 52.
const _markerSize = 8.0; // Figma: 점·끝 표시 8
const _markerCenter = 24.5; // Figma: 첫 점 y20.5 + 반지름 4. 첫 카드의 이름 줄 높이다.
const _lineWidth = 1.0; // Figma: 세로 선 1

enum _AxisMark { start, through, end }

/// 라인업 한 줄과 왼쪽 시간축 칸. 선은 줄 아래 간격([gap])까지 그려 다음 줄의 선과 맞닿는다.
class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.mark,
    required this.connected,
    required this.gap,
    required this.child,
  });

  final _AxisMark mark;

  /// 끝 표시까지 선을 잇는지. 대기 줄이 없으면 잇지 않고 시작 점만 남긴다.
  final bool connected;
  final double gap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final line = ColoredBox(
      key: ConcertSetlistPreview.axisLineKey,
      color: colors.labelAssistive,
    );
    const lineLeft = _axisCenter - _lineWidth / 2;
    return Stack(
      // 글자가 짧은 대기 줄도 카드와 같은 폭을 채우도록 부모 폭을 그대로 넘긴다.
      fit: StackFit.passthrough,
      children: [
        Padding(
          padding: EdgeInsets.only(left: _cardInset, bottom: gap),
          child: child,
        ),
        if (connected)
          switch (mark) {
            _AxisMark.start => Positioned(
              left: lineLeft,
              width: _lineWidth,
              top: _markerCenter,
              bottom: 0,
              child: line,
            ),
            _AxisMark.through => Positioned(
              left: lineLeft,
              width: _lineWidth,
              top: 0,
              bottom: 0,
              child: line,
            ),
            // 대기 줄 가운데의 끝 표시에서 멈춘다.
            _AxisMark.end => Positioned(
              left: lineLeft,
              width: _lineWidth,
              top: 0,
              bottom: gap,
              child: FractionallySizedBox(
                heightFactor: 0.5,
                alignment: Alignment.topCenter,
                child: line,
              ),
            ),
          },
        if (mark == _AxisMark.start)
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
        if (mark == _AxisMark.end)
          Positioned(
            left: _axisCenter - _markerSize / 2,
            width: _markerSize,
            top: 0,
            bottom: gap,
            child: Center(
              child: SizedBox.square(
                key: ConcertSetlistPreview.endMarkerKey,
                dimension: _markerSize,
                child: CustomPaint(
                  painter: _EndMarkPainter(colors.staticWhite),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Figma 라인업 마지막 표시인 흰 X. 아이콘 close는 8 크기에서 선이 너무 가늘어 직접 그린다.
class _EndMarkPainter extends CustomPainter {
  const _EndMarkPainter(this.color);

  final Color color;

  static const _strokeWidth = 2.5; // 시안 이미지에서 잰 X 굵기

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = _strokeWidth
      ..strokeCap = StrokeCap.round;
    final box = (Offset.zero & size).deflate(_strokeWidth / 2);
    canvas
      ..drawLine(box.topLeft, box.bottomRight, paint)
      ..drawLine(box.topRight, box.bottomLeft, paint);
  }

  @override
  bool shouldRepaint(_EndMarkPainter oldDelegate) => oldDelegate.color != color;
}
