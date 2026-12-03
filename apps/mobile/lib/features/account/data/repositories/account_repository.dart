import 'package:dio/dio.dart';

import '../../../../core/error/app_exception.dart';
import '../../models/account_failure.dart';
import '../../models/withdrawal_check.dart';
import '../dto/withdrawal_band_dto.dart';
import '../services/account_service.dart';

/// 탈퇴 전 확인과 탈퇴. 실패하면 [AccountFailure]를 던진다.
abstract interface class AccountRepository {
  /// 내가 대표자인 밴드 가운데 위임이 필요한 밴드와 함께 삭제될 밴드를 찾는다.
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
    final cancelToken = CancelToken();
    try {
      final bands = await _service.fetchMyBands(cancelToken);
      final leading = [
        for (final band in bands)
          if (band.role == WithdrawalBandRole.leader) band,
      ];
      final checked = await Future.wait([
        for (final band in leading) _withTeammates(band, cancelToken),
      ]);
      final found = checked.nonNulls;
      return WithdrawalCheck(
        blockingBands: [
          for (final band in found)
            if (band.teammateCount > 0) band,
        ],
        deletedBands: [
          for (final band in found)
            if (band.teammateCount == 0) band,
        ],
      );
    } on AppException catch (error) {
      cancelToken.cancel();
      throw AccountFailure(_reasonOf(error), error);
    } on FormatException catch (error) {
      throw AccountFailure(AccountFailureReason.unknown, error);
    }
  }

  /// 그 사이 삭제된 밴드(`BAND_004`)는 빼고 본다.
  Future<WithdrawalBand?> _withTeammates(
    WithdrawalMyBandDto band,
    CancelToken cancelToken,
  ) async {
    try {
      final members = await _service.fetchBandMembers(band.bandId, cancelToken);
      return (
        id: band.bandId,
        name: band.name,
        teammateCount: members.teammateCount,
      );
    } on ApiException catch (error) {
      if (error.code == 'BAND_004') return null;
      rethrow;
    }
  }

  // 탈퇴 API가 생기면 여기서 부른다 (docs/api/account-withdraw.md).
  @override
  Future<void> withdraw() async =>
      throw const AccountFailure(AccountFailureReason.notReady);

  static AccountFailureReason _reasonOf(AppException error) => switch (error) {
    NetworkException() => AccountFailureReason.network,
    ApiException() || UnknownApiException() => AccountFailureReason.unknown,
  };
}
