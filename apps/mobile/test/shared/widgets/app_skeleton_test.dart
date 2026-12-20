import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/theme/app_typography.dart';
import 'package:highfive/shared/widgets/app_skeleton.dart';

/// 진함→흐림 한 방향(900ms)의 절반.
const _halfFade = Duration(milliseconds: 450);

Color get _lightFill => AppTheme.light.extension<AppColors>()!.fillStrong;

AppTextStyles get _styles => AppTheme.light.extension<AppTextStyles>()!;

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  ThemeData? theme,
  bool reduceMotion = false,
  TextScaler textScaler = TextScaler.noScaling,
}) => tester.pumpWidget(
  MaterialApp(
    theme: theme ?? AppTheme.light,
    home: Scaffold(
      body: MediaQuery(
        data: MediaQueryData(
          disableAnimations: reduceMotion,
          textScaler: textScaler,
        ),
        child: child,
      ),
    ),
  ),
);

Widget _boxes(int count) => Column(
  children: [for (var i = 0; i < count; i++) const AppSkeletonBox(height: 20)],
);

List<Color> _boxColors(WidgetTester tester) => [
  for (final box in tester.widgetList<DecoratedBox>(
    find.descendant(
      of: find.byType(AppSkeletonBox),
      matching: find.byType(DecoratedBox),
    ),
  ))
    (box.decoration as BoxDecoration).color!,
];

