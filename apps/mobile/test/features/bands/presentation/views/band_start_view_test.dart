import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/bands/data/repositories/band_join_repository.dart';
import 'package:highfive/features/bands/data/repositories/fake_band_join_repository.dart';
import 'package:highfive/features/bands/models/band_failure.dart';
import 'package:highfive/features/bands/models/band_invite.dart';
import 'package:highfive/features/bands/presentation/providers/band_providers.dart';
import 'package:highfive/features/bands/presentation/views/band_start_view.dart';
import 'package:highfive/features/bands/presentation/widgets/band_invite_sheet.dart';
import 'package:highfive/features/bands/presentation/widgets/band_invite_summary.dart';
import 'package:highfive/features/bands/presentation/widgets/band_joined_dialog.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';
import 'package:highfive/shared/widgets/app_progress_bar.dart';

/// 화면을 띄우고 "새 밴드 만들기"·합류 완료가 알려진 기록을 돌려받는다.
/// 저장소는 dev 가짜 목록(`K7QX` 합류 가능, `AB12` 이미 합류)을 쓴다.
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
          repository ?? FakeBandJoinRepository(),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: BandStartView(
          onCreate: () => calls.add('create'),
          onJoined: () => calls.add('joined'),
        ),
      ),
    ),
  );
  return calls;
}

/// 찾기는 늘 dev `K7QX` 밴드를 돌려주고, 합류는 [joinResult]가 끝날 때까지 기다리거나 [joinError]로 실패한다.
class _ScriptedRepository implements BandJoinRepository {
  _ScriptedRepository({this.joinResult, this.joinError});

  final Completer<JoinedBand>? joinResult;
  final Object? joinError;
  int joinCount = 0;

  @override
  Future<BandInvite> findByCode(String inviteCode) async =>
      FakeBandJoinRepository.devInvites['K7QX']!;

  @override
  Future<JoinedBand> join(String inviteCode) {
    joinCount++;
    if (joinError case final error?) return Future.error(error);
    return joinResult?.future ?? Future.value((id: 1, name: '소음공장'));
  }
}

/// 코드를 넣고 "다음"을 눌러 시트가 다 열릴 때까지 기다린다.
Future<void> _find(WidgetTester tester, String code) async {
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
  testWidgets('온보딩에서는 단계 표시가 있고 이전이 꺼진다', (tester) async {
    await _pump(tester);

    expect(find.byType(AppStepProgress), findsOneWidget);
    final back = tester.widgetList<AppButton>(find.byType(AppButton)).first;
    expect(back.onPressed, isNull);
  });

  testWidgets('마이페이지에서 열면 단계 표시를 빼고 이전으로 닫는다', (tester) async {
    final calls = <String>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bandJoinRepositoryProvider.overrideWithValue(
            FakeBandJoinRepository(),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: BandStartView(
            onCreate: () {},
            onJoined: () {},
            onBack: () => calls.add('back'),
            showSteps: false,
          ),
        ),
      ),
    );

    expect(find.byType(AppStepProgress), findsNothing);
    await tester.tap(find.byType(AppButton).first);
    expect(calls, ['back']);
  });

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

  testWidgets('있는 코드는 확인 시트를 열고, 다시 입력하기는 닫고 코드를 남긴다', (tester) async {
    await _pump(tester);
    await _find(tester, 'K7QX');

    expect(find.byType(BandInviteSheet), findsOneWidget);
    expect(find.byType(BandInviteSummary), findsOneWidget);

    await tester.tap(find.byKey(BandInviteSheet.retryButtonKey));
    await tester.pumpAndSettle();

    expect(find.byType(BandInviteSheet), findsNothing);
    expect(_fieldText(tester), 'K7QX');
    expect(_next(tester).onPressed, isNotNull);
  });

  testWidgets('합류 중에는 버튼이 눌리지 않는다', (tester) async {
    final join = Completer<JoinedBand>();
    final repository = _ScriptedRepository(joinResult: join);
    await _pump(tester, repository);
    await _find(tester, 'K7QX');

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

  testWidgets('합류하면 시트를 닫고 완료 팝업을 띄우고, 홈으로 가기를 누르면 알린다', (tester) async {
    final calls = await _pump(tester);
    await _find(tester, 'K7QX');

    await tester.tap(find.byKey(BandInviteSheet.joinButtonKey));
    await tester.pumpAndSettle();

    expect(find.byType(BandInviteSheet), findsNothing);
    expect(find.byType(BandJoinedPopup), findsOneWidget);
    expect(
      tester
          .widget<AppButton>(find.byKey(BandJoinedPopup.profileButtonKey))
          .onPressed,
      isNull,
    );
    expect(calls, isEmpty);

    await tester.tap(find.byKey(BandJoinedPopup.homeButtonKey));
    await tester.pumpAndSettle();

    expect(find.byType(BandJoinedPopup), findsNothing);
    expect(calls, ['joined']);
  });

  testWidgets('합류 때 이미 합류한 밴드면 시트를 닫고 입력칸 아래 안내', (tester) async {
    await _pump(
      tester,
      _ScriptedRepository(
        joinError: const BandFailure(BandFailureReason.alreadyMember),
      ),
    );
    await _find(tester, 'K7QX');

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
    await _find(tester, 'K7QX');

    await tester.tap(find.byKey(BandInviteSheet.joinButtonKey));
    await tester.pumpAndSettle();

    expect(find.byType(AppDialog), findsOneWidget);
    expect(find.byType(BandInviteSheet), findsOneWidget);
  });
}
