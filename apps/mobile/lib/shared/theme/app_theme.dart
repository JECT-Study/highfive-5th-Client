import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_typography.dart';

/// 누르고 있는 동안 버튼 바탕색을 바꾸지 않는다. 키보드 초점과 마우스 올림 표시는 기본값을 쓴다.
/// `styleFrom`이나 `IconButton.color`로 글자색을 정한 버튼은 테마 대신 자기 눌림 색을 만들므로 직접 넘긴다.
final noPressOverlay = WidgetStateProperty.resolveWith<Color?>(
  (states) => states.contains(WidgetState.pressed) ? _transparent : null,
);
const _transparent = Color(0x00000000);

/// 앱 색 토큰과 Material 기본 위젯이 같은 테마를 따르도록 묶는다.
abstract final class AppTheme {
  static ThemeData get appDefault =>
      appDefaultBrightness == Brightness.dark ? concertDark : light;

  static final light = _build(
    AppColors.light,
    ColorScheme.fromSeed(
      seedColor: AppColors.light.pink500,
      primary: AppColors.light.pink500,
      onPrimary: AppColors.light.staticWhite,
      secondary: AppColors.light.actionSecondary,
      onSecondary: AppColors.light.staticWhite,
      surface: AppColors.light.backgroundNormal,
      onSurface: AppColors.light.labelNormal,
      error: AppColors.light.statusDestructive,
    ),
  );

  static final concertDark = _build(
    AppColors.concertDark,
    ColorScheme.fromSeed(
      brightness: Brightness.dark,
      seedColor: AppColors.concertDark.actionFill,
      primary: AppColors.concertDark.actionFill,
      onPrimary: AppColors.concertDark.actionForeground,
      secondary: AppColors.concertDark.actionSecondary,
      onSecondary: AppColors.concertDark.staticWhite,
      surface: AppColors.concertDark.backgroundNormal,
      surfaceContainerLowest: AppColors.concertDark.backgroundNormal,
      surfaceContainerLow: AppColors.concertDark.interactionDisable,
      surfaceContainer: AppColors.concertDark.raisedSurface,
      surfaceContainerHigh: AppColors.concertDark.fillStrong,
      surfaceContainerHighest: AppColors.concertDark.fillStrong,
      onSurface: AppColors.concertDark.labelNormal,
      onSurfaceVariant: AppColors.concertDark.labelNeutral,
      outline: AppColors.concertDark.lineStrong,
      outlineVariant: AppColors.concertDark.lineNeutral,
      error: AppColors.concertDark.statusDestructive,
    ),
  );

  static ThemeData _build(AppColors colors, ColorScheme scheme) {
    final iconTheme = scheme.brightness == Brightness.dark
        ? IconThemeData(color: colors.iconNormal)
        : null;
    final pressStyle = ButtonStyle(overlayColor: noPressOverlay);
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: colors.backgroundNormal,
      // 누를 때 물결도, 바탕색이 어두워지는 표시도 보이지 않는다.
      splashFactory: NoSplash.splashFactory,
      highlightColor: _transparent,
      textButtonTheme: TextButtonThemeData(style: pressStyle),
      filledButtonTheme: FilledButtonThemeData(style: pressStyle),
      iconButtonTheme: IconButtonThemeData(style: pressStyle),
      // AppNotice 기본 여백. 입력창이 고정된 화면은 아래 여백만 더한다.
      snackBarTheme: const SnackBarThemeData(
        insetPadding: EdgeInsets.fromLTRB(
          AppSpacing.x5,
          0,
          AppSpacing.x5,
          AppSpacing.x4,
        ),
      ),
      iconTheme: iconTheme,
      primaryIconTheme: iconTheme,
      fontFamily: AppFontFamily.pretendard,
      textTheme: AppTextStyles.standard.toTextTheme(),
      extensions: [colors, AppTextStyles.standard],
    );
  }
}
