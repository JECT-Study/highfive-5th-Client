import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_component_tokens.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'app_button.dart';

/// Figma `Dialog`를 띄우고, 확인을 누르면 true, 취소·바깥을 누르면 false를 돌려준다.
/// 결과가 남는 명령(삭제·취소 등)은 true일 때 화면이 ViewModel 메서드를 부른다.
Future<bool> showAppDialog(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  String? message,
  String? cancelLabel,
  Widget? icon,
  String? warning,
  String? notice,
  bool destructive = false,
  bool raisedSurface = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierColor: context.colors.materialDimmer,
    builder: (_) => AppDialog(
      title: title,
      message: message,
      icon: icon,
      warning: warning,
      notice: notice,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      destructive: destructive,
      raisedSurface: raisedSurface,
    ),
  );
  return result ?? false;
}

/// Figma `Dialog` 본체. 보통 [showAppDialog]로 띄운다.
/// [cancelLabel]이 없으면 확인 버튼 하나만 보인다.
/// [notice]가 있으면 설명 아래 회색 안내 띠를 두고, 제목 · 설명 · 띠를 좁은 간격으로 묶는다.
class AppDialog extends StatelessWidget {
  const AppDialog({
    super.key,
    required this.title,
    required this.confirmLabel,
    this.message,
    this.cancelLabel,
    this.icon,
    this.warning,
    this.notice,
    this.destructive = false,
    this.raisedSurface = false,
  });

  final String title;
  final String? message;
  final String confirmLabel;
  final String? cancelLabel;
  final Widget? icon;

  /// 안내 띠 위 빨간 글자 (예: 함께 삭제되는 밴드).
  final String? warning;

  /// 버튼 위 회색 안내 띠 (Figma `Notice`, 가운데 정렬).
  final String? notice;

  /// 확인 버튼을 danger(빨간 바탕)로 보인다.
  final bool destructive;
  final bool raisedSurface;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final texts = [
      Text(
        title,
        textAlign: TextAlign.center,
        style: textStyles.title1Bold.copyWith(color: colors.labelNormal),
      ),
      if (message case final message?)
        Text(
          message,
          textAlign: TextAlign.center,
          style: textStyles.body1Medium.copyWith(
            color: raisedSurface ? colors.labelSupporting : colors.labelNeutral,
          ),
        ),
    ];
    return Dialog(
      insetPadding: raisedSurface ? const EdgeInsets.all(AppSpacing.x6) : null,
      backgroundColor: raisedSurface
          ? colors.fillNormal
          : colors.backgroundNormal,
      surfaceTintColor: raisedSurface
          ? colors.fillNormal
          : colors.backgroundNormal,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppDialogTokens.radius),
      ),
      child: SizedBox(
        width: AppDialogTokens.width,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppDialogTokens.paddingX,
            AppDialogTokens.paddingTop,
            AppDialogTokens.paddingX,
            AppDialogTokens.paddingBottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: AppDialogTokens.gap,
            children: [
              ?icon,
              if (!raisedSurface && notice == null && warning == null)
                ...texts
              else
                Column(
                  spacing: AppDialogTokens.contentGap,
                  children: [
                    ...texts,
                    if (warning case final warning?)
                      Text(
                        warning,
                        textAlign: TextAlign.center,
                        style: textStyles.caption1Medium.copyWith(
                          color: colors.statusDestructive,
                        ),
                      ),
                    if (notice case final notice?) _DialogNotice(notice),
                  ],
                ),
              Row(
                spacing: AppDialogTokens.buttonGap,
                children: [
                  if (cancelLabel != null)
                    Expanded(
                      child: AppButton(
                        label: cancelLabel!,
                        variant: AppButtonVariant.weak,
                        onRaisedSurface: raisedSurface,
                        onPressed: () => Navigator.of(context).pop(false),
                      ),
                    ),
                  Expanded(
                    child: AppButton(
                      label: confirmLabel,
                      onRaisedSurface: raisedSurface,
                      variant: destructive
                          ? AppButtonVariant.danger
                          : AppButtonVariant.fill,
                      onPressed: () => Navigator.of(context).pop(true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 다이얼로그 안 회색 안내 띠. 공용 `AppNotice`(Body-1, 왼쪽 정렬)와 달리 Caption-1 가운데 정렬이다.
class _DialogNotice extends StatelessWidget {
  const _DialogNotice(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      width: AppDialogTokens.noticeWidth,
      padding: const EdgeInsets.symmetric(
        horizontal: AppNoticeTokens.paddingX,
        vertical: AppNoticeTokens.paddingY,
      ),
      decoration: BoxDecoration(
        color: colors.backgroundAlternative,
        borderRadius: BorderRadius.circular(AppNoticeTokens.radius),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: context.textStyles.caption1Medium.copyWith(
          color: colors.labelAlternative,
        ),
      ),
    );
  }
}
