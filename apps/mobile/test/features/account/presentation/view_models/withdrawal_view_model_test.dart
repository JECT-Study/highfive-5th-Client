import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/account/data/repositories/account_repository.dart';
import 'package:highfive/features/account/models/account_failure.dart';
import 'package:highfive/features/account/models/withdrawal_check.dart';
import 'package:highfive/features/account/presentation/providers/account_providers.dart';
import 'package:highfive/features/account/presentation/view_models/withdrawal_view_model.dart';

/// 응답을 테스트가 [checkResponse]·[withdrawResponse]로 끝낸다.
class _FakeAccountRepository implements AccountRepository {
  var checkResponse = Completer<WithdrawalCheck>();
  var withdrawResponse = Completer<void>();
  int checkCalls = 0;
  int withdrawCalls = 0;

  @override
  Future<WithdrawalCheck> checkWithdrawal() {
    checkCalls++;
    return checkResponse.future;
  }

  @override
  Future<void> withdraw() {
    withdrawCalls++;
    return withdrawResponse.future;
  }
}

const _check = WithdrawalCheck(
  deletedBands: [(id: 3, name: '롹롹', teammateCount: 0)],
);

void main() {
  late _FakeAccountRepository repository;
  late ProviderContainer container;

  setUp(() {
    repository = _FakeAccountRepository();
    container = ProviderContainer.test(
      overrides: [accountRepositoryProvider.overrideWithValue(repository)],
    );
  });

  WithdrawalViewModel viewModel() =>
      container.read(withdrawalViewModelProvider.notifier);

  test('확인 중에는 checking이고, 끝나면 결과를 돌려주고 none으로 돌아온다', () async {
    container.listen(withdrawalViewModelProvider, (_, _) {});
    final result = viewModel().check();
    expect(
      container.read(withdrawalViewModelProvider),
      WithdrawalPending.checking,
    );

    repository.checkResponse.complete(_check);

    expect(await result, same(_check));
    expect(container.read(withdrawalViewModelProvider), WithdrawalPending.none);
  });

  test('진행 중에 다시 누르면 서버에 또 묻지 않는다', () async {
    container.listen(withdrawalViewModelProvider, (_, _) {});
    final first = viewModel().check();

    expect(await viewModel().check(), isNull);
    await viewModel().withdraw(signOut: () async => fail('세션을 지우면 안 된다'));

    expect(repository.checkCalls, 1);
    expect(repository.withdrawCalls, 0);
    repository.checkResponse.complete(_check);
    await first;
  });

  test('확인이 실패하면 AccountFailure를 던지고 다시 누를 수 있다', () async {
    container.listen(withdrawalViewModelProvider, (_, _) {});
    repository.checkResponse.completeError(
      const AccountFailure(AccountFailureReason.network),
    );

    await expectLater(viewModel().check(), throwsA(isA<AccountFailure>()));
    expect(container.read(withdrawalViewModelProvider), WithdrawalPending.none);

    repository.checkResponse = Completer()..complete(_check);
    expect(await viewModel().check(), same(_check));
  });

  test('탈퇴에 성공하면 세션을 지운다', () async {
    container.listen(withdrawalViewModelProvider, (_, _) {});
    var signedOut = 0;
    repository.withdrawResponse.complete();

    await viewModel().withdraw(signOut: () async => signedOut++);

    expect(signedOut, 1);
  });

  test('탈퇴가 실패하면 세션을 지우지 않는다', () async {
    container.listen(withdrawalViewModelProvider, (_, _) {});
    repository.withdrawResponse.completeError(
      const AccountFailure(AccountFailureReason.notReady),
    );

    await expectLater(
      viewModel().withdraw(signOut: () async => fail('세션을 지우면 안 된다')),
      throwsA(isA<AccountFailure>()),
    );
    expect(container.read(withdrawalViewModelProvider), WithdrawalPending.none);
  });

  test('탈퇴 중에 화면이 닫혀도 서버가 마쳤으면 세션을 지운다', () async {
    final subscription = container.listen(
      withdrawalViewModelProvider,
      (_, _) {},
    );
    var signedOut = 0;
    final done = viewModel().withdraw(signOut: () async => signedOut++);

    subscription.close();
    await container.pump();
    repository.withdrawResponse.complete();
    await done;

    expect(signedOut, 1);
  });

  test('확인 중에 화면이 닫히면 늦은 결과는 버린다', () async {
    final subscription = container.listen(
      withdrawalViewModelProvider,
      (_, _) {},
    );
    final result = viewModel().check();

    subscription.close();
    await container.pump();
    repository.checkResponse.complete(_check);

    expect(await result, isNull);
  });
}
