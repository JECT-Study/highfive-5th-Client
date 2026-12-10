import 'package:dio/dio.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/network/api_error_mapper.dart';

class ConcertManagementService {
  ConcertManagementService(this._dio);

  final Dio _dio;

  Future<void> deleteConcert(int concertId) =>
      _delete('/api/v1/concerts/$concertId');

  Future<void> removeBand(int concertId, int bandId) =>
      _delete('/api/v1/concerts/$concertId/teams/$bandId');

  Future<void> _delete(String path) async {
    try {
      final response = await _dio.delete<Object?>(
        path,
        options: Options(followRedirects: false),
      );
      if ((response.statusCode, response.data) case (
        200,
        {'status': 200, 'code': 'COMMON_000', 'data': Map<String, dynamic>()},
      )) {
        return;
      }
      throw const UnknownApiException(FormatException('공연 관리 응답이 계약과 다릅니다.'));
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }
}
