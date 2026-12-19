import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_component_tokens.dart';
import 'app_notice.dart';

typedef AppToastController =
    ScaffoldFeatureController<SnackBar, SnackBarClosedReason>;

/// 화면을 바꾸지 않는 짧은 안내를 아래에 잠깐 띄운다. 모양은 Figma `Notice`([AppNotice]) 그대로다.
///
/// 앞의 안내가 떠 있으면 닫고 새로 띄운다. [onVisible]은 대기 중인 안내가 실제로 보일 때만 호출한다.
void showAppToast(
  BuildContext context,
  String message, {
  ValueChanged<AppToastController>? onVisible,
}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  late final AppToastController toast;
  toast = messenger.showSnackBar(
    SnackBar(
      onVisible: onVisible == null ? null : () => onVisible(toast),
      behavior: SnackBarBehavior.floating,
      // 띠 모양은 AppNotice가 그린다. 같은 색·모서리로 SnackBar 기본 모양을 감춘다.
      backgroundColor: context.colors.backgroundAlternative,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppNoticeTokens.radius),
      ),
      elevation: 0,
      padding: EdgeInsets.zero,
      content: AppNotice(message: message),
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
