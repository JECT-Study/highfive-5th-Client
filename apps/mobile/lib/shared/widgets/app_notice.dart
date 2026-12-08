import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_component_tokens.dart';
import '../theme/app_typography.dart';

/// Figma `Notice` 종류: info = Default(회색 안내), warning = Warning(붉은 경고).
enum AppNoticeType { info, warning }

/// Figma `Notice` 안내 띠. 아이콘은 [icon]·[trailing]에 넣는다 (24 × 24).
/// 오른쪽 밑줄 글자 버튼(예: 되돌리기, Figma 1439:11322)은 [actionLabel]·[onAction].
class AppNotice extends StatelessWidget {
  const AppNotice({
    super.key,
    required this.message,
    this.type = AppNoticeType.info,
    this.backgroundColor,
    this.icon,
    this.trailing,
    this.actionLabel,
    this.onAction,
    this.actionKey,
  });

  final String message;
  final AppNoticeType type;
  final Color? backgroundColor;
  final Widget? icon;
  final Widget? trailing;

  /// 오른쪽 밑줄 글자 버튼. [trailing]과 같이 쓰지 않는다.
  final String? actionLabel;
  final VoidCallback? onAction;
  final Key? actionKey;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final (background, text) = switch (type) {
      AppNoticeType.info => (
        colors.backgroundAlternative,
        textStyles.body1Regular.copyWith(color: colors.infoForeground),
      ),
      AppNoticeType.warning => (
        colors.backgroundWarning,
        textStyles.title2SemiBold.copyWith(color: colors.statusDestructive),
      ),
    };

    Widget slot(Widget child) => SizedBox.square(
      dimension: AppNoticeTokens.iconSize,
      child: IconTheme.merge(
        data: IconThemeData(color: text.color, size: AppNoticeTokens.iconSize),
        child: child,
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor ?? background,
        borderRadius: BorderRadius.circular(AppNoticeTokens.radius),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppNoticeTokens.paddingX,
          vertical: AppNoticeTokens.paddingY,
        ),
        child: Row(
          children: [
            if (icon != null) ...[
              slot(icon!),
              const SizedBox(width: AppNoticeTokens.gap),
            ],
            Expanded(child: Text(message, style: text)),
            if (trailing != null) ...[
              const SizedBox(width: AppNoticeTokens.gap),
              slot(trailing!),
            ],
            if (actionLabel case final actionLabel?) ...[
              const SizedBox(width: AppNoticeTokens.gap),
              Semantics(
                button: true,
                child: GestureDetector(
                  key: actionKey,
                  behavior: HitTestBehavior.opaque,
                  onTap: onAction,
                  child: SizedBox(
                    height: AppNoticeTokens.iconSize,
                    child: Center(
                      child: Text(
                        actionLabel,
                        // Figma: Body/2/400 밑줄, Static/Black.
                        style: textStyles.body1Regular.copyWith(
                          color: colors.staticBlack,
                          decoration: TextDecoration.underline,
                          decorationColor: colors.staticBlack,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
