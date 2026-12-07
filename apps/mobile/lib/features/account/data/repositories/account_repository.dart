import '../../../../core/error/app_exception.dart';
import '../../models/account_failure.dart';
import '../../models/withdrawal_check.dart';
import '../services/account_service.dart';

/// 탈퇴 전 확인과 탈퇴. 실패하면 [AccountFailure]를 던진다.
abstract interface class AccountRepository {
  /// 지금 탈퇴할 수 있는지, 무엇이 막는지, 함께 삭제될 밴드를 서버에 묻는다.
  Future<WithdrawalCheck> checkWithdrawal();

  /// 탈퇴한다. 성공하면 부르는 쪽이 세션을 지운다.
  Future<void> withdraw();
}

/// 결과를 보관하지 않는다. 탈퇴하기를 누를 때마다 서버에 다시 묻는다.
class RemoteAccountRepository implements AccountRepository {
  RemoteAccountRepository(this._service);

  final AccountService _service;

  @override
  Future<WithdrawalCheck> checkWithdrawal() async {
    try {
      return (await _service.fetchWithdrawalCheck()).toModel();
    } on AppException catch (error) {
      throw AccountFailure(_reasonOf(error), error);
    } on FormatException catch (error) {
      throw AccountFailure(AccountFailureReason.unknown, error);
    } on TypeError catch (error) {
      // 필드 타입이 계약과 다르다.
      throw AccountFailure(AccountFailureReason.unknown, error);
    }
  }

  // 탈퇴 API는 다음 단계에서 잇는다.
  @override
  Future<void> withdraw() async =>
      throw const AccountFailure(AccountFailureReason.notReady);

  static AccountFailureReason _reasonOf(AppException error) => switch (error) {
    NetworkException() => AccountFailureReason.network,
    ApiException() || UnknownApiException() => AccountFailureReason.unknown,
  };
}
