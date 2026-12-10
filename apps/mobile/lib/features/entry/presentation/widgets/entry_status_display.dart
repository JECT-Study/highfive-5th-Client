import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../models/entry_ticket.dart';

/// Layout: 인원 텍스트 아래 진행 막대. JECT-175도 같은 원장의 집계를 전달한다.
/// null은 접근 거절이며 정상 0/0과 구별한다. 자체 원장이나 쓰기 명령은 없다.
class EntryStatusDisplay extends StatelessWidget {
  const EntryStatusDisplay({super.key, required this.totals});

  final EntryTotals? totals;

  @override
  Widget build(BuildContext context) {
    final current = totals;
    return Semantics(
      key: const ValueKey('entry_status_semantics'),
      container: true,
      liveRegion: true,
      label: current == null
          ? '입장 현황을 볼 권한이 없습니다'
          : '입장 현황, 입금 확인 ${current.confirmed}명 중 ${current.entered}명 입장',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.x2,
          children: [
            Text(
              current == null
                  ? '입장 현황을 볼 권한이 없습니다'
                  : '입장 ${current.entered} / 입금 확인 ${current.confirmed}명',
              // 기존 소비자와 위젯 테스트의 Text 계약을 유지한다.
              key: const ValueKey('entry_totals'),
              textAlign: TextAlign.center,
              style: context.textStyles.body1Medium.copyWith(
                color: context.colors.labelNormal,
              ),
            ),
            if (current != null) ...[
              LinearProgressIndicator(
                key: const ValueKey('entry_progress'),
                value: current.progress,
                minHeight: AppSpacing.x2,
                color: Theme.of(context).colorScheme.primary,
                backgroundColor: context.colors.fillStrong,
              ),
              if (current.confirmed == 0)
                Text(
                  '입금 확인된 인원이 없습니다',
                  key: const ValueKey('entry_status_empty'),
                  textAlign: TextAlign.center,
                  style: context.textStyles.body1Regular.copyWith(
                    color: context.colors.labelAlternative,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
