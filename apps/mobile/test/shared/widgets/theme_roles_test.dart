import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_bottom_nav_bar.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_chip.dart';
import 'package:highfive/shared/widgets/app_icon.dart';
import 'package:highfive/shared/widgets/home/home_action_button.dart';

void main() {
  for (final theme in [AppTheme.light, AppTheme.concertDark]) {
    testWidgets('${theme.brightness}에서 버튼·칩·홈 바로가기·하단 탭이 각 역할 색을 쓴다', (
      tester,
    ) async {
      final colors = theme.extension<AppColors>()!;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Column(
              children: [
                AppButton(label: 'fill', onPressed: () {}),
                AppButton(
                  label: 'weak',
                  variant: AppButtonVariant.weak,
                  onPressed: () {},
                ),
                AppButton(
                  label: 'danger',
                  variant: AppButtonVariant.danger,
                  onPressed: () {},
                ),
                const AppButton(label: 'disabled', onPressed: null),
                AppChip(label: 'selected', selected: true, onTap: () {}),
                Row(
                  children: [
                    HomeActionButton(label: 'add', onPressed: () {}),
                    HomeActionButton(
                      label: 'search',
                      type: HomeActionButtonType.search,
                      onPressed: () {},
                    ),
                  ],
                ),
              ],
            ),
            bottomNavigationBar: AppBottomNavBar(
              items: const [
                (icon: AppIcons.home, label: 'home'),
                (icon: AppIcons.message, label: 'message'),
              ],
              currentIndex: 0,
              onTap: (_) {},
            ),
          ),
        ),
      );

      void expectControl(
        Type type,
        String label,
        Color fill,
        Color foreground, {
        Color? outline,
      }) {
        final material = tester.widget<Material>(
          find.descendant(
            of: find.widgetWithText(type, label),
            matching: find.byType(Material),
          ),
        );
        expect(material.color, fill, reason: label);
        expect(
          tester.widget<Text>(find.text(label)).style?.color,
          foreground,
          reason: label,
        );
        if (outline != null) {
          expect(
            (material.shape! as OutlinedBorder).side.color,
            outline,
            reason: label,
          );
        }
      }

      expectControl(
        AppButton,
        'fill',
        colors.actionFill,
        colors.actionForeground,
      );
      expectControl(
        AppButton,
        'weak',
        colors.raisedSurface,
        colors.weakActionForeground,
        outline: colors.weakActionBorder,
      );
      expectControl(
        AppButton,
        'danger',
        colors.statusDestructive,
        colors.staticWhite,
      );
      expectControl(
        AppButton,
        'disabled',
        colors.disabledActionFill,
        colors.disabledActionForeground,
      );
      expectControl(
        AppChip,
        'selected',
        colors.selectionBackground,
        colors.selectionForeground,
        outline: colors.selectionBackground,
      );
      expectControl(
        HomeActionButton,
        'add',
        colors.shortcutFill,
        colors.shortcutForeground,
      );
      expectControl(
        HomeActionButton,
        'search',
        colors.raisedSurface,
        colors.labelNormal,
        outline: colors.shortcutOutline,
      );

      final nav = find.byType(AppBottomNavBar);
      final navSurface = tester.widget<DecoratedBox>(
        find.descendant(of: nav, matching: find.byType(DecoratedBox)).first,
      );
      // Figma 3343:37002: 하단 탭은 화면 바탕과 같은 색이고 위 선이 없다.
      expect(
        (navSurface.decoration as BoxDecoration).color,
        colors.backgroundNormal,
      );
      expect((navSurface.decoration as BoxDecoration).border, isNull);
      final navIcons = tester.widgetList<AppIcon>(
        find.descendant(of: nav, matching: find.byType(AppIcon)),
      );
      expect(navIcons.map((icon) => icon.color), [
        colors.navSelectedIcon,
        colors.navInactive,
      ]);
      expect(
        tester.widget<Text>(find.text('home')).style?.color,
        colors.labelStrong,
      );
      expect(
        tester.widget<Text>(find.text('message')).style?.color,
        colors.navInactive,
      );
    });
  }
}
