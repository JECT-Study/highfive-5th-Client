import '../../../../core/error/app_exception.dart';
import '../../models/band_draft.dart';
import '../../models/band_failure.dart';
import '../../models/band_preview.dart';
import '../../models/joined_band.dart';
import '../dto/band_join_dto.dart';
import '../services/band_service.dart';
import 'band_option_labels.dart';
import 'band_repository.dart';

/// 방 코드로 밴드를 확인하고 합류한다. 서버 오류는 [BandFailure]로 바꿔 던진다 (docs/api/band-join.md).
///
/// 확인한 밴드의 장르·연주 기간은 [BandRepository.fetchOptions]의 선택지(앱 실행 중 한 번 받음)로
/// 표시 이름을 붙인다.
class BandJoinRepository {
  BandJoinRepository(this._service, this._bands);

  final BandService _service;
  final BandRepository _bands;

  /// 합류하기 전에 방 코드의 밴드를 찾는다. 서버는 조회만 하고 합류시키지 않는다.
  /// 없는 코드·이미 합류한 밴드도 여기서 알 수 있다. [inviteCode]는 영문 대문자+숫자 4자리로 맞춰서 넘긴다.
  Future<BandPreview> preview(String inviteCode) async {
    final BandPreviewResponseDto dto;
    try {
      dto = await _service.preview(inviteCode);
    } on AppException catch (error) {
      throw BandFailure(_reasonOf(error), error);
    }
    final options = await _bands.fetchOptions();
    final leader = dto.leaderNickname?.trim() ?? '';
    return (
      id: dto.bandId,
      name: dto.name,
      profileImageUrl: dto.profileImageUrl,
      leaderNickname: leader.isEmpty ? null : leader,
      genres: bandOptionLabels(
        dto.genreCodes,
        options.genres,
        BandDraft.genreCustomCode,
        dto.genreCustomName,
      ),
      careerLevel: bandCareerLevelLabel(dto.careerLevel, options.careerLevels),
      introduction: dto.introduction.trim(),
    );
  }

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
  /// 회원이 없을 때 확인은 `AUTH_004`, 합류는 `USER_005`를 준다.
  static BandFailureReason _reasonOf(AppException error) => switch (error) {
    NetworkException() => BandFailureReason.network,
    ApiException(code: 'BAND_002') => BandFailureReason.inviteNotFound,
    ApiException(code: 'BAND_003') => BandFailureReason.alreadyMember,
    ApiException(code: 'COMMON_004') => BandFailureReason.invalidInput,
    ApiException(code: 'USER_005' || 'AUTH_004') =>
      BandFailureReason.userNotFound,
    ApiException() || UnknownApiException() => BandFailureReason.unknown,
  };
}
