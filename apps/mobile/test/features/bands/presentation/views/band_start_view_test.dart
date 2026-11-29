import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/bands/data/repositories/fake_band_join_repository.dart';
import 'package:highfive/features/bands/presentation/providers/band_providers.dart';
import 'package:highfive/features/bands/presentation/views/band_start_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';

/// 화면을 띄우고 "새 밴드 만들기"가 눌린 기록을 돌려받는다.
/// 저장소는 dev 가짜 목록(`K7QX` 합류 가능, `AB12` 이미 합류)을 쓴다.
Future<List<String>> _pump(WidgetTester tester) async {
  final calls = <String>[];
  tester.view.physicalSize = const Size(375, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        bandJoinRepositoryProvider.overrideWithValue(FakeBandJoinRepository()),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: BandStartView(onCreate: () => calls.add('create')),
      ),
    ),
  );
  return calls;
}

AppButton _next(WidgetTester tester) =>
    tester.widget<AppButton>(find.byKey(BandStartView.nextButtonKey));

String _fieldText(WidgetTester tester) => tester
    .widget<TextField>(
      find.descendant(
        of: find.byKey(BandStartView.codeFieldKey),
        matching: find.byType(TextField),
      ),
    )
    .controller!
    .text;

void main() {
  testWidgets('새 밴드 만들기를 누르면 알린다', (tester) async {
    final calls = await _pump(tester);

    await tester.tap(find.byKey(BandStartView.createCardKey));

    expect(calls, ['create']);
  });

  testWidgets('입력은 대문자 4자리로 맞추고, 4자리가 되어야 다음이 켜진다', (tester) async {
    await _pump(tester);
    expect(_next(tester).onPressed, isNull);

    await tester.enterText(find.byKey(BandStartView.codeFieldKey), 'k7q');
    await tester.pump();
    expect(_fieldText(tester), 'K7Q');
    expect(_next(tester).onPressed, isNull);

    await tester.enterText(find.byKey(BandStartView.codeFieldKey), 'k7qx9');
    await tester.pump();
    expect(_fieldText(tester), 'K7QX');
    expect(_next(tester).onPressed, isNotNull);
  });

  for (final code in ['ZZZZ', 'AB12']) {
    testWidgets('$code: 입력칸 아래 안내를 보이고 코드를 고치면 지운다', (tester) async {
      await _pump(tester);
      await tester.enterText(find.byKey(BandStartView.codeFieldKey), code);
      await tester.pump();

      await tester.tap(find.byKey(BandStartView.nextButtonKey));
      await tester.pump();

      expect(find.byKey(BandStartView.codeMessageKey), findsOneWidget);
      expect(_next(tester).onPressed, isNull);

      await tester.enterText(find.byKey(BandStartView.codeFieldKey), 'K7QX');
      await tester.pump();
      expect(find.byKey(BandStartView.codeMessageKey), findsNothing);
      expect(_next(tester).onPressed, isNotNull);
    });
  }

  testWidgets('있는 코드는 안내 없이 다음이 꺼진다 (시트가 열린다)', (tester) async {
    await _pump(tester);
    await tester.enterText(find.byKey(BandStartView.codeFieldKey), 'K7QX');
    await tester.pump();

    await tester.tap(find.byKey(BandStartView.nextButtonKey));
    await tester.pump();

    expect(find.byKey(BandStartView.codeMessageKey), findsNothing);
    expect(_next(tester).onPressed, isNull);
  });
}
