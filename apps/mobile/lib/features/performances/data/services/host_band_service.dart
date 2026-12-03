import 'package:dio/dio.dart';

import '../../../../core/network/api_error_mapper.dart';
import '../dto/my_band_summary_dto.dart';

/// 인증 토큰은 공용 Dio의 AuthInterceptor가 붙인다.
class HostBandService {
  HostBandService(this._dio);

  final Dio _dio;

  Future<List<MyBandSummaryDto>> fetchMyBands(CancelToken cancelToken) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/users/me/bands',
        cancelToken: cancelToken,
      );
      if ((response.statusCode, response.data) case (
        200,
        {
          'status': 200,
          'code': 'COMMON_000',
          'data': {'bands': final List<dynamic> rows},
        },
      )) {
        return rows
            .cast<Map<String, dynamic>>()
            .map(MyBandSummaryDto.fromJson)
            .toList();
      }
      throw const FormatException('내 밴드 목록 응답 형식이 올바르지 않습니다.');
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }
}
