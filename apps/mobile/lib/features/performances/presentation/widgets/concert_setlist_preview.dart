import 'package:flutter/material.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/show/show_lineup_item.dart';
import '../../models/concert_participant.dart';
import 'concert_section.dart';

/// 목록 응답으로 곡 요약을 그리고, 사용자가 선택한 팀의 연주 시간만 불러온다.
class ConcertSetlistPreview extends StatefulWidget {
  const ConcertSetlistPreview({
    super.key,
    required this.teams,
    this.teamDurationBuilder,
  });

  final List<ConcertParticipant> teams;
  final Widget Function(int bandId)? teamDurationBuilder;

  @override
  State<ConcertSetlistPreview> createState() => _ConcertSetlistPreviewState();
}

class _ConcertSetlistPreviewState extends State<ConcertSetlistPreview> {
  int? _expandedBandId;

  @override
  Widget build(BuildContext context) {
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
                details: [
                  '$count곡',
                  if (durationBuilder != null && count > 0)
                    _expandedBandId == team.bandId ? '연주 시간 접기' : '연주 시간 확인',
                ],
                image: switch (team.profileImageUrl) {
                  final url? => NetworkImage(url),
                  null => null,
                },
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
    return ConcertSection(
      title: '라인업',
      child: Column(spacing: AppSpacing.x2, children: cards),
    );
  }
}
