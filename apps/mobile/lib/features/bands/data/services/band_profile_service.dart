import 'package:dio/dio.dart';

import '../../../../core/network/api_error_mapper.dart';
import '../../../../core/network/api_response.dart';
import '../dto/band_codes_dto.dart';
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
      return _profileOf(response.data!);
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }

  /// 프로필을 [request]로 통째로 바꾼다. 응답은 바뀐 밴드 프로필이다.
  /// 없는 밴드 `BAND_004`(404), 팀원이 아님 `AUTH_005`(403), 형식 오류 `COMMON_004`.
  Future<BandProfileDto> updateProfile(
    int bandId,
    BandUpdateRequestDto request,
  ) async {
    try {
      final response = await _dio.put<Map<String, dynamic>>(
        '/api/v1/bands/$bandId',
        data: request.toJson(),
      );
      return _profileOf(response.data!);
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }

  /// 밴드가 주최·참여 중인 끝나지 않은 공연. 없으면 빈 목록, 없는 밴드는 `BAND_004`(404)다.
  Future<BandConcertListDto> fetchConcerts(int bandId) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/bands/$bandId/concerts',
      );
      return ApiResponse.fromJson(
        response.data!,
        (data) => BandConcertListDto.fromJson(data! as Map<String, dynamic>),
      ).data;
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }

  /// 대표자를 팀원 [userId]에게 넘긴다. 응답은 바뀐 밴드 프로필이다.
  Future<BandProfileDto> delegateLeader(int bandId, int userId) async {
    try {
      final response = await _dio.put<Map<String, dynamic>>(
        '/api/v1/bands/$bandId/leader',
        data: {'userId': userId},
      );
      return _profileOf(response.data!);
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }

  /// 팀원 [userId]를 밴드에서 내보낸다. 응답은 바뀐 밴드 프로필이다.
  Future<BandProfileDto> removeMember(int bandId, int userId) async {
    try {
      final response = await _dio.delete<Map<String, dynamic>>(
        '/api/v1/bands/$bandId/members/$userId',
      );
      return _profileOf(response.data!);
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }

  static BandProfileDto _profileOf(Map<String, dynamic> body) =>
      ApiResponse.fromJson(
        body,
        (data) => BandProfileDto.fromJson(data! as Map<String, dynamic>),
      ).data;

  /// [regionCode] 시·도의 시·군·구 이름. 맨 앞은 `OO 전체`(`ALL`)다.
  Future<List<BandCodeDto>> fetchDistricts(String regionCode) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/codes',
        queryParameters: {'types': 'DISTRICT', 'region': regionCode},
      );
      return ApiResponse.fromJson(
        response.data!,
        (data) => [
          for (final code
              in (data! as Map<String, dynamic>)['DISTRICT'] as List<dynamic>)
            BandCodeDto.fromJson(code as Map<String, dynamic>),
        ],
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
