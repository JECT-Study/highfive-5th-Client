import 'package:dio/dio.dart';

import '../../../../core/network/api_error_mapper.dart';
import '../dto/notification_dto.dart';

/// 알림 서버 호출. 인증 토큰은 공용 Dio의 AuthInterceptor가 붙인다.
class NotificationService {
  NotificationService(this._dio);

  final Dio _dio;

  /// 내 알림 [page]번째 페이지(1부터), 최신순. 분류 필터는 서버에 없다.
  Future<NotificationPageDto> fetchNotifications({
    required int page,
    required int size,
  }) async {
    final data = await _get(
      '/api/v1/notifications',
      query: {'page': page, 'size': size},
    );
    return NotificationPageDto.fromJson(data);
  }

  /// 안 읽은 알림 수 (홈 종 점).
  Future<int> fetchUnreadCount() async {
    final data = await _get('/api/v1/notifications/unread-count');
    if (data case {'unreadCount': final int count}) return count;
    throw const FormatException('안 읽은 알림 수 응답 형식이 올바르지 않습니다.');
  }

  /// 알림 하나를 읽음으로. 이미 읽었어도 성공한다. 성공 본문은 쓰지 않는다.
  Future<void> markRead(int notificationId) => _send(
    () => _dio.patch<Object?>('/api/v1/notifications/$notificationId/read'),
  );

  /// 안 읽은 내 알림을 모두 읽음으로. 없어도 성공한다.
  Future<void> markAllRead() =>
      _send(() => _dio.patch<Object?>('/api/v1/notifications/read-all'));

  Future<Map<String, dynamic>> _get(
    String path, {
    Map<String, Object?>? query,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        path,
        queryParameters: query,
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
      throw FormatException('알림 응답 형식이 올바르지 않습니다: $path');
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }

  /// 2xx면 성공으로 본다.
  Future<void> _send(Future<Object?> Function() request) async {
    try {
      await request();
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }
}
