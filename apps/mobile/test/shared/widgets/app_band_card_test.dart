import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_band_card.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: Center(child: child)),
  ),
);

const _dot = ValueKey('appBandCard_dot');

void main() {
  testWidgets('누르면 onTap을 한 번 부르고 버튼으로 읽힌다', (tester) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await _pump(
      tester,
      AppBandCard(title: '소음공장 합동공연', date: '10.12(월)', onTap: () => taps++),
    );

    await tester.tap(find.byType(AppBandCard));

    expect(taps, 1);
    expect(
      tester.getSemantics(find.byType(AppBandCard)),
      isSemantics(isButton: true, hasTapAction: true),
    );
    semantics.dispose();
  });

  testWidgets('장소가 있을 때만 일정 뒤에 구분 점을 그린다', (tester) async {
    await _pump(
      tester,
      const AppBandCard(title: '소음공장 합동공연', date: '10.12(월)', time: '19:00'),
    );
    expect(find.byKey(_dot), findsNothing);

    await _pump(
      tester,
      const AppBandCard(title: '소음공장 합동공연', date: '10.12(월)', place: '서울 마포구'),
    );
    expect(find.byKey(_dot), findsOneWidget);
  });

  testWidgets('네트워크 포스터는 그리는 크기에 맞춰 줄여 디코딩한다', (tester) async {
    await _pump(
      tester,
      MediaQuery(
        data: const MediaQueryData(devicePixelRatio: 3),
        child: const Offstage(
          child: AppBandCard(
            title: '소음공장 합동공연',
            date: '10.12(월)',
            poster: NetworkImage('https://example.invalid/p.jpg'),
          ),
        ),
      ),
    );

    final box = tester
        .widgetList<Container>(find.byType(Container, skipOffstage: false))
        .map((c) => c.decoration)
        .whereType<BoxDecoration>()
        .firstWhere((d) => d.image != null);
    final image = box.image!.image as ResizeImage;
    expect(image.width, 516); // 86 * 2 * 3
  });

  testWidgets('포스터가 없으면 예외 없이 회색 칸을 그린다', (tester) async {
    await _pump(tester, const AppBandCard(title: '제목', date: '10.12(월)'));

    expect(tester.takeException(), isNull);
    final slot = tester
        .widgetList<Container>(find.byType(Container))
        .map((c) => c.decoration)
        .whereType<BoxDecoration>()
        .where((d) => d.image == null && d.color != null)
        .single;
    expect(slot.color, AppTheme.light.extension<AppColors>()!.fillStrong);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('빈 카드는 카드처럼 놓인 자리의 폭을 채운다', (tester) async {
    await _pump(tester, const AppBandEmptyCard(title: '제목', description: '설명'));

    expect(
      tester.getSize(find.byType(AppBandEmptyCard)).width,
      tester.getSize(find.byType(Scaffold)).width,
    );
  });
}
