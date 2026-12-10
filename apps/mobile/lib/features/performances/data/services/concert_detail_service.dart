import 'package:dio/dio.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/network/api_error_mapper.dart';
import '../dto/concert_detail_dto.dart';
import '../dto/concert_participants_dto.dart';

class ConcertDetailService {
  ConcertDetailService(this._dio);

  final Dio _dio;

  Future<ConcertDetailDto> fetchDetail(int concertId) async {
    final data = await _get(
      '/api/v1/concerts/$concertId',
      ConcertDetailDto.fromJson,
    );
    if (data.concertId == concertId) return data;
    throw const UnknownApiException(FormatException('요청한 공연의 상세 응답이 아닙니다.'));
  }

  Future<ConcertParticipantsDto> fetchParticipants(int concertId) => _get(
    '/api/v1/concerts/$concertId/lineup',
    ConcertParticipantsDto.fromJson,
  );

  Future<T> _get<T>(
    String path,
    T Function(Map<String, dynamic>) decode,
  ) async {
    try {
      final response = await _dio.get<Object?>(
        path,
        options: Options(followRedirects: false),
      );
      if ((response.statusCode, response.data) case (
        200,
        {
          'status': 200,
          'code': 'COMMON_000',
          'data': final Map<String, dynamic> data,
        },
      )) {
        return decode(data);
      }
      throw const FormatException('공연 조회 응답 형식이 올바르지 않습니다.');
    } on DioException catch (error) {
      throw mapDioException(error);
    } on TypeError catch (error) {
      throw UnknownApiException(error);
    } on FormatException catch (error) {
      throw UnknownApiException(error);
    }
  }
}
