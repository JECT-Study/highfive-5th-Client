import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/bands/data/repositories/fake_band_profile_repository.dart';
import 'package:highfive/features/bands/models/band_profile.dart';
import 'package:highfive/features/bands/presentation/providers/band_profile_providers.dart';
import 'package:highfive/features/bands/presentation/widgets/my_bands_section.dart';
import 'package:highfive/shared/theme/app_theme.dart';

class _Bands extends FakeBandProfileRepository {
  _Bands(this.ids);

  final List<int> ids;

  @override
  Future<List<MyBand>> fetchMyBands() async => [
    for (final id in ids) (bandId: id, name: 'team $id', profileImageUrl: null),
  ];
}

/// 띄우고 밴드 열기·"+" 누르기 기록을 돌려받는다.
Future<List<String>> _pump(WidgetTester tester, List<int> ids) async {
  final calls = <String>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [bandProfileRepositoryProvider.overrideWithValue(_Bands(ids))],
      child: MaterialApp(
        theme: AppTheme.concertDark,
        home: Scaffold(
          body: MyBandsSection(
            onOpenBand: (id) => calls.add('open $id'),
            onAddBand: () => calls.add('add'),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return calls;
}

void main() {
  testWidgets('밴드 뒤의 "+" 원을 누르면 밴드 시작을 연다고 알린다', (tester) async {
    final calls = await _pump(tester, [3, 7]);

    await tester.tap(find.byKey(MyBandsSection.addButtonKey));

    expect(calls, ['add']);
    // "+"는 맨 끝에 있다.
    expect(
      tester.getTopLeft(find.byKey(MyBandsSection.addButtonKey)).dx,
      greaterThan(tester.getTopLeft(find.text('team 7')).dx),
    );
  });

  testWidgets('속한 밴드가 없어도 "+" 원은 보인다', (tester) async {
    await _pump(tester, []);

    expect(find.byKey(MyBandsSection.addButtonKey), findsOneWidget);
  });
}
