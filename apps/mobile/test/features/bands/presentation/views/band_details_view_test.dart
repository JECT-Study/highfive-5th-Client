import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/network/session_expiry.dart';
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

import '../../../../helpers/keyboard_layout.dart';

const BandOptions _options = (
  genres: [(code: 'ROCK', label: '록')],
  positions: [(code: 'VOCAL', label: '보컬'), (code: 'CUSTOM', label: '직접입력')],
  careerLevels: [(code: 'Y1_TO_3', label: '1~3년')],
  regions: [
    (code: 'SEOUL', label: '서울'),
    (code: 'BUSAN', label: '부산'),
    (code: 'SEJONG', label: '세종'),
  ],
);

class _FakeBandRepository extends BandRepository {
  _FakeBandRepository() : super(BandService(Dio()));

  Object? optionsError;
  Object? districtsError;
  final districtRequests = <String>[];
  final districts = <String, List<BandOption>>{
    'SEOUL': [
      (code: 'ALL', label: '서울 전체'),
      (code: '11440', label: '마포구'),
      (code: '11380', label: '은평구'),
    ],
    'BUSAN': [(code: '26350', label: '해운대구')],
    'SEJONG': [(code: 'ALL', label: '세종 전체')],
  };

  @override
  Future<BandOptions> fetchOptions() async {
    if (optionsError case final error?) throw error;
    return _options;
  }

  @override
  Future<List<BandOption>> fetchDistricts(String regionCode) async {
    districtRequests.add(regionCode);
    if (districtsError case final error?) throw error;
    return districts[regionCode]!;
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
      bandSessionExpiryProvider.overrideWithValue(SessionExpiry()),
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

Future<void> _fillPositionAndIntroduction(WidgetTester tester) async {
  await tester.tap(find.text('보컬'));
  await tester.enterText(
    find.byKey(BandDetailsView.introductionFieldKey),
    '홍대 인디 밴드',
  );
  await tester.pump();
}

void main() {
  testWidgets('좁은 화면에서 키보드를 열어도 입력 중인 글자와 하단 버튼이 보인다', (tester) async {
    await _pump(tester);
    await checkKeyboardLayout(
      tester,
      fieldKey: BandDetailsView.introductionFieldKey,
      actionKey: BandDetailsView.nextButtonKey,
      input: '첫 줄\n둘째 줄\n셋째 줄\n넷째 줄\n다섯째 줄\n여섯째 줄\n마지막',
    );
  });

  testWidgets('서버가 준 포지션을 칩으로 보이고, 처음에는 다음을 누를 수 없다', (tester) async {
    await _pump(tester);

    expect(find.text('보컬'), findsOneWidget);
    expect(
      tester
          .widget<AppDropdown>(find.byKey(BandDetailsView.regionDropdownKey))
          .value,
      isNull,
    );
    expect(find.byKey(BandDetailsView.districtChipsKey), findsNothing);
    expect(_next(tester).onPressed, isNull);
  });

  testWidgets('시·도를 바꾸면 이전 구 선택이 풀리고 새 시·도의 구를 고를 수 있다', (tester) async {
    final repository = _FakeBandRepository();
    final (_, container) = await _pump(tester, repository);
    expect(repository.districtRequests, isEmpty);

    await _fillPositionAndIntroduction(tester);
    await _pickRegion(tester, '서울');
    await tester.tap(find.text('마포구'));
    await tester.tap(find.text('은평구'));
    await tester.pump();
    expect(
      container.read(bandCreateViewModelProvider).districtCodes,
      unorderedEquals(['11440', '11380']),
    );
    await tester.tap(find.text('마포구'));
    await tester.pump();
    expect(container.read(bandCreateViewModelProvider).districtCodes, [
      '11380',
    ]);
    await tester.tap(find.text('서울 전체'));
    await tester.pump();
    expect(container.read(bandCreateViewModelProvider).districtCodes, ['ALL']);
    await tester.tap(find.text('마포구'));
    await tester.pump();
    expect(container.read(bandCreateViewModelProvider).districtCodes, [
      '11440',
    ]);
    await _pickRegion(tester, '부산');

    expect(repository.districtRequests, ['SEOUL', 'BUSAN']);
    expect(container.read(bandCreateViewModelProvider).regionCode, 'BUSAN');
    expect(container.read(bandCreateViewModelProvider).districtCodes, isEmpty);
    expect(find.text('은평구'), findsNothing);
    expect(
      tester
          .widget<AppDropdown>(find.byKey(BandDetailsView.regionDropdownKey))
          .value,
      '부산',
    );
    expect(_next(tester).onPressed, isNull);
    await tester.tap(find.text('해운대구'));
    await tester.pump();
    expect(_next(tester).onPressed, isNotNull);
  });

  testWidgets('세종은 서버에서 받은 전체 칩을 고르면 다음으로 가고 다시 누르면 선택이 풀린다', (tester) async {
    final (calls, container) = await _pump(tester);

    await _fillPositionAndIntroduction(tester);
    await _pickRegion(tester, '세종');
    expect(_next(tester).onPressed, isNull);

    await tester.tap(find.text('세종 전체'));
    await tester.pump();
    expect(container.read(bandCreateViewModelProvider).districtCodes, ['ALL']);
    await tester.tap(find.byKey(BandDetailsView.nextButtonKey));
    expect(calls, ['next']);
    await tester.tap(find.text('세종 전체'));
    await tester.pump();
    expect(_next(tester).onPressed, isNull);
  });

  for (final requestFailed in [true, false]) {
    final condition = requestFailed ? '구 목록 조회가 실패하면' : '구 목록이 비면';
    testWidgets('$condition 다음을 막고 같은 시·도의 목록을 다시 조회할 수 있다', (tester) async {
      final repository = _FakeBandRepository();
      if (requestFailed) {
        repository.districtsError = const BandFailure(
          BandFailureReason.network,
        );
      } else {
        repository.districts['SEOUL'] = [];
      }
      await _pump(tester, repository);
      await _fillPositionAndIntroduction(tester);
      await _pickRegion(tester, '서울');

      expect(_next(tester).onPressed, isNull);
      repository.districtsError = null;
      repository.districts['SEOUL'] = [(code: '11440', label: '마포구')];
      await tester.tap(find.byKey(BandDetailsView.districtRetryKey));
      await tester.pumpAndSettle();
      expect(repository.districtRequests, ['SEOUL', 'SEOUL']);
      expect(find.byKey(BandDetailsView.districtRetryKey), findsNothing);
      expect(_next(tester).onPressed, isNull);
      await tester.tap(find.text('마포구'));
      await tester.pump();
      expect(_next(tester).onPressed, isNotNull);
    });
  }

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
    await tester.tap(find.text('마포구'));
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
