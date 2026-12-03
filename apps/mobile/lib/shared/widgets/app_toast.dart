import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_component_tokens.dart';
import '../theme/app_spacing.dart';
import 'app_notice.dart';

/// 화면을 바꾸지 않는 짧은 안내를 아래에 잠깐 띄운다. 모양은 Figma `Notice`([AppNotice]) 그대로다.
///
/// 앞의 안내가 떠 있으면 닫고 새로 띄운다.
void showAppToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        // 띠 모양은 AppNotice가 그린다. 같은 색·모서리로 SnackBar 기본 모양을 감춘다.
        backgroundColor: context.colors.backgroundAlternative,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppNoticeTokens.radius),
        ),
        elevation: 0,
        padding: EdgeInsets.zero,
        // Figma: 좌우 20, 아래 16 띄운다.
        margin: const EdgeInsets.fromLTRB(
          AppSpacing.x5,
          0,
          AppSpacing.x5,
          AppSpacing.x4,
        ),
        content: AppNotice(message: message),
      ),
    );
}
