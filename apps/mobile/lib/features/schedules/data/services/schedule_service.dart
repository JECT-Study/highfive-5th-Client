import 'package:dio/dio.dart';

import '../../../../core/network/api_error_mapper.dart';
import '../../../../core/network/api_response.dart';
import '../dto/schedule_dto.dart';

/// 공연 일정 API 호출 (docs/api/concert-schedule.md). 액세스 토큰은 공용 Dio의 `AuthInterceptor`가 붙인다.
/// 오류는 `AppException`으로 바꿔 던진다.
class ScheduleService {
  ScheduleService(this._dio);

  final Dio _dio;

  /// 그 달의 내가 볼 수 있는 일정 전부 (`scope=ALL`). [yearMonth]는 `2026-12`.
  Future<ScheduleMonthResponseDto> fetchMonth(
    int concertId,
    String yearMonth,
  ) => _call(
    () => _dio.get<Map<String, dynamic>>(
      '/api/v1/concerts/$concertId/schedules',
      queryParameters: {'yearMonth': yearMonth, 'scope': 'ALL'},
    ),
    (data) => ScheduleMonthResponseDto.fromJson(data! as Map<String, dynamic>),
  );

  Future<ScheduleResponseDto> fetch(int scheduleId) => _call(
    () => _dio.get<Map<String, dynamic>>('/api/v1/schedules/$scheduleId'),
    (data) => ScheduleResponseDto.fromJson(data! as Map<String, dynamic>),
  );

  /// 새 일정 ID를 돌려준다.
  Future<int> create(int concertId, ScheduleWriteRequestDto request) => _call(
    () => _dio.post<Map<String, dynamic>>(
      '/api/v1/concerts/$concertId/schedules',
      data: request.toJson(),
    ),
    (data) =>
        ScheduleCreateResponseDto.fromJson(data! as Map<String, dynamic>)
            .scheduleId,
  );

  Future<void> update(int scheduleId, ScheduleWriteRequestDto request) => _call(
    () => _dio.put<Map<String, dynamic>>(
      '/api/v1/schedules/$scheduleId',
      data: request.toJson(),
    ),
    (_) {},
  );

  Future<void> delete(int scheduleId) => _call(
    () => _dio.delete<Map<String, dynamic>>('/api/v1/schedules/$scheduleId'),
    (_) {},
  );

  Future<T> _call<T>(
    Future<Response<Map<String, dynamic>>> Function() send,
    T Function(Object? data) fromData,
  ) async {
    try {
      final response = await send();
      return ApiResponse.fromJson(response.data!, fromData).data;
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }
}
