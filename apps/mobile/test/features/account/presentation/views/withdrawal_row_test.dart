import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/account/data/repositories/account_repository.dart';
import 'package:highfive/features/account/models/account_failure.dart';
import 'package:highfive/features/account/models/withdrawal_check.dart';
import 'package:highfive/features/account/presentation/providers/account_providers.dart';
import 'package:highfive/features/account/presentation/views/withdrawal_row.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_notice.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';

class _FakeAccountRepository implements AccountRepository {
  _FakeAccountRepository(this.check);

  /// 탈퇴하기를 누를 때마다 돌려줄 확인 결과. 테스트 중에 바꿀 수 있다.
  WithdrawalCheck check;
  Completer<WithdrawalCheck>? checkResponse;
  Object? withdrawError;
  int checkCalls = 0;
  int withdrawCalls = 0;

  @override
  Future<WithdrawalCheck> checkWithdrawal() async {
    checkCalls++;
    return checkResponse?.future ?? check;
  }

  @override
  Future<void> withdraw() async {
    withdrawCalls++;
    if (withdrawError case final error?) throw error;
  }
}

WithdrawalBlocker _blocker(
  WithdrawalBlockerType type,
  int bandId,
  String bandName, [
  String? concertTitle,
  int? memberCount,
]) => (
  type: type,
  bandId: bandId,
  bandName: bandName,
  memberCount: memberCount,
  concertTitle: concertTitle,
);

final _leader = _blocker(WithdrawalBlockerType.leaderHasMembers, 1, '소음공장');
final _concert = _blocker(
  WithdrawalBlockerType.concertNotEnded,
  3,
  '롹롹',
  '겨울 합동공연',
);
final _refund = _blocker(
  WithdrawalBlockerType.refundPending,
  3,
  '롹롹',
  '가을 합동공연',
);

final _blocked = WithdrawalCheck(
  blockers: [_leader, _concert],
  deletedBands: const [(id: 3, name: '롹롹')],
);
const _alone = WithdrawalCheck(deletedBands: [(id: 3, name: '롹롹')]);

Future<void> _pump(
  WidgetTester tester,
  _FakeAccountRepository repository, {
  Future<void> Function()? onWithdrawn,
  ValueChanged<int>? onOpenBand,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [accountRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: WithdrawalRow(
            onWithdrawn: onWithdrawn ?? () async {},
            onOpenBand: onOpenBand,
          ),
        ),
      ),
    ),
  );
}

AppDialog _popup(WidgetTester tester) => tester.widget(find.byType(AppDialog));

Future<void> _tapRow(WidgetTester tester) async {
  await tester.tap(find.byKey(WithdrawalRow.rowKey));
  await tester.pumpAndSettle();
}

Future<void> _tapConfirm(WidgetTester tester) async {
  await tester.tap(find.byType(AppButton).last);
  await tester.pumpAndSettle();
}

