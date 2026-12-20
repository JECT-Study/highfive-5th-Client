import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_component_tokens.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Figma `BottomSheet`를 띄운다. [builder]가 만든 내용이 손잡이 아래에 들어간다.
/// 보통 `AppModalHeader` → 내용 → `AppButton` 순서로 넣는다.
///
/// 꼭 끝내야 하는 단계(예: 약관 동의)는 [isDismissible]·[enableDrag]를 false로 넘겨
/// 바깥 누르기·끌어내리기로 닫히지 않게 한다. 뒤로 가기는 내용 쪽 `PopScope`가 막는다.
///
/// [useRootNavigator]를 켜면 하단 탭 같은 셸 위, 앱 전체 화면에 연다. 기본은 가까운 Navigator.
/// [maxHeightFactor]를 주면 시트를 현재 화면 높이의 그 비율까지만 키우고(회전·크기 변경도 따라간다)
/// 손잡이는 고정한 채 내용만 스크롤한다.
/// [scrollable]과 함께 쓰지 않는다.
Future<T?> showAppBottomSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool isDismissible = true,
  bool enableDrag = true,
  double horizontalPadding = AppBottomSheetTokens.paddingX,
  bool scrollable = false,
  Color? backgroundColor,
  bool useRootNavigator = false,
  double? maxHeightFactor,
}) {
  assert(maxHeightFactor == null || !scrollable);
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: useRootNavigator,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    backgroundColor: backgroundColor ?? context.colors.backgroundNormal,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppBottomSheetTokens.radius),
      ),
    ),
    barrierColor: context.colors.materialDimmer,
    builder: (context) {
      Widget sheet = AppBottomSheet(
        horizontalPadding: horizontalPadding,
        backgroundColor: backgroundColor,
        scrollBody: maxHeightFactor != null,
        child: Builder(builder: builder),
      );
      if (maxHeightFactor != null) {
        // 빌드마다 현재 화면 높이로 다시 계산해 회전·창 크기 변경을 따라간다.
        sheet = ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * maxHeightFactor,
          ),
          child: sheet,
        );
      }
      if (scrollable) sheet = SingleChildScrollView(child: sheet);
      // 모달은 Scaffold 바깥에 열린다. 키보드만큼 스크롤 영역까지 줄이고
      // 하위 입력 폼이 같은 높이를 다시 더하지 않도록 소비한다.
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: MediaQuery.removeViewInsets(
          context: context,
          removeBottom: true,
          child: sheet,
        ),
      );
    },
  );
}

/// Figma `BottomSheet` 겉모양: 위쪽 둥근 흰 판 + 손잡이.
class AppBottomSheet extends StatelessWidget {
  const AppBottomSheet({
    super.key,
    required this.child,
    this.horizontalPadding = AppBottomSheetTokens.paddingX,
    this.backgroundColor,
    this.scrollBody = false,
  });

  final Widget child;
  final double horizontalPadding;
  final Color? backgroundColor;

  /// 높이가 제한된 시트에서 손잡이는 두고 [child]만 스크롤한다.
  final bool scrollBody;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // 모달의 useSafeArea는 하단을 제외한다. Android 탐색 버튼과는 터치 여백도 둔다.
    final clearance = Theme.of(context).platform == TargetPlatform.android
        ? AppSpacing.x2
        : 0.0;
    final bottom = math.max(
      AppBottomSheetTokens.paddingBottom,
      MediaQuery.paddingOf(context).bottom + clearance,
    );
    // 하단 여백은 시트에서 확보했으므로 내부 SafeArea가 다시 더하지 않는다.
    final body = MediaQuery.removePadding(
      context: context,
      removeBottom: true,
      child: child,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor ?? colors.backgroundNormal,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppBottomSheetTokens.radius),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          horizontalPadding,
          AppBottomSheetTokens.paddingTop,
          horizontalPadding,
          bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppBottomSheetTokens.gap,
          children: [
            Center(
              child: Container(
                width: AppBottomSheetTokens.handleWidth,
                height: AppBottomSheetTokens.handleHeight,
                decoration: BoxDecoration(
                  color: colors.lineStrong,
                  borderRadius: BorderRadius.circular(
                    AppBottomSheetTokens.handleRadius,
                  ),
                ),
              ),
            ),
            scrollBody
                ? Flexible(child: SingleChildScrollView(child: body))
                : body,
          ],
        ),
      ),
    );
  }
}

/// Figma `ModalHeader`. 시트·다이얼로그의 제목과 보조 문구.
class AppModalHeader extends StatelessWidget {
  const AppModalHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.centered = false,
  });

  final String title;
  final String? subtitle;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final align = centered ? TextAlign.center : TextAlign.start;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppBottomSheetTokens.headerGap,
      children: [
        Text(
          title,
          textAlign: align,
          style: textStyles.title1Bold.copyWith(color: colors.labelNormal),
        ),
        if (subtitle != null)
          Text(
            subtitle!,
            textAlign: align,
            style: textStyles.body1Regular.copyWith(color: colors.labelNeutral),
          ),
      ],
    );
  }
}
