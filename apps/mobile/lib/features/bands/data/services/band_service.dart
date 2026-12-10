import 'package:dio/dio.dart';

import '../../../../core/network/api_error_mapper.dart';
import '../../../../core/network/api_response.dart';
import '../dto/band_codes_dto.dart';
import '../dto/band_create_dto.dart';
import '../dto/band_join_dto.dart';

/// 밴드 만들기·코드로 밴드 확인·합류 API 호출 (docs/api/band-create.md, docs/api/band-join.md). 액세스 토큰은 `AuthInterceptor`가 붙인다.
/// 오류는 `AppException`으로 바꿔 던진다.
class BandService {
  BandService(this._dio);

  final Dio _dio;

  /// 장르·포지션·연주 기간·활동 지역 선택지.
  Future<BandCodesDto> fetchCodes() => _fetchCodes({
    'types': 'GENRE,POSITION,CAREER_LEVEL,REGION',
  }, BandCodesDto.fromJson);

  Future<BandDistrictsDto> fetchDistricts(String regionCode) => _fetchCodes({
    'types': 'DISTRICT',
    'region': regionCode,
  }, BandDistrictsDto.fromJson);

  Future<T> _fetchCodes<T>(
    Map<String, String> query,
    T Function(Map<String, dynamic>) fromJson,
  ) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/codes',
        queryParameters: query,
      );
      return ApiResponse.fromJson(
        response.data!,
        (data) => fromJson(data! as Map<String, dynamic>),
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

  /// 방 코드로 합류하기 전에 밴드를 확인한다. 조회만 하고 합류시키지는 않는다.
  Future<BandPreviewResponseDto> preview(String inviteCode) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/bands/preview',
        queryParameters: {'inviteCode': inviteCode},
      );
      return ApiResponse.fromJson(
        response.data!,
        (data) =>
            BandPreviewResponseDto.fromJson(data! as Map<String, dynamic>),
      ).data;
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }

  /// 방 코드로 팀원이 된다 (승인 없음). 서버가 내 정보의 `nextStep`을 `HOME`으로 바꾼다.
  Future<BandJoinResponseDto> join(BandJoinRequestDto request) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/v1/bands/join',
        data: request.toJson(),
      );
      return ApiResponse.fromJson(
        response.data!,
        (data) => BandJoinResponseDto.fromJson(data! as Map<String, dynamic>),
      ).data;
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }
}
