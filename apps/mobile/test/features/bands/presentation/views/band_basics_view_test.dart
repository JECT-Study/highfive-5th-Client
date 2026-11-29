import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/bands/data/repositories/band_repository.dart';
import 'package:highfive/features/bands/data/services/band_service.dart';
import 'package:highfive/features/bands/models/band_failure.dart';
import 'package:highfive/features/bands/models/band_name_check_result.dart';
import 'package:highfive/features/bands/models/band_options.dart';
import 'package:highfive/features/bands/presentation/providers/band_providers.dart';
import 'package:highfive/features/bands/presentation/view_models/band_create_view_model.dart';
import 'package:highfive/features/bands/presentation/views/band_basics_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_stepper.dart';

const BandOptions _options = (
  genres: [(code: 'ROCK', label: '록'), (code: 'ETC', label: '기타')],
  positions: [(code: 'VOCAL', label: '보컬')],
  careerLevels: [
    (code: 'UNDER_1Y', label: '1년 미만'),
    (code: 'Y1_TO_3', label: '1~3년'),
  ],
  regions: [(code: 'SEOUL', label: '서울')],
);

/// 선택지와 이름 확인 결과를 돌려준다. [optionsError]·[checkError]가 있으면 실패한다.
class _FakeBandRepository extends BandRepository {
  _FakeBandRepository({
    this.result = BandNameCheckResult.available,
    this.checkError,
  }) : super(BandService(Dio()));

  final BandNameCheckResult result;
  final Object? checkError;
  Object? optionsError;
  final checked = <String>[];

  @override
  Future<BandOptions> fetchOptions() async {
    if (optionsError case final error?) throw error;
    return _options;
  }

  @override
  Future<BandNameCheckResult> checkName(String name) async {
    checked.add(name);
    if (checkError case final error?) throw error;
    return result;
  }
}

