import '../../../../core/error/app_exception.dart';
import '../../models/band_draft.dart';
import '../../models/band_failure.dart';
import '../../models/band_options.dart';
import '../../models/created_band.dart';
import '../dto/band_create_dto.dart';
import '../services/band_service.dart';

/// 밴드 선택지를 조회하고 밴드를 만든다. 서버 오류는 [BandFailure]로 바꿔 던진다.
class BandRepository {
  BandRepository(this._service);

  final BandService _service;

  /// 선택지는 서버 ENUM이라 거의 바뀌지 않는다. 앱 실행 중 한 번 받아 둔다.
  BandOptions? _options;

  /// 장르·포지션·연주 기간·지역 선택지. 받은 적이 있으면 서버에 다시 묻지 않는다.
  Future<BandOptions> fetchOptions() async {
    if (_options case final options?) return options;
    try {
      return _options = (await _service.fetchCodes()).toModel();
    } on AppException catch (error) {
      throw BandFailure(_reasonOf(error), error);
    }
  }

  /// 선택한 시·도의 시·군·구를 서버가 내려준 순서대로 돌려준다.
  Future<List<BandOption>> fetchDistricts(String regionCode) async {
    try {
      final response = await _service.fetchDistricts(regionCode);
      return [for (final district in response.districts) district.toModel()];
    } on AppException catch (error) {
      throw BandFailure(_reasonOf(error), error);
    }
  }

  /// 대표자 배정·방 코드 발급은 서버가 한다.
  Future<CreatedBand> createBand(BandDraft draft) async {
    final introduction = draft.introduction?.trim();
    final request = BandCreateRequestDto(
      name: draft.name.trim(),
      genreCodes: draft.genreCodes,
      genreCustomName: _customName(
        draft.genreCodes,
        BandDraft.genreCustomCode,
        draft.genreCustomName,
      ),
      positionCodes: draft.positionCodes,
      positionCustomName: _customName(
        draft.positionCodes,
        BandDraft.positionCustomCode,
        draft.positionCustomName,
      ),
      careerLevel: draft.careerLevel,
      // 생성 시 가입된 팀원은 대표자 본인 한 명이다.
      memberCount: 1,
      regionCode: draft.regionCode,
      districtCodes: draft.districtCodes,
      introduction: (introduction?.isEmpty ?? true) ? null : introduction,
      profileImageUrl: draft.profileImageUrl,
    );
    try {
      return (await _service.createBand(request)).toModel();
    } on AppException catch (error) {
      throw BandFailure(_reasonOf(error), error);
    }
  }

  /// 직접입력 코드를 골랐을 때만 앞뒤 공백을 뺀 값을 보낸다. 안 골랐으면 null
  /// (입력칸에 남은 값을 보내면 서버가 `COMMON_004`로 막는다).
  static String? _customName(
    List<String> codes,
    String customCode,
    String? name,
  ) => codes.contains(customCode) ? name?.trim() : null;

  /// 서버 오류 코드 → 실패 이유 (docs/api/band-create.md "에러").
  static BandFailureReason _reasonOf(AppException error) => switch (error) {
    NetworkException() => BandFailureReason.network,
    ApiException(code: 'COMMON_004') => BandFailureReason.invalidInput,
    ApiException(code: 'USER_005') => BandFailureReason.userNotFound,
    ApiException() || UnknownApiException() => BandFailureReason.unknown,
  };
}
