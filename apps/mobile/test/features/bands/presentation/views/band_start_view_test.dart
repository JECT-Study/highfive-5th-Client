import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/bands/data/repositories/band_join_repository.dart';
import 'package:highfive/features/bands/models/band_failure.dart';
import 'package:highfive/features/bands/models/band_preview.dart';
import 'package:highfive/features/bands/models/band_rules.dart';
import 'package:highfive/features/bands/models/joined_band.dart';
import 'package:highfive/features/bands/presentation/providers/band_providers.dart';
import 'package:highfive/features/bands/presentation/views/band_start_view.dart';
import 'package:highfive/shared/widgets/onboarding/onboarding_option_card.dart';
import 'package:highfive/features/bands/presentation/widgets/band_invite_sheet.dart';
import 'package:highfive/features/bands/presentation/widgets/band_joined_dialog.dart';
import 'package:highfive/features/bands/presentation/widgets/band_preview_summary.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';

import '../../../../helpers/keyboard_layout.dart';

/// 화면을 띄우고 "새 밴드 만들기"·합류 완료·밴드 프로필 열기·"이전"이 알려진 기록을 돌려받는다.
/// 저장소를 주지 않으면 [_CodeRepository]를 쓴다.
Future<List<String>> _pump(
  WidgetTester tester, [
  BandJoinRepository? repository,
]) async {
  final calls = <String>[];
  tester.view.physicalSize = const Size(375, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        bandJoinRepositoryProvider.overrideWithValue(
          repository ?? _CodeRepository(),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: BandStartView(
          onCreate: () => calls.add('create'),
          onJoined: () => calls.add('joined'),
          onOpenBand: (bandId) => calls.add('open $bandId'),
          onBack: () => calls.add('back'),
        ),
      ),
    ),
  );
  return calls;
}

const BandPreview _preview = (
  id: 1,
  name: '소음공장',
  profileImageUrl: null,
  leaderNickname: '김스피커',
  genres: ['록'],
  careerLevel: '1~3년 연주',
  introduction: '홍대에서 활동하는 4인조 락 밴드예요.',
);

/// 서버 대신 `K7QX`는 찾고 합류시키고, `AB12`는 이미 합류한 밴드, 그 밖은 없는 코드로 답한다.
class _CodeRepository implements BandJoinRepository {
  @override
  Future<BandPreview> preview(String inviteCode) async => switch (inviteCode) {
    'K7QX' => _preview,
    'AB12' => throw const BandFailure(BandFailureReason.alreadyMember),
    _ => throw const BandFailure(BandFailureReason.inviteNotFound),
  };

  @override
  Future<JoinedBand> join(String inviteCode) async => switch (inviteCode) {
    'K7QX' => (id: 1, name: '소음공장'),
    'AB12' => throw const BandFailure(BandFailureReason.alreadyMember),
    _ => throw const BandFailure(BandFailureReason.inviteNotFound),
  };
}

/// 찾기는 [previewResult]가, 합류는 [joinResult]가 끝날 때까지 기다리거나 [joinError]로 실패한다.
class _ScriptedRepository implements BandJoinRepository {
  _ScriptedRepository({
    this.previewResult,
    this.previewBand = _preview,
    this.joinResult,
    this.joinError,
  });

  final Completer<BandPreview>? previewResult;
  final BandPreview previewBand;
  final Completer<JoinedBand>? joinResult;
  final Object? joinError;
  int joinCount = 0;

  @override
  Future<BandPreview> preview(String inviteCode) =>
      previewResult?.future ?? Future.value(previewBand);

  @override
  Future<JoinedBand> join(String inviteCode) {
    joinCount++;
    if (joinError case final error?) return Future.error(error);
    return joinResult?.future ?? Future.value((id: 1, name: '소음공장'));
  }
}