/// 화면을 띄우고 "이전"·"다음"이 눌린 기록을 돌려받는다.
Future<List<String>> _pump(
  WidgetTester tester, [
  _FakeBandRepository? repository,
]) async {
  final calls = <String>[];
  // 칩·입력칸이 모두 보이도록 화면을 길게 둔다.
  tester.view.physicalSize = const Size(375, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        bandRepositoryProvider.overrideWithValue(
          repository ?? _FakeBandRepository(),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: BandBasicsView(
          onBack: () => calls.add('back'),
          onNext: () => calls.add('next'),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return calls;
}

AppButton _next(WidgetTester tester) =>
    tester.widget<AppButton>(find.byKey(BandBasicsView.nextButtonKey));

AppButton _checkButton(WidgetTester tester) =>
    tester.widget<AppButton>(find.byKey(BandBasicsView.checkButtonKey));

/// 이름을 쓰고 입력이 멈춘 만큼 시간을 보낸다 (그 뒤 형식 검사기가 안내한다).
Future<void> _typeName(WidgetTester tester, String name) async {
  await tester.enterText(find.byKey(BandBasicsView.nameFieldKey), name);
  await tester.pump(BandCreateViewModel.nameValidationDelay);
}

/// 이름을 쓰고 "중복 확인"을 누른다.
Future<void> _checkName(WidgetTester tester, String name) async {
  await _typeName(tester, name);
  await tester.tap(find.byKey(BandBasicsView.checkButtonKey));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('서버가 준 장르·연주 기간을 칩으로 보이고, 처음에는 다음을 누를 수 없다', (tester) async {
    await _pump(tester);

    expect(find.text('록'), findsOneWidget);
    expect(find.text('1~3년'), findsOneWidget);
    expect(_next(tester).onPressed, isNull);
  });

  testWidgets('형식이 맞는 이름을 써도 서버에 묻지 않고, 중복 확인을 눌러야 묻는다', (tester) async {
    final repository = _FakeBandRepository();
    await _pump(tester, repository);

    await _typeName(tester, '새벽세시');
    expect(repository.checked, isEmpty);
    expect(find.byKey(BandBasicsView.nameMessageKey), findsNothing);
    expect(_checkButton(tester).onPressed, isNotNull);

    await tester.tap(find.byKey(BandBasicsView.checkButtonKey));
    await tester.pumpAndSettle();

    expect(repository.checked, ['새벽세시']);
    expect(find.byKey(BandBasicsView.nameMessageKey), findsOneWidget);
  });

  testWidgets('허용하지 않는 문자는 입력이 멈추면 안내하고 중복 확인을 막는다', (tester) async {
    await _pump(tester);

    await _typeName(tester, '새벽 세시');

    expect(find.byKey(BandBasicsView.nameMessageKey), findsOneWidget);
    expect(_checkButton(tester).onPressed, isNull);
  });

  testWidgets('확인을 통과하고 장르·연주 기간을 고르면 다음으로 간다', (tester) async {
    final calls = await _pump(tester);

    await _checkName(tester, '새벽세시');
    await tester.tap(find.text('록'));
    await tester.pump();
    expect(_next(tester).onPressed, isNull);

    await tester.tap(find.text('1~3년'));
    await tester.pump();
    await tester.tap(find.byKey(BandBasicsView.nextButtonKey));

    expect(calls, ['next']);
  });

  testWidgets('중복이면 안내하고 다음을 막는다', (tester) async {
    await _pump(
      tester,
      _FakeBandRepository(result: BandNameCheckResult.duplicated),
    );

    await _checkName(tester, '새벽세시');
    await tester.tap(find.text('록'));
    await tester.tap(find.text('1~3년'));
    await tester.pump();

    expect(find.byKey(BandBasicsView.nameMessageKey), findsOneWidget);
    expect(_next(tester).onPressed, isNull);
  });

  testWidgets('직접입력을 고르면 입력칸이 나오고, 값을 채워야 다음으로 갈 수 있다', (tester) async {
    await _pump(tester);
    await _checkName(tester, '새벽세시');
    await tester.tap(find.text('1~3년'));
    await tester.tap(find.text('기타'));
    await tester.pump();

    expect(find.byKey(BandBasicsView.genreCustomFieldKey), findsOneWidget);
    expect(_next(tester).onPressed, isNull);

    await tester.enterText(
      find.byKey(BandBasicsView.genreCustomFieldKey),
      '시티팝',
    );
    await tester.pump();

    expect(_next(tester).onPressed, isNotNull);
  });

  testWidgets('팀원 수는 2에서 시작하고 그보다 줄일 수 없다', (tester) async {
    await _pump(tester);

    final stepper = tester.widget<AppStepper>(find.byType(AppStepper));
    expect(stepper.valueLabel, '2');
    expect(stepper.onDecrement, isNull);
    expect(stepper.onIncrement, isNotNull);

    await tester.tap(find.byTooltip('늘리기'));
    await tester.pump();

    expect(tester.widget<AppStepper>(find.byType(AppStepper)).valueLabel, '3');
  });

  testWidgets('중복 확인이 실패하면 아래에 알리고, 버튼을 다시 누를 수 있다', (tester) async {
    await _pump(
      tester,
      _FakeBandRepository(
        checkError: const BandFailure(BandFailureReason.network),
      ),
    );

    await _checkName(tester, '새벽세시');

    expect(find.byKey(BandBasicsView.nameMessageKey), findsOneWidget);
    expect(_checkButton(tester).onPressed, isNotNull);
  });

  testWidgets('선택지를 못 받으면 다시 시도할 수 있다', (tester) async {
    final repository = _FakeBandRepository()
      ..optionsError = const BandFailure(BandFailureReason.network);
    await _pump(tester, repository);
    expect(find.byKey(BandBasicsView.optionsRetryKey), findsOneWidget);

    repository.optionsError = null;
    await tester.tap(find.byKey(BandBasicsView.optionsRetryKey));
    await tester.pumpAndSettle();

    expect(find.text('록'), findsOneWidget);
  });

  testWidgets('이전을 누르면 밴드 시작 화면으로 돌아간다', (tester) async {
    final calls = await _pump(tester);

    await tester.tap(find.text('이전'));

    expect(calls, ['back']);
  });
}
