import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/startup_splash.dart';
import 'package:highfive/features/auth/presentation/views/splash_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/highfive_brand_mark.dart';

const _destination = ValueKey('destination');

Widget _launch({bool reduceMotion = false}) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: Theme(
      data: AppTheme.appDefault,
      child: const StartupSplash(child: SizedBox(key: _destination)),
    ),
  ),
);

void main() {
  void expectLogoOnly(WidgetTester tester) {
    final splash = find.byType(SplashView);
    final mark = find.descendant(
      of: splash,
      matching: find.byType(HighfiveBrandMark),
    );
    expect(mark, findsOneWidget);
    expect(tester.getCenter(mark), tester.getCenter(splash));
    expect(
      find.descendant(of: splash, matching: find.byType(HighfiveWordmark)),
      findsNothing,
    );
    expect(
      find.descendant(of: splash, matching: find.byType(Text)),
      findsNothing,
    );
  }

  testWidgets('앱 이름 없이 가운데 로고만 한 번 재생하고 같은 목적지로 이동한다', (tester) async {
    await tester.pumpWidget(_launch());
    expect(find.byKey(_destination), findsNothing);
    expectLogoOnly(tester);
    final destination = tester.element(
      find.byKey(_destination, skipOffstage: false),
    );
    await tester.pump(const Duration(milliseconds: 800));
    expect(
      tester.widget<SplashView>(find.byType(SplashView)).progress,
      closeTo(.4, .001),
    );
    expectLogoOnly(tester);
    await tester.pump(const Duration(milliseconds: 450));
    expectLogoOnly(tester);
    await tester.pump(const Duration(milliseconds: 749));
    expectLogoOnly(tester);
    await tester.pumpAndSettle();
    expect(tester.element(find.byKey(_destination)), same(destination));
    expect(find.byType(SplashView), findsNothing);
    await tester.pumpWidget(_launch());
    expect(find.byType(SplashView), findsNothing);
  });

  testWidgets('스플래시 배경은 화면을 채우고 심볼은 비대칭 안전 영역 가운데에 놓인다', (tester) async {
    tester.view
      ..physicalSize = const Size(466, 678)
      ..devicePixelRatio = 1
      ..padding = const FakeViewPadding(right: 84, bottom: 34);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: SplashView()));
    final background = find.descendant(
      of: find.byType(SplashView),
      matching: find.byType(ColoredBox),
    );
    expect(tester.getRect(background), const Rect.fromLTWH(0, 0, 466, 678));
    final mark = find.byType(HighfiveBrandMark);
    expect(tester.getCenter(mark), const Offset(191, 322));

    tester.view.padding = const FakeViewPadding(left: 84, top: 34);
    await tester.pump();
    expect(tester.getCenter(mark), const Offset(275, 356));
  });

  testWidgets('동작 줄이기는 완성된 로고를 보이고 시간 경과 없이 목적지를 연다', (tester) async {
    await tester.pumpWidget(_launch(reduceMotion: true));
    expect(tester.widget<SplashView>(find.byType(SplashView)).progress, 1);
    expectLogoOnly(tester);
    await tester.pump();
    expect(find.byKey(_destination), findsOneWidget);
    expect(find.byType(SplashView), findsNothing);
  });

  testWidgets('세션 복원 화면도 같은 위치에 완성된 로고만 보인다', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SplashView()));
    await tester.pumpAndSettle();
    expectLogoOnly(tester);
    expect(
      tester.widget<HighfiveBrandMark>(find.byType(HighfiveBrandMark)).progress,
      1,
    );
  });
}
