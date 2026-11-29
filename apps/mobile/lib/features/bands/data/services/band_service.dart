import 'package:dio/dio.dart';

import '../../../../core/network/api_error_mapper.dart';
import '../../../../core/network/api_response.dart';
import '../dto/band_codes_dto.dart';
import '../dto/band_create_dto.dart';
import '../dto/band_name_availability_dto.dart';

/// 밴드 만들기 API 호출 (docs/api/band-create.md). 액세스 토큰은 `AuthInterceptor`가 붙인다.
/// 오류는 `AppException`으로 바꿔 던진다.
class BandService {
  BandService(this._dio);

  final Dio _dio;

  /// 장르·포지션·연주 기간·활동 지역 선택지.
  Future<BandCodesDto> fetchCodes() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/codes',
        queryParameters: {'types': 'GENRE,POSITION,CAREER_LEVEL,REGION'},
      );
      return ApiResponse.fromJson(
        response.data!,
        (data) => BandCodesDto.fromJson(data! as Map<String, dynamic>),
      ).data;
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }

  /// 밴드 이름을 쓸 수 있는지. Dio가 query 값을 URL 인코딩한다.
  Future<BandNameAvailabilityDto> checkName(String name) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/bands/name-availability',
        queryParameters: {'name': name},
      );
      return ApiResponse.fromJson(
        response.data!,
        (data) =>
            BandNameAvailabilityDto.fromJson(data! as Map<String, dynamic>),
      ).data;
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }

  /// 밴드를 만든다. 서버가 요청한 회원을 대표자로 등록하고 방 코드를 발급한다.
  Future<BandCreateResponseDto> createBand(BandCreateRequestDto request) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/v1/bands',
        data: request.toJson(),
      );
      return ApiResponse.fromJson(
        response.data!,
        (data) => BandCreateResponseDto.fromJson(data! as Map<String, dynamic>),
      ).data;
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }
}
