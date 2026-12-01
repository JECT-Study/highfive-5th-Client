import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';

/// 팀 모집 목록이 비었거나 읽지 못했을 때 가운데 안내
/// (Figma `목록 불러오기 실패2` 1436:8249 · `조건에 맞는 공고 없음` 1436:8377 · `검색 결과 없음` 1436:8406).
/// 회색 원 안 아이콘 → 제목 → 설명 → 버튼 하나.
class RecruitEmptyState extends StatelessWidget {
  const RecruitEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.actionVariant = AppButtonVariant.fill,
    this.actionKey,
  });

  final AppIcons icon;
  final String title;
  final String message;

  /// 버튼 글자. null이면 버튼이 없다.
  final String? actionLabel;
  final VoidCallback? onAction;

  /// 다시 시도는 weak(흰 바탕), 필터 초기화·다른 키워드는 fill(진한 바탕).
  final AppButtonVariant actionVariant;
  final Key? actionKey;

  static const _circleSize = 90.0; // Figma: 아이콘 원
  static const _iconSize = 64.0; // Figma: 아이콘
  static const _messageWidth = 160.0; // Figma: 설명 두 줄 폭
  static const _actionGap = 30.0; // Figma: 글 묶음과 버튼 사이 (AppSpacing에 없는 값)

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final actionLabel = this.actionLabel;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.x4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: _actionGap,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.x3,
              children: [
                Container(
                  width: _circleSize,
                  height: _circleSize,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.fillNormal,
                    shape: BoxShape.circle,
                  ),
                  child: AppIcon(
                    icon,
                    size: _iconSize,
                    color: colors.labelStrong,
                  ),
                ),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: textStyles.title2Bold.copyWith(
                    color: colors.labelStrong,
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: _messageWidth),
                  child: Text(
                    message,
                    textAlign: TextAlign.center,
                    style: textStyles.body1SemiBold.copyWith(
                      // Figma #9B9B9B는 토큰이 없어 가장 가까운 Interaction/Inactive를 쓴다.
                      color: colors.interactionInactive,
                    ),
                  ),
                ),
              ],
            ),
            if (actionLabel != null)
              AppButton(
                key: actionKey,
                label: actionLabel,
                onPressed: onAction,
                variant: actionVariant,
                size: AppButtonSize.medium,
              ),
          ],
        ),
      ),
    );
  }
}
