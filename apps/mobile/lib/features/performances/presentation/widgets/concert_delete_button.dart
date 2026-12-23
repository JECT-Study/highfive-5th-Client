import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/theme/app_typography.dart';

/// 수정 완료 아래의 텍스트 액션. 삭제 확인과 쓰기 잠금은 편집 폼이 함께 관리한다.
class ConcertDeleteButton extends StatelessWidget {
  const ConcertDeleteButton({super.key, required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      key: const ValueKey('concert_delete'),
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: context.colors.statusDestructive,
        disabledForegroundColor: context.colors.labelDisable,
        textStyle: context.textStyles.caption1Regular,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.x4,
          vertical: AppSpacing.x3,
        ),
      ).copyWith(overlayColor: noPressOverlay),
      child: const Text('공연 삭제하기'),
    );
  }
}
