import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_component_tokens.dart';
import 'app_notice.dart';

/// 화면을 바꾸지 않는 짧은 안내를 아래에 잠깐 띄운다. 모양은 Figma `Notice`([AppNotice]) 그대로다.
///
/// 앞의 안내가 떠 있으면 닫고 새로 띄운다.
/// [actionLabel]·[onAction]을 주면 오른쪽에 밑줄 글자 버튼(예: 되돌리기)을 두고, 누르면 안내를 닫는다.
/// [backgroundColor]·[foregroundColor]로 띠 색을 바꾸고 [icon]을 앞에 둔다 (예: 연두 틴트 + 연두 글자 + 경고 아이콘).
void showAppToast(
  BuildContext context,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
  Key? actionKey,
  Color? backgroundColor,
  Color? foregroundColor,
  Widget? icon,
}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  final background = backgroundColor ?? context.colors.backgroundAlternative;
  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      // 띠 모양은 AppNotice가 그린다. 같은 색·모서리로 SnackBar 기본 모양을 감춘다.
      backgroundColor: background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppNoticeTokens.radius),
      ),
      elevation: 0,
      padding: EdgeInsets.zero,
      content: AppNotice(
        message: message,
        backgroundColor: background,
        foregroundColor: foregroundColor,
        icon: icon,
        actionLabel: actionLabel,
        actionKey: actionKey,
        onAction: onAction == null
            ? null
            : () {
                messenger.hideCurrentSnackBar(
                  reason: SnackBarClosedReason.action,
                );
                onAction();
              },
      ),
    ),
  );
}

/// 이미 떠 있는 안내도 현재 화면의 고정 하단과 키보드 위치를 따르게 한다.
/// SnackBar에 margin을 직접 주면 화면을 옮겨도 처음 위치가 고정된다.
class AppToastInset extends StatelessWidget {
  const AppToastInset({super.key, required this.bottom, required this.child});

  final double bottom;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = theme.snackBarTheme.insetPadding ?? EdgeInsets.zero;
    // Scaffold가 키보드와 하단 안전 영역을 이미 반영한다.
    return Theme(
      data: theme.copyWith(
        snackBarTheme: theme.snackBarTheme.copyWith(
          insetPadding: base.copyWith(bottom: base.bottom + bottom),
        ),
      ),
      child: child,
    );
  }
}
