import 'package:dio/dio.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/network/api_error_mapper.dart';
import '../../../../core/network/api_log_interceptor.dart';
import '../dto/concert_detail_dto.dart';

class ConcertDetailService {
  ConcertDetailService(this._dio);

  final Dio _dio;

  Future<ConcertDetailDto> fetchDetail(int concertId) async {
    try {
      final response = await _dio.get<Object?>(
        '/api/v1/concerts/$concertId',
        options: Options(
          followRedirects: false,
          extra: {ApiLogInterceptor.omitBody: true},
        ),
      );
      if ((response.statusCode, response.data) case (
        200,
        {
          'status': 200,
          'code': 'COMMON_000',
          'data': final Map<String, dynamic> data,
        },
      )) {
        final dto = ConcertDetailDto.fromJson(data);
        if (dto.concertId == concertId) return dto;
      }
      throw const FormatException('요청한 공연의 상세 응답이 아닙니다.');
    } on DioException catch (error) {
      throw mapDioException(error);
    } on TypeError catch (error) {
      throw UnknownApiException(error);
    } on FormatException catch (error) {
      throw UnknownApiException(error);
    }
  }
}
