import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_component_tokens.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../models/live_ticket_page.dart';

/// 티켓 명단에서 보여 주는 온라인 입금 확인 담당자. 앱에서는 바꾸지 않는다.
class LiveAccountOwnerRow extends StatelessWidget {
  const LiveAccountOwnerRow({super.key, required this.owner});

  final LiveTicketOwner? owner;

  @override
  Widget build(BuildContext context) {
    final style = context.textStyles.caption1Medium.copyWith(
      color: context.colors.labelAlternative,
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: AppSelectionTokens.touchSize,
      ),
      child: Row(
        key: const ValueKey('liveTicketSales_owner'),
        spacing: AppSpacing.x2_5,
        children: [
          Text('계좌주인', style: style),
          Expanded(
            child: Text(switch (owner) {
              null => '미지정',
              final owner => [
                owner.nickname ?? '이름 미등록',
                if (owner.bandNames.isNotEmpty) owner.bandNames.join(', '),
              ].join(' · '),
            }, style: style),
          ),
        ],
      ),
    );
  }
}
