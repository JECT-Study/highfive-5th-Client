import 'package:dio/dio.dart';

import '../../../../core/network/api_error_mapper.dart';

/// 일정 기능의 서버 호출. 일정 API가 아직 없어 등록한 사람 이름만 읽는다 (docs/api/concert-schedule.md).
/// 인증 토큰은 공용 Dio의 AuthInterceptor가 붙인다.
class ScheduleService {
  ScheduleService(this._dio);

  final Dio _dio;

  /// 내 닉네임 (`GET /api/v1/users/me`). 프로필을 만들기 전이면 null.
  Future<String?> fetchMyNickname() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/api/v1/users/me');
      if ((response.statusCode, response.data) case (
        200,
        {
          'status': 200,
          'code': 'COMMON_000',
          'data': final Map<String, dynamic> data,
        },
      )) {
        return switch (data['nickname']) {
          final String nickname when nickname.trim().isNotEmpty => nickname,
          _ => null,
        };
      }
      throw const FormatException('내 정보 응답 형식이 올바르지 않습니다.');
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }
}