void main() {
  for (final theme in [AppTheme.light, AppTheme.concertDark]) {
    testWidgets(
      '${theme.brightness}: 동작 줄이기면 묶음 안 상자도 묶음 밖 상자처럼 fillStrong이다',
      (tester) async {
        final colors = theme.extension<AppColors>()!;
        await _pump(
          tester,
          const Column(
            children: [
              AppSkeleton(child: AppSkeletonBox(height: 20)),
              AppSkeletonBox.circle(size: 44),
            ],
          ),
          theme: theme,
          reduceMotion: true,
        );

        expect(_boxColors(tester), [colors.fillStrong, colors.fillStrong]);
      },
    );
  }

  testWidgets('동작 줄이기면 프레임을 예약하지 않고 pumpAndSettle이 끝난다', (tester) async {
    // MaterialApp 첫 프레임이 한 번 더 예약하는 프레임과 구분하려고 앱을 먼저 띄운다.
    await _pump(tester, const SizedBox.shrink(), reduceMotion: true);
    await tester.pump();
    await _pump(tester, AppSkeleton(child: _boxes(3)), reduceMotion: true);

    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(tester.binding.transientCallbackCount, 0);
    await tester.pumpAndSettle();
  });

  testWidgets('모션이 켜지면 상자 5개가 컨트롤러 하나로 같은 밝기를 함께 오간다', (tester) async {
    await _pump(tester, AppSkeleton(child: _boxes(5)));
    expect(tester.binding.transientCallbackCount, 1);
    expect(_boxColors(tester), everyElement(_lightFill));

    await tester.pump(_halfFade);
    final alphas = _boxColors(tester).map((color) => color.a).toSet();
    expect(alphas, hasLength(1));
    expect(alphas.single, lessThan(1));
  });

  testWidgets('도중에 동작 줄이기를 켜면 기본 색으로 멈추고 끄면 다시 움직인다', (tester) async {
    Widget skeleton() => AppSkeleton(child: _boxes(2));
    await _pump(tester, skeleton());
    await tester.pump(_halfFade);
    expect(_boxColors(tester).first.a, lessThan(1));

    await _pump(tester, skeleton(), reduceMotion: true);
    expect(_boxColors(tester), everyElement(_lightFill));
    expect(tester.binding.transientCallbackCount, 0);
    await tester.pump(_halfFade);
    expect(_boxColors(tester), everyElement(_lightFill));

    await _pump(tester, skeleton());
    expect(tester.binding.transientCallbackCount, 1);
    await tester.pump(_halfFade);
    expect(_boxColors(tester).first.a, lessThan(1));
  });

  testWidgets('TickerMode가 꺼지면 모션이 켜져 있어도 멈춰 pumpAndSettle이 끝나고 다시 켜면 움직인다', (
    tester,
  ) async {
    Widget skeleton({required bool enabled}) => TickerMode(
      enabled: enabled,
      child: AppSkeleton(child: _boxes(2)),
    );
    await _pump(tester, skeleton(enabled: false));
    expect(tester.binding.transientCallbackCount, 0);
    await tester.pumpAndSettle();

    await _pump(tester, skeleton(enabled: true));
    expect(tester.binding.transientCallbackCount, 1);
  });

  testWidgets('묶음마다 주입한 안내 하나만 읽히고 안의 상자와 글은 읽히지 않는다', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      const Column(
        children: [
          AppSkeleton(
            semanticsLabel: 'x',
            child: Column(children: [AppSkeletonBox(height: 20), Text('안쪽 글')]),
          ),
          AppSkeleton(semanticsLabel: 'y', child: AppSkeletonBox(height: 20)),
        ],
      ),
    );

    expect(find.bySemanticsLabel('x'), findsOneWidget);
    expect(find.bySemanticsLabel('y'), findsOneWidget);
    expect(find.bySemanticsLabel('안쪽 글'), findsNothing);
    final group = tester.getSemantics(find.byType(AppSkeletonBox).first);
    expect(group.label, 'x');
    expect(group.childrenCount, 0);
    semantics.dispose();
  });

  testWidgets('묶음 밖 상자는 예외 없이 움직이지 않는 기본 색이고 원형은 지름만큼 차지한다', (tester) async {
    await _pump(tester, const Center(child: AppSkeletonBox.circle(size: 44)));

    expect(tester.takeException(), isNull);
    expect(tester.binding.transientCallbackCount, 0);
    expect(_boxColors(tester), [_lightFill]);
    expect(tester.getSize(find.byType(AppSkeletonBox)), const Size.square(44));
  });

  testWidgets('글 줄은 글자 배율을 따라 막대는 글자 크기, 줄은 행간을 포함한 높이다', (tester) async {
    for (final scale in [1.0, 2.0]) {
      await _pump(
        tester,
        AppSkeleton(child: AppSkeletonLine(style: _styles.body1Regular)),
        textScaler: TextScaler.linear(scale),
      );

      expect(
        tester.getSize(find.byType(AppSkeletonLine)).height,
        closeTo(AppFontSize.body1 * AppLineHeight.body1 * scale, 1e-9),
      );
      expect(
        tester.getSize(find.byType(AppSkeletonBox)).height,
        closeTo(AppFontSize.body1 * scale, 1e-9),
      );
    }
  });

  testWidgets('폭 320에서 글 줄은 넘치지 않고 widthFactor만큼 시작 쪽에 붙는다', (tester) async {
    for (final direction in TextDirection.values) {
      await _pump(
        tester,
        Directionality(
          textDirection: direction,
          child: Center(
            child: SizedBox(
              width: 320,
              child: AppSkeleton(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppSkeletonLine(style: _styles.caption1Regular),
                    AppSkeletonLine(
                      style: _styles.caption1Regular,
                      widthFactor: .5,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      final full = tester.getRect(find.byType(AppSkeletonBox).first);
      final half = tester.getRect(find.byType(AppSkeletonBox).last);
      expect(full.width, 320);
      expect(half.width, 160);
      expect(
        direction == TextDirection.ltr ? half.left : half.right,
        direction == TextDirection.ltr ? full.left : full.right,
      );
    }
  });

  for (final reduceMotion in [false, true]) {
    testWidgets('동작 줄이기 $reduceMotion: 트리에서 빠지면 묶음이 만든 컨트롤러 하나를 해제한다', (
      tester,
    ) async {
      await _pump(tester, const SizedBox.shrink(), reduceMotion: reduceMotion);
      final created = <Object>[];
      final disposed = <Object>[];
      void track(ObjectEvent event) {
        if (event.object is! AnimationController) return;
        if (event is ObjectCreated) created.add(event.object);
        if (event is ObjectDisposed) disposed.add(event.object);
      }

      FlutterMemoryAllocations.instance.addListener(track);
      addTearDown(
        () => FlutterMemoryAllocations.instance.removeListener(track),
      );

      await _pump(
        tester,
        AppSkeleton(
          child: Column(
            children: [
              _boxes(3),
              AppSkeletonLine(style: _styles.body1Regular),
            ],
          ),
        ),
        reduceMotion: reduceMotion,
      );
      expect(created, hasLength(1));
      expect(tester.binding.transientCallbackCount, reduceMotion ? 0 : 1);

      await _pump(tester, const SizedBox.shrink(), reduceMotion: reduceMotion);
      expect(tester.takeException(), isNull);
      expect(disposed, created);
      expect(tester.binding.transientCallbackCount, 0);
      // 빠지기 직전 tick이 예약한 마지막 프레임 하나만 남고 그 뒤로는 예약하지 않는다.
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  }
}
