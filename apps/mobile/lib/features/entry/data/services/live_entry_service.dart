import 'package:dio/dio.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/network/api_error_mapper.dart';

/// 읽기는 GET, 1매를 입장시키는 명령은 POST 한 번으로 보낸다.
class LiveEntryService {
  LiveEntryService(this._dio);

  final Dio _dio;

  Future<Map<String, dynamic>> status(int concertId) =>
      _request('GET', '/api/v1/concerts/$concertId/entry/status');

  Future<Map<String, dynamic>> bookings(int concertId) =>
      _request('GET', '/api/v1/concerts/$concertId/ticket-page/bookings');

  Future<Map<String, dynamic>> scan(int concertId, String token) => _request(
    'POST',
    '/api/v1/concerts/$concertId/entry/scan',
    body: {'qrToken': token},
  );

  Future<Map<String, dynamic>> enterBooking(int concertId, int bookingId) =>
      _request('POST', '/api/v1/concerts/$concertId/entry/bookings/$bookingId');

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Object? body,
  }) async {
    try {
      final response = await _dio.request<Object?>(
        path,
        data: body,
        options: Options(method: method, followRedirects: false),
      );
      if ((response.statusCode, response.data) case (
        200,
        {
          'status': 200,
          'code': 'COMMON_000',
          'data': final Map<String, dynamic> data,
        },
      )) {
        return data;
      }
      throw const FormatException('입장 응답 형식을 확인해 주세요.');
    } on DioException catch (e) {
      // 서버 message에는 입력값이 들어갈 수 있다. 오류 코드만 보관한다.
      final problem = mapDioException(e);
      if (problem is ApiException) {
        throw ApiException(statusCode: problem.statusCode, code: problem.code);
      }
      throw problem;
    }
  }
}
