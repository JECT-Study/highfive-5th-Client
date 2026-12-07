import 'package:dio/dio.dart';

import '../../../../core/network/api_error_mapper.dart';

class LiveTicketPageService {
  LiveTicketPageService(this._dio);

  final Dio _dio;

  Future<Map<String, dynamic>> fetch(int concertId) async {
    try {
      final response = await _dio.get<Object?>(
        '/api/v1/concerts/$concertId/ticket-page',
        options: Options(followRedirects: false),
      );
      return _data(response, 200);
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }

  Future<void> create(int concertId, Map<String, Object?> body) async {
    try {
      final response = await _dio.post<Object?>(
        '/api/v1/concerts/$concertId/ticket-page',
        data: body,
        options: Options(followRedirects: false),
      );
      final created = response.statusCode == 201;
      final data = _data(response, created ? 201 : 200);
      if (data
          case {
            'ticketPageId': final int id,
            'slug': final String slug,
            'created': final bool fresh,
          }
          when id > 0 && slug.trim().isNotEmpty && fresh == created) {
        return;
      }
      throw const FormatException('생성된 티켓 페이지를 확인할 수 없습니다.');
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }

  Map<String, dynamic> _data(Response<Object?> response, int status) {
    if (response.data
        case {
          'code': 'COMMON_000',
          'status': final int bodyStatus,
          'data': final Map<String, dynamic> data,
        }
        when response.statusCode == status && bodyStatus == status) {
      return data;
    }
    throw const FormatException('티켓 응답 형식이 올바르지 않습니다.');
  }
}
