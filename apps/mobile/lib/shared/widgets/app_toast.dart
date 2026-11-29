import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_component_tokens.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Figma `Toast` (1681:13625). 잠깐 떴다 사라지는 안내.
///
/// 왼쪽 [icon](20 × 20, 예: 체크), 가운데 [message], 오른쪽 [trailing](예: 시각, "되돌리기").
/// Figma 글자는 Bold 13인데 글자 단계에 13이 없어 Body-1(B) 14로 맞췄다 (docs/design-tokens.md).
/// 화면에 띄울 때는 [showAppToast]를 쓴다.
class AppToast extends StatelessWidget {
  const AppToast({super.key, required this.message, this.icon, this.trailing});

  final String message;
  final Widget? icon;

  /// 기본 글자는 Caption-1(SB) gray.800이다. 누를 수 있게 하려면 버튼 위젯을 넣는다.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final icon = this.icon;
    final trailing = this.trailing;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.backgroundAlternative,
        borderRadius: BorderRadius.circular(AppToastTokens.radius),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppToastTokens.paddingX,
          vertical: AppToastTokens.paddingY,
        ),
        child: Row(
          spacing: AppToastTokens.gap,
          children: [
            if (icon != null)
              IconTheme.merge(
                data: IconThemeData(
                  color: colors.staticBlack,
                  size: AppToastTokens.iconSize,
                ),
                child: SizedBox.square(
                  dimension: AppToastTokens.iconSize,
                  child: icon,
                ),
              ),
            Expanded(
              child: Text(
                message,
                style: textStyles.body1Bold.copyWith(color: colors.staticBlack),
              ),
            ),
            if (trailing != null)
              DefaultTextStyle.merge(
                style: textStyles.caption1SemiBold.copyWith(
                  color: colors.gray800,
                ),
                child: trailing,
              ),
          ],
        ),
      ),
    );
  }
}

/// 떠 있는 토스트. [dismiss]로 바로 닫는다 (예: "되돌리기"를 눌렀을 때, 화면을 닫을 때).
class AppToastHandle {
  AppToastHandle._(this._entry, this._timer);

  final OverlayEntry _entry;
  final Timer _timer;
  bool _dismissed = false;

  bool get isShowing => !_dismissed;

  void dismiss() {
    if (_dismissed) return;
    _dismissed = true;
    _timer.cancel();
    _entry.remove();
    if (identical(_current, this)) _current = null;
  }
}

/// 지금 떠 있는 토스트. 새 토스트를 띄우면 이전 것은 닫는다.
AppToastHandle? _current;

/// 화면 위에 [AppToast]를 [duration] 동안 띄운다. 좌우 20, 화면 아래(안전 영역 위)에서 [bottom]만큼 위.
/// 하단 버튼이 있는 화면은 [bottom]에 버튼 영역 높이를 더해 버튼 위에 띄운다.
AppToastHandle showAppToast(
  BuildContext context, {
  required String message,
  Widget? icon,
  Widget? trailing,
  double bottom = AppSpacing.x5,
  Duration duration = const Duration(seconds: 4),
}) {
  _current?.dismiss();
  final entry = OverlayEntry(
    builder: (context) => Positioned(
      left: AppSpacing.x5,
      right: AppSpacing.x5,
      bottom: MediaQuery.paddingOf(context).bottom + bottom,
      child: Material(
        type: MaterialType.transparency,
        child: AppToast(message: message, icon: icon, trailing: trailing),
      ),
    ),
  );
  Overlay.of(context).insert(entry);
  late final AppToastHandle handle;
  handle = AppToastHandle._(entry, Timer(duration, () => handle.dismiss()));
  return _current = handle;
}
