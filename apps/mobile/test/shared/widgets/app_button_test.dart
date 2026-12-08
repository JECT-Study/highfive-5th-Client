import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_component_tokens.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: Center(child: child)),
  ),
);

List<double> _loaderAlphas(WidgetTester tester) {
  final dots = find.descendant(
    of: find.byKey(const ValueKey('appButton_loader')),
    matching: find.byType(Container),
  );
  return [
    for (final dot in tester.widgetList<Container>(dots))
      (dot.decoration! as BoxDecoration).color!.a,
  ];
}

void main() {
  testWidgets('누르면 onPressed를 한 번 부른다', (tester) async {
    var taps = 0;
    await _pump(tester, AppButton(label: '다음', onPressed: () => taps++));

    await tester.tap(find.byType(AppButton));

    expect(taps, 1);
  });

  testWidgets('로딩 중에는 눌러도 onPressed를 부르지 않고 글자 대신 로딩 표시를 보인다', (tester) async {
    var taps = 0;
    await _pump(
      tester,
      AppButton(label: '다음', onPressed: () => taps++, loading: true),
    );

    await tester.tap(find.byType(AppButton));

    expect(taps, 0);
    expect(find.byKey(const ValueKey('appButton_loader')), findsOneWidget);
    expect(find.text('다음'), findsNothing);
  });

  testWidgets('로딩 점의 강조가 왼쪽부터 순서대로 이동하고 처음으로 돌아온다', (tester) async {
    var taps = 0;
    final button = AppButton(
      label: '확인',
      onPressed: () => taps++,
      loading: true,
    );
    await _pump(tester, button);
    final size = tester.getSize(find.byType(AppButton));
    final initial = _loaderAlphas(tester);
    expect(initial, orderedEquals([1.0, 0.7, 0.4]));

    const step = Duration(milliseconds: 300);
    for (final expected in [
      [initial[2], initial[0], initial[1]],
      [initial[1], initial[2], initial[0]],
      initial,
    ]) {
      await tester.pump(step);
      final actual = _loaderAlphas(tester);
      for (var i = 0; i < expected.length; i++) {
        expect(actual[i], closeTo(expected[i], 0.001));
      }
      expect(tester.getSize(find.byType(AppButton)), size);
    }

    await tester.tap(find.byType(AppButton));
    expect(taps, 0);
    await _pump(
      tester,
      AppButton(label: button.label, onPressed: () => taps++),
    );
    expect(find.byKey(const ValueKey('appButton_loader')), findsNothing);
    await tester.tap(find.byType(AppButton));
    expect(taps, 1);
  });

  testWidgets('로딩 도중 동작 줄이기를 켜면 정지하고 끄면 모션을 재개한다', (tester) async {
    Widget button({required bool reduceMotion}) => MediaQuery(
      data: MediaQueryData(disableAnimations: reduceMotion),
      child: const AppButton(label: '확인', onPressed: null, loading: true),
    );

    await _pump(tester, button(reduceMotion: false));
    final initial = _loaderAlphas(tester);
    await tester.pump(const Duration(milliseconds: 300));
    expect(_loaderAlphas(tester), isNot(orderedEquals(initial)));

    await _pump(tester, button(reduceMotion: true));
    await tester.pump(const Duration(milliseconds: 300));
    expect(_loaderAlphas(tester), orderedEquals(initial));
    expect(tester.binding.transientCallbackCount, 0);

    await _pump(tester, button(reduceMotion: false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(_loaderAlphas(tester), isNot(orderedEquals(initial)));
  });

  testWidgets('onPressed가 없으면 비활성으로 읽힌다', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, const AppButton(label: '다음', onPressed: null));

    expect(
      tester.getSemantics(find.byType(AppButton)),
      isSemantics(isButton: true, isEnabled: false, hasEnabledState: true),
    );
    semantics.dispose();
  });

  testWidgets('크기별 높이는 컴포넌트 토큰을 따른다', (tester) async {
    final heights = {
      AppButtonSize.large: AppButtonTokens.largeHeight,
      AppButtonSize.compactLarge: AppButtonTokens.compactLargeHeight,
      AppButtonSize.medium: AppButtonTokens.mediumHeight,
      AppButtonSize.small: AppButtonTokens.smallHeight,
    };
    for (final MapEntry(key: size, value: height) in heights.entries) {
      await _pump(tester, AppButton(label: '확인', onPressed: () {}, size: size));
      expect(
        tester.getSize(find.byType(AppButton)).height,
        height,
        reason: '$size',
      );
    }
  });

  testWidgets('아이콘과 글자 사이는 iconGap이 있으면 그 값, 없으면 크기별 토큰이다', (tester) async {
    const iconKey = ValueKey('icon');
    final gaps = {null: AppButtonTokens.largeGap, 10.0: 10.0};
    for (final MapEntry(key: iconGap, value: expected) in gaps.entries) {
      await _pump(
        tester,
        AppButton(
          label: '확인',
          onPressed: () {},
          icon: const SizedBox(key: iconKey),
          iconGap: iconGap,
        ),
      );
      final gap =
          tester.getTopLeft(find.text('확인')).dx -
          tester.getTopRight(find.byKey(iconKey)).dx;
      expect(gap, expected, reason: 'iconGap: $iconGap');
    }
  });

  testWidgets('아이콘 크기는 iconSize가 있으면 그 값, 없으면 크기별 토큰이다', (tester) async {
    const iconKey = ValueKey('icon');
    final sizes = {null: AppButtonTokens.iconSize, 26.0: 26.0};
    for (final MapEntry(key: iconSize, value: expected) in sizes.entries) {
      await _pump(
        tester,
        AppButton(
          label: '확인',
          onPressed: () {},
          icon: const SizedBox.expand(key: iconKey),
          iconSize: iconSize,
        ),
      );
      expect(
        tester.getSize(find.byKey(iconKey)),
        Size.square(expected),
        reason: 'iconSize: $iconSize',
      );
    }
  });
}
