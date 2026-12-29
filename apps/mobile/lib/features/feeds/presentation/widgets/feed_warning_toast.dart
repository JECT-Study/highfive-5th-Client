import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_toast.dart';

/// 서버가 받지 않은 글·댓글(금지어 등)의 경고 안내 (Figma 3104:59109).
/// 연두 틴트 띠에 연두 경고 아이콘·글자. 문구는 서버가 준 이유를 그대로 쓴다.
void showFeedWarningToast(BuildContext context, String message) {
  final colors = context.colors;
  showAppToast(
    context,
    message,
    backgroundColor: colors.primaryTintSurface,
    foregroundColor: colors.statusPositive,
    icon: AppIcon(AppIcons.alertFilled, color: colors.statusPositive),
  );
}