/// 코드를 넣고 "다음"을 눌러 시트가 다 열릴 때까지 기다린다.
Future<void> _openSheet(WidgetTester tester, String code) async {
  await tester.enterText(find.byKey(BandStartView.codeFieldKey), code);
  await tester.pump();
  await tester.tap(find.byKey(BandStartView.nextButtonKey));
  await tester.pumpAndSettle();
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
  testWidgets('좁은 화면에서 키보드를 열어도 입력 중인 글자와 하단 버튼이 보인다', (tester) async {
    await _pump(tester);
    await checkKeyboardLayout(
      tester,
      fieldKey: BandStartView.codeFieldKey,
      actionKey: BandStartView.nextButtonKey,
      input: 'K7QX',
    );
  });

  testWidgets('고르기 전에는 다음이 꺼져 있고, 밴드 만들기를 고르고 다음을 눌러야 알린다', (tester) async {
    final calls = await _pump(tester);
    expect(_next(tester).onPressed, isNull);

    await tester.tap(find.byKey(BandStartView.codeCardKey));
    await tester.pump();
    expect(_next(tester).onPressed, isNull);

    await tester.tap(find.byKey(BandStartView.createCardKey));
    await tester.pump();
    expect(calls, isEmpty);

    await tester.tap(find.byKey(BandStartView.nextButtonKey));
    expect(calls, ['create']);
  });

  testWidgets('고른 카드만 골라진 상태(테두리)로 보인다', (tester) async {
    await _pump(tester);
    OnboardingOptionCard card(Key key) =>
        tester.widget<OnboardingOptionCard>(find.byKey(key));
    expect(card(BandStartView.createCardKey).selected, isFalse);
    expect(card(BandStartView.codeCardKey).selected, isFalse);

    await tester.tap(find.byKey(BandStartView.createCardKey));
    await tester.pump();
    expect(card(BandStartView.createCardKey).selected, isTrue);
    expect(card(BandStartView.codeCardKey).selected, isFalse);

    await tester.tap(find.byKey(BandStartView.codeFieldKey));
    await tester.pump();
    expect(card(BandStartView.createCardKey).selected, isFalse);
    expect(card(BandStartView.codeCardKey).selected, isTrue);
  });

  testWidgets('이전을 누르면 프로필을 고치러 간다고 알린다', (tester) async {
    final calls = await _pump(tester);

    await tester.tap(find.byKey(BandStartView.backButtonKey));

    expect(calls, ['back']);
  });

  testWidgets('입력은 대문자 4자리로 맞추고, 4자리가 되어야 다음이 켜진다', (tester) async {
    await _pump(tester);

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
    testWidgets('$code: 시트를 열지 않고 입력칸 아래 안내, 코드를 고치면 지운다', (tester) async {
      await _pump(tester);
      await _openSheet(tester, code);

      expect(find.byType(BandInviteSheet), findsNothing);
      expect(find.byKey(BandStartView.codeMessageKey), findsOneWidget);
      expect(_next(tester).onPressed, isNull);

      await tester.enterText(find.byKey(BandStartView.codeFieldKey), 'K7QX');
      await tester.pump();
      expect(find.byKey(BandStartView.codeMessageKey), findsNothing);
      expect(_next(tester).onPressed, isNotNull);
    });
  }

  testWidgets('찾은 뒤 합류할 때 밴드가 사라졌으면 시트를 닫고 입력칸 아래 안내', (tester) async {
    await _pump(
      tester,
      _ScriptedRepository(
        joinError: const BandFailure(BandFailureReason.inviteNotFound),
      ),
    );
    await _openSheet(tester, 'K7QX');

    await tester.tap(find.byKey(BandInviteSheet.joinButtonKey));
    await tester.pumpAndSettle();

    expect(find.byType(BandInviteSheet), findsNothing);
    expect(find.byKey(BandStartView.codeMessageKey), findsOneWidget);
  });

  testWidgets('밴드를 찾는 동안 다음은 로딩이고 시트는 응답 뒤에 열린다', (tester) async {
    final previewResult = Completer<BandPreview>();
    await _pump(tester, _ScriptedRepository(previewResult: previewResult));
    await tester.enterText(find.byKey(BandStartView.codeFieldKey), 'K7QX');
    await tester.pump();

    await tester.tap(find.byKey(BandStartView.nextButtonKey));
    await tester.pump();
    expect(_next(tester).loading, isTrue);
    expect(find.byType(BandInviteSheet), findsNothing);
    expect(
      tester
          .widget<AppButton>(find.byKey(BandStartView.backButtonKey))
          .onPressed,
      isNull,
    );

    previewResult.complete(_preview);
    await tester.pumpAndSettle();
    expect(_next(tester).loading, isFalse);
    expect(find.byType(BandInviteSheet), findsOneWidget);
  });

  testWidgets('다음은 코드로 찾은 밴드를 시트에 보이고, 다시 입력하기는 닫고 코드를 남긴다', (tester) async {
    await _pump(tester);
    await _openSheet(tester, 'K7QX');

    expect(find.byType(BandInviteSheet), findsOneWidget);
    final summary = find.byType(BandPreviewSummary);
    expect(tester.widget<BandPreviewSummary>(summary).band, same(_preview));
    expect(
      find.descendant(of: summary, matching: find.text(_preview.name)),
      findsOneWidget,
    );

    await tester.tap(find.byKey(BandInviteSheet.retryButtonKey));
    await tester.pumpAndSettle();

    expect(find.byType(BandInviteSheet), findsNothing);
    expect(_fieldText(tester), 'K7QX');
    expect(_next(tester).onPressed, isNotNull);
  });

  testWidgets('작은 화면에서 소개가 200자여도 시트가 넘치지 않고 버튼까지 스크롤된다', (tester) async {
    await _pump(
      tester,
      _ScriptedRepository(
        previewBand: (
          id: _preview.id,
          name: _preview.name,
          profileImageUrl: null,
          leaderNickname: _preview.leaderNickname,
          genres: _preview.genres,
          careerLevel: _preview.careerLevel,
          introduction: '가' * introductionMaxLength,
        ),
      ),
    );
    tester.view.physicalSize = const Size(320, 568);
    await tester.pump();
    await _openSheet(tester, 'K7QX');

    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byKey(BandInviteSheet.joinButtonKey));
    await tester.pumpAndSettle();
    expect(
      find.byKey(BandInviteSheet.joinButtonKey).hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('합류 중에는 버튼이 눌리지 않는다', (tester) async {
    final join = Completer<JoinedBand>();
    final repository = _ScriptedRepository(joinResult: join);
    await _pump(tester, repository);
    await _openSheet(tester, 'K7QX');

    await tester.tap(find.byKey(BandInviteSheet.joinButtonKey));
    await tester.pump();

    expect(
      tester
          .widget<AppButton>(find.byKey(BandInviteSheet.retryButtonKey))
          .onPressed,
      isNull,
    );
    await tester.tap(find.byKey(BandInviteSheet.joinButtonKey));
    expect(repository.joinCount, 1);
    join.complete((id: 1, name: '소음공장'));
    await tester.pump();
  });

  testWidgets('합류하면 시트를 닫고 밴드 요약이 있는 완료 팝업을 띄우고, 홈으로 가기를 누르면 알린다', (
    tester,
  ) async {
    final calls = await _pump(tester);
    await _openSheet(tester, 'K7QX');

    await tester.tap(find.byKey(BandInviteSheet.joinButtonKey));
    await tester.pumpAndSettle();

    expect(find.byType(BandInviteSheet), findsNothing);
    expect(find.byType(BandJoinedPopup), findsOneWidget);
    final summary = tester.widget<BandPreviewSummary>(
      find.descendant(
        of: find.byType(BandJoinedPopup),
        matching: find.byType(BandPreviewSummary),
      ),
    );
    expect(summary.band, same(_preview));
    expect(summary.showIntroduction, isFalse);
    expect(calls, isEmpty);

    await tester.tap(find.byKey(BandJoinedPopup.homeButtonKey));
    await tester.pumpAndSettle();

    expect(find.byType(BandJoinedPopup), findsNothing);
    expect(calls, ['joined']);
  });

  testWidgets('완료 팝업에서 밴드 프로필 보기를 누르면 합류한 밴드를 열라고 알린다', (tester) async {
    final calls = await _pump(tester);
    await _openSheet(tester, 'K7QX');
    await tester.tap(find.byKey(BandInviteSheet.joinButtonKey));
    await tester.pumpAndSettle();

    // 닫히기 전에 두 번 눌러도 한 번만 알리고 밴드 시작 화면은 남는다.
    await tester.tap(find.byKey(BandJoinedPopup.profileButtonKey));
    await tester.tap(find.byKey(BandJoinedPopup.profileButtonKey));
    await tester.pumpAndSettle();

    expect(find.byType(BandJoinedPopup), findsNothing);
    expect(find.byType(BandStartView), findsOneWidget);
    expect(calls, ['open 1']);
  });

  testWidgets('합류 때 이미 합류한 밴드면 시트를 닫고 입력칸 아래 안내', (tester) async {
    await _pump(
      tester,
      _ScriptedRepository(
        joinError: const BandFailure(BandFailureReason.alreadyMember),
      ),
    );
    await _openSheet(tester, 'K7QX');

    await tester.tap(find.byKey(BandInviteSheet.joinButtonKey));
    await tester.pumpAndSettle();

    expect(find.byType(BandInviteSheet), findsNothing);
    expect(find.byKey(BandStartView.codeMessageKey), findsOneWidget);
  });

  testWidgets('합류 때 연결이 끊기면 시트를 둔 채 안내를 띄운다', (tester) async {
    await _pump(
      tester,
      _ScriptedRepository(
        joinError: const BandFailure(BandFailureReason.network),
      ),
    );
    await _openSheet(tester, 'K7QX');

    await tester.tap(find.byKey(BandInviteSheet.joinButtonKey));
    await tester.pumpAndSettle();

    expect(find.byType(AppDialog), findsOneWidget);
    expect(find.byType(BandInviteSheet), findsOneWidget);
  });
}
