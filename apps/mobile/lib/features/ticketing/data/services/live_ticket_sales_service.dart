import 'package:dio/dio.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/network/api_error_mapper.dart';

/// 티켓 판매·계좌 주인 API. 본문에는 계좌와 연락처가 포함될 수 있다.
class LiveTicketSalesService {
  LiveTicketSalesService(this._dio);

  final Dio _dio;

  Future<void> pause(int concertId) =>
      _request(concertId, 'pause', method: 'POST');

  Future<void> resume(int concertId) =>
      _request(concertId, 'resume', method: 'POST');

  Future<void> close(int concertId) =>
      _request(concertId, 'close', method: 'POST');

  Future<void> recreate(int concertId, Map<String, Object?> request) async {
    final data = await _request(
      concertId,
      'recreate',
      method: 'POST',
      body: request,
      status: 201,
    );
    if (data
        case {
          'ticketPageId': final int id,
          'slug': final String slug,
          'created': true,
        }
        when id > 0 && slug.trim().isNotEmpty) {
      return;
    }
    throw const UnknownApiException('재생성 응답을 확인할 수 없어요.');
  }

  Future<Map<String, dynamic>> candidates(int concertId) =>
      _request(concertId, 'account-owner/candidates', method: 'GET');

  Future<void> changeOwner(int concertId, int userId) async {
    if (userId <= 0) throw ArgumentError.value(userId, 'userId');
    final data = await _request(
      concertId,
      'account-owner',
      method: 'PUT',
      body: {'userId': userId},
    );
    if (data['userId'] != userId || data['userId'] is! int) {
      throw const UnknownApiException('계좌 주인 변경 응답을 확인할 수 없어요.');
    }
  }

  Future<Map<String, dynamic>> _request(
    int concertId,
    String suffix, {
    required String method,
    Map<String, Object?>? body,
    int status = 200,
  }) async {
    if (concertId <= 0) throw ArgumentError.value(concertId, 'concertId');
    try {
      final response = await _dio.request<Object?>(
        '/api/v1/concerts/$concertId/ticket-page/$suffix',
        data: body,
        options: Options(method: method, followRedirects: false),
      );
      if ((response.statusCode, response.data)
          case (
            final int httpStatus,
            {
              'status': final int envelopeStatus,
              'code': 'COMMON_000',
              'data': final Map<String, dynamic> data,
            },
          )
          when httpStatus == status && envelopeStatus == status) {
        return data;
      }
      throw const UnknownApiException('티켓 관리 응답을 확인할 수 없어요.');
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }
}
