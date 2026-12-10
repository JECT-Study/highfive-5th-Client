import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../app_tag.dart';

enum InquiryDirection {
  sent('보낸 문의'),
  received('받은 문의');

  const InquiryDirection(this.label);
  final String label;
}

/// 메시지함과 채팅방 상단에서 문의 방향을 동일한 색과 문구로 표시한다.
class MessageTag extends StatelessWidget {
  const MessageTag({
    super.key,
    required this.direction,
    this.statusLabel,
    this.size = AppRoundTagSize.medium,
  });

  final InquiryDirection direction;
  final String? statusLabel;
  final AppRoundTagSize size;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.x1,
      children: [
        if (statusLabel case final status?)
          AppRoundTag(
            label: status,
            size: size,
            foregroundColor: colors.labelAlternative,
          ),
        AppRoundTag(
          label: direction.label,
          size: size,
          backgroundColor: switch (direction) {
            InquiryDirection.sent => colors.primaryTintSurface,
            InquiryDirection.received => colors.secondaryTintSurface,
          },
          foregroundColor: colors.labelNormal,
        ),
      ],
    );
  }
}
