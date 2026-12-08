import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

/// Figma `SystemMessage` (메시지). 채팅방 가운데 알림 문구 (예: 문의를 시작했어요).
class SystemMessage extends StatelessWidget {
  const SystemMessage({super.key, required this.message, this.width});

  final String message;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Center(
      child: Container(
        width: width,
        decoration: BoxDecoration(
          color: colors.fillNormal,
          borderRadius: BorderRadius.circular(AppRadius.full),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.x7_5,
            vertical: AppSpacing.x2_5,
          ),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: context.textStyles.caption1Medium.copyWith(
              color: colors.labelSupporting,
            ),
          ),
        ),
      ),
    );
  }
}
