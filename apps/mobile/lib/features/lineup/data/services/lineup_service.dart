import 'package:dio/dio.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/network/api_error_mapper.dart';
import '../../../../core/network/api_response.dart';
import '../dto/lineup_dto.dart';

/// 공개된 라인업 조회와 순서 변경·셋리스트에 관한 서버 계약.
class LineupService {
  LineupService(this._dio);

  final Dio _dio;

  Future<LineupDto> getLineup(int concertId) async {
    try {
      final response = await _dio.get<Object?>(
        '/api/v1/concerts/$concertId/lineup',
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
        return LineupDto.fromJson(data);
      }
      throw const FormatException('공연 라인업 응답이 올바르지 않습니다.');
    } on DioException catch (error) {
      throw mapDioException(error);
    } on TypeError catch (error) {
      throw UnknownApiException(error);
    } on FormatException catch (error) {
      throw UnknownApiException(error);
    }
  }

  Future<void> saveLineup(int concertId, List<int> bandIds) async {
    try {
      final response = await _dio.put<Object?>(
        '/api/v1/concerts/$concertId/lineup',
        data: {'bandIds': bandIds},
        options: Options(followRedirects: false),
      );
      if ((response.statusCode, response.data) case (
        200,
        {'status': 200, 'code': 'COMMON_000', 'data': Map<String, dynamic>()},
      )) {
        return;
      }
      throw const UnknownApiException(
        FormatException('라인업 순서 저장 응답이 계약과 다릅니다.'),
      );
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }

  Future<BandSetlistDto> getSetlist(int concertId, int bandId) async {
    try {
      final response = await _dio.get<Object?>(
        '/api/v1/concerts/$concertId/teams/$bandId/setlist',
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
        final setlist = BandSetlistDto.fromJson(data);
        if (setlist.band.bandId == bandId) return setlist;
      }
      throw const FormatException('셋리스트 응답이 계약과 다릅니다.');
    } on DioException catch (error) {
      throw mapDioException(error);
    } on TypeError catch (error) {
      throw UnknownApiException(error);
    } on FormatException catch (error) {
      throw UnknownApiException(error);
    }
  }

  Future<void> saveSetlist(
    int concertId,
    int bandId,
    Map<String, Object?> request,
  ) async {
    try {
      final response = await _dio.put<Object?>(
        '/api/v1/concerts/$concertId/teams/$bandId/setlist',
        data: request,
        options: Options(followRedirects: false),
      );
      if ((response.statusCode, response.data) case (
        200,
        {'status': 200, 'code': 'COMMON_000', 'data': Map<String, dynamic>()},
      )) {
        return;
      }
      throw const UnknownApiException(FormatException('셋리스트 저장 응답이 계약과 다릅니다.'));
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }

  Future<SongSearchDto> searchSongs(String keyword) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/songs',
        queryParameters: {'keyword': keyword},
      );
      return ApiResponse.fromJson(
        response.data!,
        (data) => SongSearchDto.fromJson(data! as Map<String, dynamic>),
      ).data;
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }
}
