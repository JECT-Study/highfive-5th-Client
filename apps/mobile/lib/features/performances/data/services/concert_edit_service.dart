import 'package:dio/dio.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/network/api_error_mapper.dart';
import '../../../../core/network/api_log_interceptor.dart';
import '../dto/concert_update_error_dto.dart';
import '../dto/concert_update_request_dto.dart';

/// 공연 기본 정보 전체 교체. 인증·토큰 갱신은 앱 공용 Dio가 담당한다.
class ConcertEditService {
  ConcertEditService(this._dio);

  final Dio _dio;

  /// 공연 정보를 통째로 바꾼다. 성공 응답의 `data`는 비어 있다(`{}`).
  /// 실패는 [ConcertUpdateErrorDto]로 던진다.
  Future<void> update(int concertId, ConcertUpdateRequestDto request) async {
    try {
      final response = await _dio.put<Object?>(
        '/api/v1/concerts/$concertId',
        data: request.toJson(),
        options: Options(
          followRedirects: false,
          extra: {ApiLogInterceptor.omitBody: true},
        ),
      );
      if ((response.statusCode, response.data) case (
        200,
        {'status': 200, 'code': 'COMMON_000', 'data': Map<String, dynamic>()},
      )) {
        return;
      }
      // 쓰기가 이미 반영됐을 수 있다. 성공으로 닫거나 PUT을 재전송하지 않는다.
      throw const ConcertUpdateErrorDto(
        UnknownApiException(FormatException('공연 수정 응답이 계약과 다릅니다.')),
      );
    } on DioException catch (error) {
      final body = error.response?.data;
      throw ConcertUpdateErrorDto(
        mapDioException(error),
        connectionTimedOut: error.type == DioExceptionType.connectionTimeout,
        fieldErrors: ConcertUpdateErrorDto.fieldErrorsOf(body),
      );
    }
  }
}
