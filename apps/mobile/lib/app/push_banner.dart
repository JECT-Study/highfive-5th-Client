import 'package:flutter/material.dart';

import '../shared/theme/app_colors.dart';
import '../shared/theme/app_radius.dart';
import '../shared/theme/app_spacing.dart';
import '../shared/theme/app_typography.dart';

/// 앱을 보고 있을 때 온 푸시. 입력창과 하단 탭을 가리지 않게 화면 위에 띄운다.
/// 누르면 푸시를 누른 것과 같고, 위로 밀면 닫힌다.
class PushBanner extends StatelessWidget {
  const PushBanner({
    super.key,
    required this.title,
    this.body,
    required this.onTap,
    required this.onDismiss,
  });

  final String title;
  final String? body;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final styles = context.textStyles;
    return Semantics(
      liveRegion: true,
      button: true,
      child: GestureDetector(
        onVerticalDragUpdate: (drag) {
          if (drag.delta.dy < 0) onDismiss();
        },
        child: Material(
          color: colors.fillStrong,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.x4,
                vertical: AppSpacing.x3,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.x0_5,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: styles.body1SemiBold.copyWith(
                      color: colors.labelNormal,
                    ),
                  ),
                  if (body case final body?)
                    Text(
                      body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: styles.body1Regular.copyWith(
                        color: colors.labelNeutral,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
