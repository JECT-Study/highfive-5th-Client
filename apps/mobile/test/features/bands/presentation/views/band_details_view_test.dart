import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/bands/data/repositories/band_repository.dart';
import 'package:highfive/features/bands/data/services/band_service.dart';
import 'package:highfive/features/bands/models/band_failure.dart';
import 'package:highfive/features/bands/models/band_options.dart';
import 'package:highfive/features/bands/presentation/providers/band_providers.dart';
import 'package:highfive/features/bands/presentation/view_models/band_create_view_model.dart';
import 'package:highfive/features/bands/presentation/views/band_details_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dropdown.dart';

const BandOptions _options = (
  genres: [(code: 'ROCK', label: '록')],
  positions: [(code: 'VOCAL', label: '보컬'), (code: 'CUSTOM', label: '직접입력')],
  careerLevels: [(code: 'Y1_TO_3', label: '1~3년')],
  regions: [(code: 'SEOUL', label: '서울'), (code: 'BUSAN', label: '부산')],
);

/// 선택지를 돌려준다. [optionsError]가 있으면 실패한다.
class _FakeBandRepository extends BandRepository {
  _FakeBandRepository() : super(BandService(Dio()));

  Object? optionsError;

  @override
  Future<BandOptions> fetchOptions() async {
    if (optionsError case final error?) throw error;
    return _options;
  }
}

/// 화면을 띄우고 "이전"·"다음"이 눌린 기록과 컨테이너를 돌려받는다.
Future<(List<String>, ProviderContainer)> _pump(
  WidgetTester tester, [
  _FakeBandRepository? repository,
]) async {
  final calls = <String>[];
  // 칩·입력칸이 모두 보이도록 화면을 길게 둔다.
  tester.view.physicalSize = const Size(375, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    overrides: [
      bandRepositoryProvider.overrideWithValue(
        repository ?? _FakeBandRepository(),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        home: BandDetailsView(
          onBack: () => calls.add('back'),
          onNext: () => calls.add('next'),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (calls, container);
}

AppButton _next(WidgetTester tester) =>
    tester.widget<AppButton>(find.byKey(BandDetailsView.nextButtonKey));

/// 지역 드롭다운을 열고 [label]을 고른다.
Future<void> _pickRegion(WidgetTester tester, String label) async {
  await tester.tap(find.byKey(BandDetailsView.regionDropdownKey));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('서버가 준 포지션을 칩으로 보이고, 처음에는 다음을 누를 수 없다', (tester) async {
    await _pump(tester);

    expect(find.text('보컬'), findsOneWidget);
    expect(
      tester
          .widget<AppDropdown>(find.byKey(BandDetailsView.regionDropdownKey))
          .value,
      isNull,
    );
    expect(_next(tester).onPressed, isNull);
  });

  testWidgets('지역은 시트에서 서버 목록 중 하나를 고르고 드롭다운에 이름을 보인다', (tester) async {
    final (_, container) = await _pump(tester);

    await _pickRegion(tester, '부산');

    expect(container.read(bandCreateViewModelProvider).regionCode, 'BUSAN');
    expect(
      tester
          .widget<AppDropdown>(find.byKey(BandDetailsView.regionDropdownKey))
          .value,
      '부산',
    );
  });

  testWidgets('포지션·지역·소개를 모두 채워야 다음으로 간다', (tester) async {
    final (calls, _) = await _pump(tester);

    await tester.tap(find.text('보컬'));
    await _pickRegion(tester, '서울');
    expect(_next(tester).onPressed, isNull);

    await tester.enterText(
      find.byKey(BandDetailsView.introductionFieldKey),
      '홍대 인디 밴드',
    );
    await tester.pump();
    await tester.tap(find.byKey(BandDetailsView.nextButtonKey));

    expect(calls, ['next']);
  });

  testWidgets('소개를 쓰면 상태에 담고 200자를 넘겨 쓸 수 없다', (tester) async {
    final (_, container) = await _pump(tester);

    await tester.enterText(
      find.byKey(BandDetailsView.introductionFieldKey),
      '가' * 250,
    );
    await tester.pump();

    expect(
      container.read(bandCreateViewModelProvider).introduction.length,
      200,
    );
  });

  testWidgets('포지션 직접입력을 고르면 입력칸이 나오고, 값을 채워야 다음으로 갈 수 있다', (tester) async {
    await _pump(tester);
    await _pickRegion(tester, '서울');
    await tester.enterText(
      find.byKey(BandDetailsView.introductionFieldKey),
      '홍대 인디 밴드',
    );
    await tester.tap(find.text('직접입력'));
    await tester.pump();

    expect(find.byKey(BandDetailsView.positionCustomFieldKey), findsOneWidget);
    expect(_next(tester).onPressed, isNull);

    await tester.enterText(
      find.byKey(BandDetailsView.positionCustomFieldKey),
      '하모니카',
    );
    await tester.pump();

    expect(_next(tester).onPressed, isNotNull);
  });

  testWidgets('선택지를 못 받으면 다시 시도할 수 있다', (tester) async {
    final repository = _FakeBandRepository()
      ..optionsError = const BandFailure(BandFailureReason.network);
    await _pump(tester, repository);
    expect(find.byKey(BandDetailsView.optionsRetryKey), findsOneWidget);

    repository.optionsError = null;
    await tester.tap(find.byKey(BandDetailsView.optionsRetryKey));
    await tester.pumpAndSettle();

    expect(find.text('보컬'), findsOneWidget);
  });

  testWidgets('이전을 누르면 밴드 정보 1로 돌아간다', (tester) async {
    final (calls, _) = await _pump(tester);

    await tester.tap(find.text('이전'));

    expect(calls, ['back']);
  });
}