Future<void> _tapCancel(WidgetTester tester) async {
  await tester.tap(find.byType(AppButton).first);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('팀원이 있는 밴드의 대표자면 위임 제한 팝업에 밴드를 보이고, 위임하러 가기로 그 밴드를 연다', (
    tester,
  ) async {
    final repository = _FakeAccountRepository(_blocked);
    final opened = <int>[];
    await _pump(tester, repository, onOpenBand: opened.add);

    await _tapRow(tester);

    // 공연 이유도 있지만 위임이 먼저다.
    final popup = _popup(tester);
    expect(popup.destructive, isFalse);
    expect(popup.cancelLabel, isNotNull);
    expect(popup.notice, contains('소음공장'));
    expect(popup.notice, isNot(contains('겨울 합동공연')));

    await _tapConfirm(tester);

    expect(opened, [1]);
    expect(repository.withdrawCalls, 0);
  });

  testWidgets('서버가 팀원 수를 주면 위임 제한 팝업의 밴드 줄에 함께 보인다', (tester) async {
    final counted = _blocker(
      WithdrawalBlockerType.leaderHasMembers,
      1,
      '소음공장',
      null,
      3,
    );
    await _pump(
      tester,
      _FakeAccountRepository(WithdrawalCheck(blockers: [counted])),
    );

    await _tapRow(tester);

    expect(_popup(tester).notice, contains('소음공장 (팀원 3명)'));
  });

  testWidgets('위임할 밴드 없이 공연·환불이 남았으면 이유를 보이고 닫기만 있다', (tester) async {
    final repository = _FakeAccountRepository(
      WithdrawalCheck(blockers: [_concert, _refund]),
    );
    final opened = <int>[];
    await _pump(tester, repository, onOpenBand: opened.add);

    await _tapRow(tester);

    final popup = _popup(tester);
    expect(popup.destructive, isFalse);
    expect(popup.cancelLabel, isNull);
    expect(popup.notice, contains('겨울 합동공연 (롹롹)'));
    expect(popup.notice, contains('가을 합동공연 (롹롹)'));
    expect(find.byType(AppButton), findsOneWidget);

    await _tapConfirm(tester);

    expect(find.byType(AppDialog), findsNothing);
    expect(opened, isEmpty);
    expect(repository.withdrawCalls, 0);
  });

  testWidgets('밴드 화면이 아직 없으면 위임하러 가기는 안내만 보인다', (tester) async {
    await _pump(tester, _FakeAccountRepository(_blocked));

    await _tapRow(tester);
    await _tapConfirm(tester);

    expect(find.byType(AppDialog), findsNothing);
    expect(find.byType(AppNotice), findsOneWidget);
  });

  testWidgets('위임이 필요 없으면 탈퇴 확인 팝업에 함께 삭제되는 밴드를 보이고, 탈퇴하면 세션을 지운다', (
    tester,
  ) async {
    final repository = _FakeAccountRepository(_alone);
    var signedOut = 0;
    await _pump(tester, repository, onWithdrawn: () async => signedOut++);

    await _tapRow(tester);

    final popup = _popup(tester);
    expect(popup.destructive, isTrue);
    expect(popup.warning, contains('롹롹'));

    await _tapConfirm(tester);

    expect(repository.withdrawCalls, 1);
    expect(signedOut, 1);
  });

  testWidgets('확인 뒤 막는 항목이 생겨 서버가 거절하면(USER_006) 다시 확인해 제한 팝업을 보인다', (
    tester,
  ) async {
    final repository = _FakeAccountRepository(_alone)
      ..withdrawError = const AccountFailure(AccountFailureReason.blocked);
    await _pump(
      tester,
      repository,
      onWithdrawn: () async => fail('세션을 지우면 안 된다'),
    );

    await _tapRow(tester);
    repository.check = WithdrawalCheck(blockers: [_concert]);
    await _tapConfirm(tester);

    expect(repository.checkCalls, 2);
    final popup = _popup(tester);
    expect(popup.cancelLabel, isNull);
    expect(popup.notice, contains('겨울 합동공연 (롹롹)'));
  });

  testWidgets('함께 삭제되는 밴드가 없으면 그 줄을 보이지 않는다', (tester) async {
    await _pump(tester, _FakeAccountRepository(const WithdrawalCheck()));

    await _tapRow(tester);

    expect(_popup(tester).warning, isNull);
  });

  testWidgets('취소하면 탈퇴하지 않는다', (tester) async {
    final repository = _FakeAccountRepository(_alone);
    await _pump(
      tester,
      repository,
      onWithdrawn: () async => fail('세션을 지우면 안 된다'),
    );

    await _tapRow(tester);
    await _tapCancel(tester);

    expect(repository.withdrawCalls, 0);
    expect(find.byType(AppDialog), findsNothing);
  });

  testWidgets('탈퇴가 실패하면 세션을 지우지 않고 안내한다', (tester) async {
    final repository = _FakeAccountRepository(_alone)
      ..withdrawError = const AccountFailure(AccountFailureReason.unknown);
    await _pump(
      tester,
      repository,
      onWithdrawn: () async => fail('세션을 지우면 안 된다'),
    );

    await _tapRow(tester);
    await _tapConfirm(tester);

    expect(repository.withdrawCalls, 1);
    expect(find.byType(AppNotice), findsOneWidget);
  });

  testWidgets('확인 중에는 다시 눌러도 한 번만 묻는다', (tester) async {
    final repository = _FakeAccountRepository(_alone)
      ..checkResponse = Completer();
    await _pump(tester, repository);

    await tester.tap(find.byKey(WithdrawalRow.rowKey));
    await tester.pump();
    await tester.tap(find.byKey(WithdrawalRow.rowKey));
    await tester.pump();

    expect(repository.checkCalls, 1);
    repository.checkResponse!.complete(_alone);
    await tester.pumpAndSettle();
    expect(find.byType(AppDialog), findsOneWidget);
  });
}
