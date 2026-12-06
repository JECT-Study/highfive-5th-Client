import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/account_repository.dart';
import '../../models/withdrawal_check.dart';
import '../providers/account_providers.dart';

/// 지금 진행 중인 탈퇴 단계. 진행 중이면 다시 누른 탈퇴하기는 무시한다.
enum WithdrawalPending { none, checking, withdrawing }

/// 설정 > 탈퇴하기의 상태와 명령. 팝업을 고르고 띄우는 일은 화면이 한다.
final withdrawalViewModelProvider =
    NotifierProvider.autoDispose<WithdrawalViewModel, WithdrawalPending>(
      WithdrawalViewModel.new,
      dependencies: [accountRepositoryProvider],
    );

class WithdrawalViewModel extends Notifier<WithdrawalPending> {
  @override
  WithdrawalPending build() => WithdrawalPending.none;

  /// 대표자인 밴드를 확인한다. 이미 진행 중이거나 그 사이 화면이 닫혔으면 null.
  /// 실패하면 `AccountFailure`를 던진다.
  Future<WithdrawalCheck?> check() async {
    final check = await _run(
      WithdrawalPending.checking,
      (repository) => repository.checkWithdrawal(),
    );
    return ref.mounted ? check : null;
  }

  /// 탈퇴하고 [signOut]으로 세션을 지운다 (세션은 다른 기능이라 화면이 넘겨준다).
  /// 서버가 탈퇴를 마쳤으면 그 사이 화면이 닫혔어도 세션을 지운다.
  /// 이미 진행 중이면 아무것도 하지 않는다. 실패하면 `AccountFailure`를 던진다.
  Future<void> withdraw({required Future<void> Function() signOut}) async {
    final done = await _run(WithdrawalPending.withdrawing, (repository) async {
      await repository.withdraw();
      return true;
    });
    if (done ?? false) await signOut();
  }

  Future<T?> _run<T>(
    WithdrawalPending step,
    Future<T> Function(AccountRepository repository) operation,
  ) async {
    if (state != WithdrawalPending.none) return null;
    state = step;
    try {
      return await operation(ref.read(accountRepositoryProvider));
    } finally {
      if (ref.mounted) state = WithdrawalPending.none;
    }
  }
}
