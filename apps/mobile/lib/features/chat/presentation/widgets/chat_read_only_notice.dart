import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_icon.dart';

/// 대표자가 아닌 팀원에게 입력창 자리에서 읽기 전용임을 알리는 한 줄.
/// 대화를 가리지 않게 바탕 없이 작은 글자로 둔다.
class ChatReadOnlyNotice extends StatelessWidget {
  const ChatReadOnlyNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final color = context.colors.labelAlternative;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: AppSpacing.x1,
      children: [
        AppIcon(AppIcons.lock, size: AppSpacing.x4, color: color),
        Flexible(
          child: Text(
            '대표자만 메시지를 보낼 수 있어요.',
            style: context.textStyles.caption1Regular.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
