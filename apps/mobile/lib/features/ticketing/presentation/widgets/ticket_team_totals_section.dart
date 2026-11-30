import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../models/ticket_team_totals.dart';

/// 이름·연락처를 받지 않는다. 검색 전 허용 명단의 입금·입장 합계를 보여 준다.
/// Layout: 부모 명단의 세로 스크롤 안에서 합계와 팀별 행을 늘어놓는다.
class TicketTeamTotalsSection extends StatelessWidget {
  const TicketTeamTotalsSection({super.key, required this.totals});

  final TicketTeamTotals totals;

  @override
  Widget build(BuildContext context) {
    final styles = context.textStyles;
    final colors = context.colors;
    String won(int value) =>
        '${value.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (match) => '${match[1]},')}원';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x2,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          spacing: AppSpacing.x3,
          children: [
            Expanded(
              child: Text(
                '입금확인',
                style: styles.body1Medium.copyWith(
                  color: colors.labelAlternative,
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: Text(
                won(totals.amount),
                key: const ValueKey('ticket_totals_amount'),
                textAlign: TextAlign.end,
                style: styles.headBold,
              ),
            ),
          ],
        ),
        Text(
          '취소된 티켓은 금액에서 빠져요.',
          style: styles.caption1Regular.copyWith(
            color: colors.labelAlternative,
          ),
        ),
        const SizedBox(height: AppSpacing.x2),
        Row(
          spacing: AppSpacing.x3,
          children: [
            Expanded(child: Text('초대 밴드', style: styles.body1SemiBold)),
            Text(
              '총 입장 ${totals.entered}명',
              key: const ValueKey('ticket_totals_entered'),
              style: styles.caption1Regular.copyWith(
                color: colors.labelAlternative,
              ),
            ),
          ],
        ),
        for (final team in totals.teams)
          MergeSemantics(
            child: Row(
              key: ValueKey('ticket_totals_team_${team.bandId}'),
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.x3,
              children: [
                Expanded(child: Text(team.label, style: styles.body1Medium)),
                Text('입장 ${team.entered}명', style: styles.body1Regular),
                Expanded(
                  child: Text(
                    won(team.amount),
                    textAlign: TextAlign.end,
                    style: styles.body1Medium,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
