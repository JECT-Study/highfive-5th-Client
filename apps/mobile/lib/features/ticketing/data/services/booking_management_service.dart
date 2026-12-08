import 'package:dio/dio.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/network/api_error_mapper.dart';

class BookingManagementService {
  BookingManagementService(this._dio);

  final Dio _dio;
  static final _errorCode = RegExp(r'^[A-Z]+_[0-9]{3}$');

  Future<Map<String, dynamic>> list(int concertId, {String? status}) =>
      _request(concertId, query: {'status': ?status});

  Future<Map<String, dynamic>> summary(int concertId) =>
      _request(concertId, suffix: '/summary');

  Future<Map<String, dynamic>> phone(int concertId, int bookingId) =>
      _request(concertId, suffix: '/$bookingId/phone');

  Future<Map<String, dynamic>> confirm(int concertId, List<int> bookingIds) =>
      _request(
        concertId,
        suffix: '/confirm',
        method: 'POST',
        body: {'bookingIds': bookingIds},
      );

  Future<Map<String, dynamic>> revertPayment(int concertId, int bookingId) =>
      _request(concertId, suffix: '/$bookingId/revert-payment', method: 'POST');

  Future<Map<String, dynamic>> completeCancellation(
    int concertId,
    int bookingId,
  ) => _request(concertId, suffix: '/$bookingId/cancel-done', method: 'POST');

  Future<Map<String, dynamic>> _request(
    int concertId, {
    String suffix = '',
    String method = 'GET',
    Map<String, Object?>? query,
    Map<String, Object?>? body,
  }) async {
    try {
      final response = await _dio.request<Object?>(
        '/api/v1/concerts/$concertId/ticket-page/bookings$suffix',
        data: body,
        queryParameters: query,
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
      throw const FormatException('관객 관리 응답을 읽을 수 없습니다.');
    } on DioException catch (error) {
      final exception = mapDioException(error);
      // 검증 메시지가 입력값을 되풀이해도 오류와 로그에 관객 정보가 남지 않는다.
      if (exception case ApiException(:final statusCode, :final code)) {
        throw ApiException(
          statusCode: statusCode,
          code: code != null && _errorCode.hasMatch(code) ? code : null,
        );
      }
      throw exception;
    }
  }
}
