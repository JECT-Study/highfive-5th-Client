import 'package:flutter/material.dart';

part 'app_color_palettes.generated.dart';

/// 색 역할의 값은 design/colors.json에서 생성한다. 화면은 context.colors로 역할을 읽는다.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.labelSupporting,
    required this.fillEmphasis,
    required this.primaryTintSurface,
    required this.secondaryTintSurface,
    required this.entryAvailableSurface,
    required this.entryAvailableLabel,
    required this.inputSurface,
    required this.inputBorder,
    required this.inputPlaceholder,
    required this.labelNormal,
    required this.labelStrong,
    required this.labelNeutral,
    required this.labelAlternative,
    required this.labelAssistive,
    required this.labelDisable,
    required this.backgroundNormal,
    required this.backgroundAlternative,
    required this.backgroundWarning,
    required this.interactionInactive,
    required this.interactionDisable,
    required this.lineNormal,
    required this.lineNeutral,
    required this.lineAlternative,
    required this.lineStrong,
    required this.statusPositive,
    required this.statusCautionary,
    required this.statusDestructive,
    required this.inversePrimary,
    required this.inverseBackground,
    required this.inverseLabel,
    required this.staticWhite,
    required this.staticBlack,
    required this.fillNormal,
    required this.fillStrong,
    required this.fillAlternative,
    required this.materialDimmer,
    required this.pink50,
    required this.pink300,
    required this.pink500,
    required this.pink600,
    required this.pink700,
    required this.blue50,
    required this.blue500,
    required this.blue600,
    required this.blue700,
    required this.gray800,
    required this.actionFill,
    required this.controlBorder,
    required this.weakActionBorder,
    required this.weakActionForeground,
    required this.insetActionFill,
    required this.disabledActionFill,
    required this.disabledActionForeground,
    required this.brandLink,
    required this.brandCanvas,
    required this.brandOnCanvas,
    required this.accentSubtle,
    required this.accentStrong,
    required this.accentText,
    required this.unreadIndicator,
    required this.actionForeground,
    required this.actionSecondary,
    required this.selectionBackground,
    required this.selectionForeground,
    required this.checkboxSelectedFill,
    required this.infoForeground,
    required this.iconNormal,
    required this.onEmphasis,
    required this.raisedSurface,
    required this.navSelectedIcon,
    required this.navInactive,
    required this.shortcutFill,
    required this.shortcutForeground,
    required this.shortcutOutline,
    required this.outlinedActionText,
    required this.outlinedActionBorder,
    required this.mutedCaption,
    required this.brandedActionFill,
    required this.brandedActionForeground,
  });

  static const light = _lightColors;
  static const concertDark = _concertDarkColors;

  final Color labelSupporting;
  final Color fillEmphasis;
  final Color primaryTintSurface;
  final Color secondaryTintSurface;
  final Color entryAvailableSurface;
  final Color entryAvailableLabel;
  final Color inputSurface;
  final Color inputBorder;
  final Color inputPlaceholder;
  final Color labelNormal;
  final Color labelStrong;
  final Color labelNeutral;
  final Color labelAlternative;
  final Color labelAssistive;
  final Color labelDisable;
  final Color backgroundNormal;
  final Color backgroundAlternative;
  final Color backgroundWarning;
  final Color interactionInactive;
  final Color interactionDisable;
  final Color lineNormal;
  final Color lineNeutral;
  final Color lineAlternative;
  final Color lineStrong;
  final Color statusPositive;
  final Color statusCautionary;
  final Color statusDestructive;
  final Color inversePrimary;
  final Color inverseBackground;
  final Color inverseLabel;
  final Color staticWhite;
  final Color staticBlack;
  final Color fillNormal;
  final Color fillStrong;
  final Color fillAlternative;
  final Color materialDimmer;
  final Color pink50;
  final Color pink300;
  final Color pink500;
  final Color pink600;
  final Color pink700;
  final Color blue50;
  final Color blue500;
  final Color blue600;
  final Color blue700;
  final Color gray800;

  final Color actionFill;
  final Color controlBorder;
  final Color weakActionBorder;
  final Color weakActionForeground;
  final Color insetActionFill;
  final Color disabledActionFill;
  final Color disabledActionForeground;
  final Color brandLink;
  final Color brandCanvas;
  final Color brandOnCanvas;
  final Color accentSubtle;
  final Color accentStrong;
  final Color accentText;

  /// 읽지 않은 알림 점.
  final Color unreadIndicator;
  final Color actionForeground;
  final Color actionSecondary;
  final Color selectionBackground;
  final Color selectionForeground;
  final Color checkboxSelectedFill;
  final Color infoForeground;
  final Color iconNormal;
  final Color onEmphasis;
  final Color raisedSurface;
  final Color navSelectedIcon;
  final Color navInactive;
  final Color shortcutFill;
  final Color shortcutForeground;
  final Color shortcutOutline;
  final Color outlinedActionText;
  final Color outlinedActionBorder;
  final Color mutedCaption;
  final Color brandedActionFill;
  final Color brandedActionForeground;

  @override
  AppColors copyWith({
    Color? labelSupporting,
    Color? fillEmphasis,
    Color? primaryTintSurface,
    Color? secondaryTintSurface,
    Color? entryAvailableSurface,
    Color? entryAvailableLabel,
    Color? inputSurface,
    Color? inputBorder,
    Color? inputPlaceholder,
    Color? labelNormal,
    Color? labelStrong,
    Color? labelNeutral,
    Color? labelAlternative,
    Color? labelAssistive,
    Color? labelDisable,
    Color? backgroundNormal,
    Color? backgroundAlternative,
    Color? backgroundWarning,
    Color? interactionInactive,
    Color? interactionDisable,
    Color? lineNormal,
    Color? lineNeutral,
    Color? lineAlternative,
    Color? lineStrong,
    Color? statusPositive,
    Color? statusCautionary,
    Color? statusDestructive,
    Color? inversePrimary,
    Color? inverseBackground,
    Color? inverseLabel,
    Color? staticWhite,
    Color? staticBlack,
    Color? fillNormal,
    Color? fillStrong,
    Color? fillAlternative,
    Color? materialDimmer,
    Color? pink50,
    Color? pink300,
    Color? pink500,
    Color? pink600,
    Color? pink700,
    Color? blue50,
    Color? blue500,
    Color? blue600,
    Color? blue700,
    Color? gray800,
    Color? actionFill,
    Color? controlBorder,
    Color? weakActionBorder,
    Color? weakActionForeground,
    Color? insetActionFill,
    Color? disabledActionFill,
    Color? disabledActionForeground,
    Color? brandLink,
    Color? brandCanvas,
    Color? brandOnCanvas,
    Color? accentSubtle,
    Color? accentStrong,
    Color? accentText,
    Color? unreadIndicator,
    Color? actionForeground,
    Color? actionSecondary,
    Color? selectionBackground,
    Color? selectionForeground,
    Color? checkboxSelectedFill,
    Color? infoForeground,
    Color? iconNormal,
    Color? onEmphasis,
    Color? raisedSurface,
    Color? navSelectedIcon,
    Color? navInactive,
    Color? shortcutFill,
    Color? shortcutForeground,
    Color? shortcutOutline,
    Color? outlinedActionText,
    Color? outlinedActionBorder,
    Color? mutedCaption,
    Color? brandedActionFill,
    Color? brandedActionForeground,
  }) {
    return AppColors(
      labelSupporting: labelSupporting ?? this.labelSupporting,
      fillEmphasis: fillEmphasis ?? this.fillEmphasis,
      primaryTintSurface: primaryTintSurface ?? this.primaryTintSurface,
      secondaryTintSurface: secondaryTintSurface ?? this.secondaryTintSurface,
      entryAvailableSurface:
          entryAvailableSurface ?? this.entryAvailableSurface,
      entryAvailableLabel: entryAvailableLabel ?? this.entryAvailableLabel,
      inputSurface: inputSurface ?? this.inputSurface,
      inputBorder: inputBorder ?? this.inputBorder,
      inputPlaceholder: inputPlaceholder ?? this.inputPlaceholder,
      labelNormal: labelNormal ?? this.labelNormal,
      labelStrong: labelStrong ?? this.labelStrong,
      labelNeutral: labelNeutral ?? this.labelNeutral,
      labelAlternative: labelAlternative ?? this.labelAlternative,
      labelAssistive: labelAssistive ?? this.labelAssistive,
      labelDisable: labelDisable ?? this.labelDisable,
      backgroundNormal: backgroundNormal ?? this.backgroundNormal,
      backgroundAlternative:
          backgroundAlternative ?? this.backgroundAlternative,
      backgroundWarning: backgroundWarning ?? this.backgroundWarning,
      interactionInactive: interactionInactive ?? this.interactionInactive,
      interactionDisable: interactionDisable ?? this.interactionDisable,
      lineNormal: lineNormal ?? this.lineNormal,
      lineNeutral: lineNeutral ?? this.lineNeutral,
      lineAlternative: lineAlternative ?? this.lineAlternative,
      lineStrong: lineStrong ?? this.lineStrong,
      statusPositive: statusPositive ?? this.statusPositive,
      statusCautionary: statusCautionary ?? this.statusCautionary,
      statusDestructive: statusDestructive ?? this.statusDestructive,
      inversePrimary: inversePrimary ?? this.inversePrimary,
      inverseBackground: inverseBackground ?? this.inverseBackground,
      inverseLabel: inverseLabel ?? this.inverseLabel,
      staticWhite: staticWhite ?? this.staticWhite,
      staticBlack: staticBlack ?? this.staticBlack,
      fillNormal: fillNormal ?? this.fillNormal,
      fillStrong: fillStrong ?? this.fillStrong,
      fillAlternative: fillAlternative ?? this.fillAlternative,
      materialDimmer: materialDimmer ?? this.materialDimmer,
      pink50: pink50 ?? this.pink50,
      pink300: pink300 ?? this.pink300,
      pink500: pink500 ?? this.pink500,
      pink600: pink600 ?? this.pink600,
      pink700: pink700 ?? this.pink700,
      blue50: blue50 ?? this.blue50,
      blue500: blue500 ?? this.blue500,
      blue600: blue600 ?? this.blue600,
      blue700: blue700 ?? this.blue700,
      gray800: gray800 ?? this.gray800,
      actionFill: actionFill ?? this.actionFill,
      controlBorder: controlBorder ?? this.controlBorder,
      weakActionBorder: weakActionBorder ?? this.weakActionBorder,
      weakActionForeground: weakActionForeground ?? this.weakActionForeground,
      insetActionFill: insetActionFill ?? this.insetActionFill,
      disabledActionFill: disabledActionFill ?? this.disabledActionFill,
      disabledActionForeground:
          disabledActionForeground ?? this.disabledActionForeground,
      brandLink: brandLink ?? this.brandLink,
      brandCanvas: brandCanvas ?? this.brandCanvas,
      brandOnCanvas: brandOnCanvas ?? this.brandOnCanvas,
      accentSubtle: accentSubtle ?? this.accentSubtle,
      accentStrong: accentStrong ?? this.accentStrong,
      accentText: accentText ?? this.accentText,
      unreadIndicator: unreadIndicator ?? this.unreadIndicator,
      actionForeground: actionForeground ?? this.actionForeground,
      actionSecondary: actionSecondary ?? this.actionSecondary,
      selectionBackground: selectionBackground ?? this.selectionBackground,
      selectionForeground: selectionForeground ?? this.selectionForeground,
      checkboxSelectedFill: checkboxSelectedFill ?? this.checkboxSelectedFill,
      infoForeground: infoForeground ?? this.infoForeground,
      iconNormal: iconNormal ?? this.iconNormal,
      onEmphasis: onEmphasis ?? this.onEmphasis,
      raisedSurface: raisedSurface ?? this.raisedSurface,
      navSelectedIcon: navSelectedIcon ?? this.navSelectedIcon,
      navInactive: navInactive ?? this.navInactive,
      shortcutFill: shortcutFill ?? this.shortcutFill,
      shortcutForeground: shortcutForeground ?? this.shortcutForeground,
      shortcutOutline: shortcutOutline ?? this.shortcutOutline,
      outlinedActionText: outlinedActionText ?? this.outlinedActionText,
      outlinedActionBorder: outlinedActionBorder ?? this.outlinedActionBorder,
      mutedCaption: mutedCaption ?? this.mutedCaption,
      brandedActionFill: brandedActionFill ?? this.brandedActionFill,
      brandedActionForeground:
          brandedActionForeground ?? this.brandedActionForeground,
    );
  }

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    return AppColors(
      labelSupporting: Color.lerp(labelSupporting, other.labelSupporting, t)!,
      fillEmphasis: Color.lerp(fillEmphasis, other.fillEmphasis, t)!,
      primaryTintSurface: Color.lerp(
        primaryTintSurface,
        other.primaryTintSurface,
        t,
      )!,
      secondaryTintSurface: Color.lerp(
        secondaryTintSurface,
        other.secondaryTintSurface,
        t,
      )!,
      entryAvailableSurface: Color.lerp(
        entryAvailableSurface,
        other.entryAvailableSurface,
        t,
      )!,
      entryAvailableLabel: Color.lerp(
        entryAvailableLabel,
        other.entryAvailableLabel,
        t,
      )!,
      inputSurface: Color.lerp(inputSurface, other.inputSurface, t)!,
      inputBorder: Color.lerp(inputBorder, other.inputBorder, t)!,
      inputPlaceholder: Color.lerp(
        inputPlaceholder,
        other.inputPlaceholder,
        t,
      )!,
      labelNormal: Color.lerp(labelNormal, other.labelNormal, t)!,
      labelStrong: Color.lerp(labelStrong, other.labelStrong, t)!,
      labelNeutral: Color.lerp(labelNeutral, other.labelNeutral, t)!,
      labelAlternative: Color.lerp(
        labelAlternative,
        other.labelAlternative,
        t,
      )!,
      labelAssistive: Color.lerp(labelAssistive, other.labelAssistive, t)!,
      labelDisable: Color.lerp(labelDisable, other.labelDisable, t)!,
      backgroundNormal: Color.lerp(
        backgroundNormal,
        other.backgroundNormal,
        t,
      )!,
      backgroundAlternative: Color.lerp(
        backgroundAlternative,
        other.backgroundAlternative,
        t,
      )!,
      backgroundWarning: Color.lerp(
        backgroundWarning,
        other.backgroundWarning,
        t,
      )!,
      interactionInactive: Color.lerp(
        interactionInactive,
        other.interactionInactive,
        t,
      )!,
      interactionDisable: Color.lerp(
        interactionDisable,
        other.interactionDisable,
        t,
      )!,
      lineNormal: Color.lerp(lineNormal, other.lineNormal, t)!,
      lineNeutral: Color.lerp(lineNeutral, other.lineNeutral, t)!,
      lineAlternative: Color.lerp(lineAlternative, other.lineAlternative, t)!,
      lineStrong: Color.lerp(lineStrong, other.lineStrong, t)!,
      statusPositive: Color.lerp(statusPositive, other.statusPositive, t)!,
      statusCautionary: Color.lerp(
        statusCautionary,
        other.statusCautionary,
        t,
      )!,
      statusDestructive: Color.lerp(
        statusDestructive,
        other.statusDestructive,
        t,
      )!,
      inversePrimary: Color.lerp(inversePrimary, other.inversePrimary, t)!,
      inverseBackground: Color.lerp(
        inverseBackground,
        other.inverseBackground,
        t,
      )!,
      inverseLabel: Color.lerp(inverseLabel, other.inverseLabel, t)!,
      staticWhite: Color.lerp(staticWhite, other.staticWhite, t)!,
      staticBlack: Color.lerp(staticBlack, other.staticBlack, t)!,
      fillNormal: Color.lerp(fillNormal, other.fillNormal, t)!,
      fillStrong: Color.lerp(fillStrong, other.fillStrong, t)!,
      fillAlternative: Color.lerp(fillAlternative, other.fillAlternative, t)!,
      materialDimmer: Color.lerp(materialDimmer, other.materialDimmer, t)!,
      pink50: Color.lerp(pink50, other.pink50, t)!,
      pink300: Color.lerp(pink300, other.pink300, t)!,
      pink500: Color.lerp(pink500, other.pink500, t)!,
      pink600: Color.lerp(pink600, other.pink600, t)!,
      pink700: Color.lerp(pink700, other.pink700, t)!,
      blue50: Color.lerp(blue50, other.blue50, t)!,
      blue500: Color.lerp(blue500, other.blue500, t)!,
      blue600: Color.lerp(blue600, other.blue600, t)!,
      blue700: Color.lerp(blue700, other.blue700, t)!,
      gray800: Color.lerp(gray800, other.gray800, t)!,
      actionFill: Color.lerp(actionFill, other.actionFill, t)!,
      controlBorder: Color.lerp(controlBorder, other.controlBorder, t)!,
      weakActionBorder: Color.lerp(
        weakActionBorder,
        other.weakActionBorder,
        t,
      )!,
      weakActionForeground: Color.lerp(
        weakActionForeground,
        other.weakActionForeground,
        t,
      )!,
      insetActionFill: Color.lerp(insetActionFill, other.insetActionFill, t)!,
      disabledActionFill: Color.lerp(
        disabledActionFill,
        other.disabledActionFill,
        t,
      )!,
      disabledActionForeground: Color.lerp(
        disabledActionForeground,
        other.disabledActionForeground,
        t,
      )!,
      brandLink: Color.lerp(brandLink, other.brandLink, t)!,
      brandCanvas: Color.lerp(brandCanvas, other.brandCanvas, t)!,
      brandOnCanvas: Color.lerp(brandOnCanvas, other.brandOnCanvas, t)!,
      accentSubtle: Color.lerp(accentSubtle, other.accentSubtle, t)!,
      accentStrong: Color.lerp(accentStrong, other.accentStrong, t)!,
      accentText: Color.lerp(accentText, other.accentText, t)!,
      unreadIndicator: Color.lerp(unreadIndicator, other.unreadIndicator, t)!,
      actionForeground: Color.lerp(
        actionForeground,
        other.actionForeground,
        t,
      )!,
      actionSecondary: Color.lerp(actionSecondary, other.actionSecondary, t)!,
      selectionBackground: Color.lerp(
        selectionBackground,
        other.selectionBackground,
        t,
      )!,
      selectionForeground: Color.lerp(
        selectionForeground,
        other.selectionForeground,
        t,
      )!,
      checkboxSelectedFill: Color.lerp(
        checkboxSelectedFill,
        other.checkboxSelectedFill,
        t,
      )!,
      infoForeground: Color.lerp(infoForeground, other.infoForeground, t)!,
      iconNormal: Color.lerp(iconNormal, other.iconNormal, t)!,
      onEmphasis: Color.lerp(onEmphasis, other.onEmphasis, t)!,
      raisedSurface: Color.lerp(raisedSurface, other.raisedSurface, t)!,
      navSelectedIcon: Color.lerp(navSelectedIcon, other.navSelectedIcon, t)!,
      navInactive: Color.lerp(navInactive, other.navInactive, t)!,
      shortcutFill: Color.lerp(shortcutFill, other.shortcutFill, t)!,
      shortcutForeground: Color.lerp(
        shortcutForeground,
        other.shortcutForeground,
        t,
      )!,
      shortcutOutline: Color.lerp(shortcutOutline, other.shortcutOutline, t)!,
      outlinedActionText: Color.lerp(
        outlinedActionText,
        other.outlinedActionText,
        t,
      )!,
      outlinedActionBorder: Color.lerp(
        outlinedActionBorder,
        other.outlinedActionBorder,
        t,
      )!,
      mutedCaption: Color.lerp(mutedCaption, other.mutedCaption, t)!,
      brandedActionFill: Color.lerp(
        brandedActionFill,
        other.brandedActionFill,
        t,
      )!,
      brandedActionForeground: Color.lerp(
        brandedActionForeground,
        other.brandedActionForeground,
        t,
      )!,
    );
  }
}

extension AppColorsContext on BuildContext {
  /// `context.colors.labelNormal` 형태로 쓴다.
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}
