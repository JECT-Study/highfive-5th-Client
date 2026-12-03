import 'package:dio/dio.dart';

import '../../../../core/network/api_error_mapper.dart';
import '../../../../core/network/api_response.dart';
import '../dto/band_profile_dto.dart';

/// 밴드 프로필 조회 API 호출 (docs/api/band-profile.md). 액세스 토큰은 `AuthInterceptor`가 붙인다.
/// 오류는 `AppException`으로 바꿔 던진다.
class BandProfileService {
  BandProfileService(this._dio);

  final Dio _dio;

  /// 밴드 프로필. 없는 밴드·삭제된 밴드는 `BAND_004`(404)다.
  Future<BandProfileDto> fetchProfile(int bandId) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/bands/$bandId',
      );
      return ApiResponse.fromJson(
        response.data!,
        (data) => BandProfileDto.fromJson(data! as Map<String, dynamic>),
      ).data;
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }

  /// 현재 계정이 속한 밴드 (합류한 순서). 없으면 빈 목록이다.
  Future<MyBandListDto> fetchMyBands() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/users/me/bands',
      );
      return ApiResponse.fromJson(
        response.data!,
        (data) => MyBandListDto.fromJson(data! as Map<String, dynamic>),
      ).data;
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }
}
