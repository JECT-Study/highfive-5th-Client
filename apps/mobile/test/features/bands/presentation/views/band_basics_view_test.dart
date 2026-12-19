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
import 'package:highfive/features/bands/presentation/views/band_basics_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_chip.dart';
import 'package:highfive/shared/widgets/app_progress_bar.dart';
import 'package:highfive/shared/widgets/app_stepper.dart';

import '../../../../helpers/keyboard_layout.dart';

const BandOptions _options = (
  genres: [(code: 'ROCK', label: '록'), (code: 'ETC', label: '기타')],
  positions: [(code: 'VOCAL', label: '보컬')],
  careerLevels: [
    (code: 'UNDER_1Y', label: '1년 미만'),
    (code: 'Y1_TO_3', label: '1~3년'),
  ],
  regions: [(code: 'SEOUL', label: '서울')],
);

class _FakeBandRepository extends BandRepository {
  _FakeBandRepository({Dio? dio}) : super(BandService(dio ?? Dio()));

  Object? optionsError;

  @override
  Future<BandOptions> fetchOptions() async {
    if (optionsError case final error?) throw error;
    return _options;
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
        theme: AppTheme.concertDark,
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

/// 이름을 쓰고 입력이 멈춘 만큼 시간을 보낸다 (그 뒤 형식 검사기가 안내한다).
Future<void> _typeName(WidgetTester tester, String name) async {
  await tester.enterText(find.byKey(BandBasicsView.nameFieldKey), name);
  await tester.pump(BandCreateViewModel.nameValidationDelay);
}

void main() {
  testWidgets('좁은 화면에서 키보드를 열어도 입력 중인 글자와 하단 버튼이 보인다', (tester) async {
    await _pump(tester);
    await tester.tap(find.byType(AppChip).at(_options.genres.length - 1));
    await checkKeyboardLayout(
      tester,
      fieldKey: BandBasicsView.genreCustomFieldKey,
      actionKey: BandBasicsView.nextButtonKey,
      input: '시티팝',
    );
  });

  testWidgets('서버가 준 장르·연주 기간을 칩으로 보이고, 처음에는 다음을 누를 수 없다', (tester) async {
    await _pump(tester);

    expect(find.text('록'), findsOneWidget);
    expect(find.text('1~3년'), findsOneWidget);
    expect(find.byType(AppStepper), findsNothing);
    final progress = tester.widget<AppStepProgress>(
      find.byType(AppStepProgress),
    );
    expect((progress.current, progress.total), (2, 3));
    expect(find.text('3 / 3 단계'), findsOneWidget);
    expect(find.textContaining('*'), findsNothing);
    expect(_next(tester).onPressed, isNull);
    expect(find.byKey(BandBasicsView.nameMessageKey), findsNothing);
  });

  testWidgets('휴대폰에서 이전과 다음 버튼은 홈 표시기 위에 고정된다', (tester) async {
    await _pump(tester);
    const viewport = Size(375, 812);
    const safeInsets = FakeViewPadding(top: 44, bottom: 34);
    tester.view.physicalSize = viewport;
    tester.view.viewPadding = safeInsets;
    tester.view.padding = safeInsets;
    await tester.pumpAndSettle();

    final previous = find.widgetWithText(AppButton, '이전');
    final next = find.byKey(BandBasicsView.nextButtonKey);
    final previousRect = tester.getRect(previous);
    final nextRect = tester.getRect(next);
    expect(previousRect.bottom, nextRect.bottom);
    expect(nextRect.height, 50);
    expect(nextRect.bottom, viewport.height - safeInsets.bottom - 2);
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(previous), previousRect);
    expect(tester.getRect(next), nextRect);
  });

  testWidgets('이름을 조회하지 않고 다른 필수 항목을 채우면 다음으로 간다', (tester) async {
    final requests = <String>[];
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests.add(options.path);
            handler.resolve(Response(requestOptions: options, statusCode: 404));
          },
        ),
      );
    final calls = await _pump(tester, _FakeBandRepository(dio: dio));

    await _typeName(tester, '새벽 세시');
    expect(find.byKey(BandBasicsView.nameMessageKey), findsNothing);
    await tester.tap(find.text('록'));
    await tester.pump();
    expect(_next(tester).onPressed, isNull);

    await tester.tap(find.text('1~3년'));
    await tester.pump();
    await tester.tap(find.byKey(BandBasicsView.nextButtonKey));

    expect(calls, ['next']);
    expect(requests, isEmpty);
  });

  testWidgets('앞뒤 공백을 뺀 20자는 진행하고 잘못된 이름으로 바꾸면 즉시 비활성화한다', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('록'));
    await tester.tap(find.text('1~3년'));
    await tester.pump();

    final boundaryName = '가' * 20;
    final nameField = find.byKey(BandBasicsView.nameFieldKey);
    Finder counter(int count) =>
        find.descendant(of: nameField, matching: find.text('$count/20'));
    expect(counter(0), findsOneWidget);
    await tester.enterText(nameField, '  $boundaryName  ');
    await tester.pump();
    expect(counter(20), findsOneWidget);
    expect(_next(tester).onPressed, isNotNull);
    expect(find.byKey(BandBasicsView.nameMessageKey), findsNothing);

    for (final name in ['가' * 21, '   ', '새벽!']) {
      await tester.enterText(nameField, name);
      await tester.pump();
      expect(counter(name.trim().length), findsOneWidget);
      expect(_next(tester).onPressed, isNull);
      await tester.pump(BandCreateViewModel.nameValidationDelay);
      expect(find.byKey(BandBasicsView.nameMessageKey), findsOneWidget);
    }

    await _typeName(tester, '새벽 세시');
    expect(_next(tester).onPressed, isNotNull);
    expect(find.byKey(BandBasicsView.nameMessageKey), findsNothing);
  });

  testWidgets('직접입력을 고르면 입력칸이 나오고, 값을 채워야 다음으로 갈 수 있다', (tester) async {
    await _pump(tester);
    await _typeName(tester, '새벽세시');
    await tester.tap(find.text('1~3년'));
    await tester.tap(find.text('직접입력'));
    await tester.pump();

    expect(find.byKey(BandBasicsView.genreCustomFieldKey), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(BandBasicsView)),
      listen: false,
    );
    expect(container.read(bandCreateViewModelProvider).genreCodes, ['ETC']);
    expect(_next(tester).onPressed, isNull);

    await tester.enterText(
      find.byKey(BandBasicsView.genreCustomFieldKey),
      '시티팝',
    );
    await tester.pump();

    expect(_next(tester).onPressed, isNotNull);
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
