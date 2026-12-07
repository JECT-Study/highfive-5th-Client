import 'package:dio/dio.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/network/api_error_mapper.dart';
import '../dto/my_concerts_page_dto.dart';

class MyConcertsService {
  MyConcertsService(this._dio);

  final Dio _dio;

  Future<MyConcertsPageDto> fetchPage({
    required String type,
    required int page,
  }) async {
    try {
      final response = await _dio.get<Object?>(
        '/api/v1/users/me/concerts',
        queryParameters: {'type': type, 'page': page, 'size': 10},
        options: Options(followRedirects: false),
      );
      if ((response.statusCode, response.data)
          case (
            200,
            {
              'status': 200,
              'code': 'COMMON_000',
              'data': final Map<String, dynamic> data,
            },
          )
          when data['page'] == page) {
        return MyConcertsPageDto.fromJson(data);
      }
      throw const FormatException('요청한 내 공연 목록의 응답이 아닙니다.');
    } on DioException catch (error) {
      throw mapDioException(error);
    } on TypeError catch (error) {
      throw UnknownApiException(error);
    } on FormatException catch (error) {
      throw UnknownApiException(error);
    }
  }
}
