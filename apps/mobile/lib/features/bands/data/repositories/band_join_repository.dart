import '../../../../core/error/app_exception.dart';
import '../../models/band_failure.dart';
import '../../models/joined_band.dart';
import '../dto/band_join_dto.dart';
import '../services/band_service.dart';

/// 방 코드로 밴드에 합류한다. 서버 오류는 [BandFailure]로 바꿔 던진다 (docs/api/band-join.md).
///
/// 서버에 코드로 밴드를 찾는 API가 없어 합류 전에 밴드를 미리 보여 주지 않는다.
class BandJoinRepository {
  BandJoinRepository(this._service);

  final BandService _service;

  /// 팀원으로 등록한다. [inviteCode]는 영문 대문자+숫자 4자리로 맞춰서 넘긴다.
  Future<JoinedBand> join(String inviteCode) async {
    try {
      final response = await _service.join(
        BandJoinRequestDto(inviteCode: inviteCode),
      );
      return response.toModel();
    } on AppException catch (error) {
      throw BandFailure(_reasonOf(error), error);
    }
  }

  /// 서버 오류 코드 → 실패 이유 (docs/api/band-join.md "에러").
  static BandFailureReason _reasonOf(AppException error) => switch (error) {
    NetworkException() => BandFailureReason.network,
    ApiException(code: 'BAND_002') => BandFailureReason.inviteNotFound,
    ApiException(code: 'BAND_003') => BandFailureReason.alreadyMember,
    ApiException(code: 'COMMON_004') => BandFailureReason.invalidInput,
    ApiException(code: 'USER_005') => BandFailureReason.userNotFound,
    ApiException() || UnknownApiException() => BandFailureReason.unknown,
  };
}
