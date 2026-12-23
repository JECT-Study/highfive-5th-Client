import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_delete_button.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/theme/app_typography.dart';
import 'package:highfive/shared/widgets/app_stepper.dart';
import 'package:highfive/shared/widgets/app_tab_list.dart';
import 'package:highfive/shared/widgets/app_top_bar.dart';

void main() {
  test('라이트의 Material 강조색과 공용 버튼 및 홈 버튼의 색을 보존한다', () {
    final theme = AppTheme.light;
    final colors = theme.extension<AppColors>()!;

    expect(theme.brightness, Brightness.light);
    expect(theme.colorScheme.primary, colors.pink500);
    expect(colors.actionFill, const Color(0xFF000000));
    expect(colors.shortcutFill, const Color(0xFF171719));
    expect(colors.raisedSurface, colors.backgroundNormal);
    expect(colors.navSelectedIcon, colors.gray800);
  });

  test('공연 팔레트로 만든 Material 테마의 본문과 컨트롤도 어두운 표면을 쓴다', () {
    final theme = AppTheme.concertDark;
    final colors = theme.extension<AppColors>()!;

    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, colors.backgroundNormal);
    expect(theme.colorScheme.surfaceContainer, colors.raisedSurface);
    expect(theme.colorScheme.surfaceContainerHigh, colors.fillStrong);
    expect(theme.colorScheme.primary, colors.actionFill);
    expect(theme.colorScheme.onPrimary, colors.actionForeground);
    expect(theme.textTheme.bodyMedium?.color, colors.labelNormal);
    expect(theme.iconTheme.color, colors.iconNormal);
  });

  test('공용 버튼의 색을 바꾸거나 보간해도 본문과 다른 역할은 독립적이다', () {
    final light = AppColors.light;
    final dark = AppColors.concertDark;
    final override = light.copyWith(actionFill: dark.actionFill);
    expect(override.actionFill, dark.actionFill);
    expect(override.labelStrong, light.labelStrong);
    expect(override.brandedActionFill, light.brandedActionFill);

    final middle = light.lerp(dark, 0.5);
    expect(
      middle.actionFill,
      Color.lerp(light.actionFill, dark.actionFill, 0.5),
    );
    expect(
      middle.raisedSurface,
      Color.lerp(light.raisedSurface, dark.raisedSurface, 0.5),
    );
  });

  test('아이콘, 강조면 위 전경, 안내문, 체크박스 색을 독립적으로 바꾸고 보간한다', () {
    final light = AppColors.light;
    final custom = light.copyWith(
      iconNormal: Colors.indigo,
      onEmphasis: Colors.orange,
      infoForeground: Colors.amber,
      checkboxSelectedFill: Colors.cyan,
    );
    final middle = light.lerp(custom, 0.5);
    for (final (before, after, expected, blended) in [
      (light.iconNormal, custom.iconNormal, Colors.indigo, middle.iconNormal),
      (light.onEmphasis, custom.onEmphasis, Colors.orange, middle.onEmphasis),
      (
        light.infoForeground,
        custom.infoForeground,
        Colors.amber,
        middle.infoForeground,
      ),
      (
        light.checkboxSelectedFill,
        custom.checkboxSelectedFill,
        Colors.cyan,
        middle.checkboxSelectedFill,
      ),
    ]) {
      expect(after, expected);
      expect(blended, Color.lerp(before, expected, 0.5));
    }
  });

  test('입장 가능 배지의 바탕과 글자는 문의 태그 색과 독립적으로 바뀐다', () {
    final colors = AppColors.concertDark;
    final custom = colors.copyWith(
      entryAvailableSurface: Colors.white,
      entryAvailableLabel: Colors.black,
    );
    final middle = colors.lerp(custom, 0.5);

    expect(custom.entryAvailableSurface, Colors.white);
    expect(custom.entryAvailableLabel, Colors.black);
    expect(middle.secondaryTintSurface, colors.secondaryTintSurface);
    expect(
      middle.entryAvailableSurface,
      Color.lerp(colors.entryAvailableSurface, Colors.white, 0.5),
    );
    expect(
      middle.entryAvailableLabel,
      Color.lerp(colors.entryAvailableLabel, Colors.black, 0.5),
    );
  });

  test('글자 스타일의 색은 labelNormal 토큰이다', () {
    final t = AppTheme.light.textTheme;

    for (final style in [
      t.headlineSmall,
      t.titleLarge,
      t.bodyMedium,
      t.bodySmall,
    ]) {
      expect(style?.color, AppColors.light.labelNormal);
    }
  });

  test('Material 글자 스타일은 Pretendard와 Figma 스타일 값을 쓴다', () {
    final t = AppTheme.light.textTheme;
    final s = AppTextStyles.standard;

    expect(t.bodyMedium?.fontFamily, AppFontFamily.pretendard);
    expect(t.bodyMedium?.fontSize, s.body1Regular.fontSize);
    expect(t.bodyMedium?.fontWeight, FontWeight.w400);
    expect(t.titleLarge?.fontSize, s.title1Bold.fontSize);
    expect(t.titleLarge?.fontWeight, FontWeight.w700);
  });

  test('Head(B)는 Head(SB)와 크기·행간이 같고 굵기만 Bold다', () {
    final s = AppTextStyles.standard;

    expect(s.headBold.fontSize, s.head.fontSize);
    expect(s.headBold.height, s.head.height);
    expect(s.headBold.fontWeight, FontWeight.w700);
    // 기존 화면이 쓰는 head는 Head(SB) 그대로다.
    expect(s.head.fontWeight, FontWeight.w600);
  });

  testWidgets('어느 테마에서도 목록과 버튼을 눌렀을 때 물결이 퍼지지 않는다', (tester) async {
    for (final theme in [AppTheme.light, AppTheme.concertDark]) {
      final controls = [
        const ListTile(title: SizedBox(), onTap: _noop),
        const InkWell(onTap: _noop, child: SizedBox(width: 80, height: 48)),
        const TextButton(onPressed: _noop, child: SizedBox()),
        const FilledButton(onPressed: _noop, child: SizedBox()),
        const IconButton(onPressed: _noop, icon: SizedBox()),
      ];
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(body: Column(children: controls)),
        ),
      );
      for (final control in controls) {
        final ink = find.descendant(
          of: find.byWidget(control),
          matching: find.byWidgetPredicate((widget) => widget is InkResponse),
          matchRoot: true,
        );
        final response = tester.widget<InkResponse>(ink.first);
        final factory =
            response.splashFactory ??
            Theme.of(tester.element(ink.first)).splashFactory;
        expect(factory, NoSplash.splashFactory, reason: '$control');
      }
    }
  });

  testWidgets('탭·아이콘·글자 버튼을 누르고 있어도 바탕색이 바뀌지 않는다', (tester) async {
    for (final theme in [AppTheme.light, AppTheme.concertDark]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Column(
              children: [
                AppTabList(
                  labels: const ['공고', '밴드'],
                  selectedIndex: 0,
                  onSelected: (_) {},
                ),
                const AppIconButton(
                  icon: SizedBox(),
                  tooltip: '닫기',
                  onPressed: _noop,
                ),
                const AppStepper(
                  valueLabel: '1',
                  onDecrement: _noop,
                  onIncrement: _noop,
                ),
                const ConcertDeleteButton(onPressed: _noop),
                const TextButton(onPressed: _noop, child: SizedBox()),
                const FilledButton(onPressed: _noop, child: SizedBox()),
                const ListTile(title: SizedBox(), onTap: _noop),
              ],
            ),
          ),
        ),
      );
      final inks = find.byWidgetPredicate((widget) => widget is InkResponse);
      expect(inks, findsNWidgets(9));
      for (final element in inks.evaluate()) {
        final ink = element.widget as InkResponse;
        final pressed =
            ink.overlayColor?.resolve({WidgetState.pressed}) ??
            ink.highlightColor ??
            Theme.of(element).highlightColor;
        expect(pressed.a, 0, reason: '$ink');
      }
    }
  });
}

void _noop() {}
