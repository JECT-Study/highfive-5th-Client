import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/startup_splash.dart';
import 'package:highfive/features/auth/presentation/views/splash_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';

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
  testWidgets('첫 실행 동안 목적지를 마운트한 채 모션을 한 차례 재생한다', (tester) async {
    await tester.pumpWidget(_launch());
    expect(find.byKey(_destination), findsNothing);
    final destination = tester.element(
      find.byKey(_destination, skipOffstage: false),
    );
    await tester.pump(const Duration(milliseconds: 800));
    expect(
      tester.widget<SplashView>(find.byType(SplashView)).progress,
      closeTo(.4, .001),
    );
    final nameOpacity = find.ancestor(
      of: find.byType(Text),
      matching: find.byType(Opacity),
    );
    expect(tester.widget<Opacity>(nameOpacity).opacity, 0);
    await tester.pump(const Duration(milliseconds: 450));
    expect(tester.widget<Opacity>(nameOpacity).opacity, 1);
    await tester.pumpAndSettle();
    expect(tester.element(find.byKey(_destination)), same(destination));
    expect(find.byType(SplashView), findsNothing);
    await tester.pumpWidget(_launch());
    expect(find.byType(SplashView), findsNothing);
  });

  testWidgets('동작 줄이기는 완성된 로고를 보이고 시간 경과 없이 목적지를 연다', (tester) async {
    await tester.pumpWidget(_launch(reduceMotion: true));
    expect(tester.widget<SplashView>(find.byType(SplashView)).progress, 1);
    await tester.pump();
    expect(find.byKey(_destination), findsOneWidget);
    expect(find.byType(SplashView), findsNothing);
  });
}
