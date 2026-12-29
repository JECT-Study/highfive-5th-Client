import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

/// Figma `_Day` (show). 달력의 날짜 한 칸: 보통·오늘(Current)·선택(Selected)·오늘이면서 선택·빈 칸(Null).
///
/// 오늘은 [today], 고른 날은 [selected]로 알리고 둘을 함께 줄 수 있다(Figma `Current and Selected`).
/// [onTap]이 없으면 오늘·선택 표시보다 비활성 상태를 우선한다.
/// [marked]면 숫자 아래 작은 점을 찍는다 (일정 날짜 시트: 이미 일정이 있는 날).
class CalendarDayCell extends StatelessWidget {
  const CalendarDayCell({
    super.key,
    required String this.date,
    this.today = false,
    this.selected = false,
    this.marked = false,
    this.onTap,
  });

  /// Figma `Null`. 이번 달이 아닌 날의 빈 자리.
  const CalendarDayCell.empty({super.key})
    : date = null,
      today = false,
      selected = false,
      marked = false,
      onTap = null;

  static const size = 44.0; // Figma: Day 44 × 44 (누르는 영역도 44)

  /// 날짜 숫자. 빈 칸이면 null.
  final String? date;
  final bool today;
  final bool selected;
  final bool marked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final date = this.date;
    if (date == null) return const SizedBox.square(dimension: size);

    final colors = context.colors;
    final textStyles = context.textStyles;
    // 오늘은 글자를 강조하고, 선택한 날짜는 원으로 구분한다.
    final enabled = onTap != null;
    final (circle, text) = switch ((today, selected)) {
      _ when !enabled => (
        null,
        textStyles.title1Regular.copyWith(color: colors.labelDisable),
      ),
      (true, true) => (
        colors.accentStrong,
        textStyles.title1Bold.copyWith(color: colors.selectionForeground),
      ),
      (false, true) => (
        colors.accentSubtle,
        textStyles.title1Bold.copyWith(color: colors.accentText),
      ),
      (true, false) => (
        null,
        textStyles.title1Regular.copyWith(color: colors.accentText),
      ),
      (false, false) => (
        null,
        textStyles.title1Regular.copyWith(color: colors.labelStrong),
      ),
    };

    return Semantics(
      button: true,
      enabled: enabled,
      selected: enabled && selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: circle == null
              ? null
              : BoxDecoration(color: circle, shape: BoxShape.circle),
          child: marked
              ? Stack(
                  alignment: Alignment.center,
                  children: [
                    Text(date, maxLines: 1, style: text),
                    Positioned(
                      bottom: AppSpacing.x1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.accentStrong,
                          shape: BoxShape.circle,
                        ),
                        child: const SizedBox.square(dimension: AppSpacing.x1),
                      ),
                    ),
                  ],
                )
              : Text(date, maxLines: 1, style: text),
        ),
      ),
    );
  }
}
