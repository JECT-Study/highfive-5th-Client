import 'package:dio/dio.dart';

import '../../../../core/network/api_error_mapper.dart';
import '../dto/notification_dto.dart';
import '../dto/notification_settings_dto.dart';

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

  /// 푸시 알림 설정 4개.
  Future<NotificationSettingsDto> fetchSettings() async =>
      NotificationSettingsDto.fromJson(
        await _get('/api/v1/users/me/notification-settings'),
      );

  /// 푸시 알림 설정 4개를 한 번에 저장하고 저장된 값을 돌려받는다.
  Future<NotificationSettingsDto> saveSettings(
    NotificationSettingsDto settings,
  ) async {
    try {
      final response = await _dio.put<Map<String, dynamic>>(
        '/api/v1/users/me/notification-settings',
        data: settings.toJson(),
      );
      return NotificationSettingsDto.fromJson(_dataOf(response, 'settings'));
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }

  /// 이 기기의 FCM 토큰을 내 계정에 등록한다. 같은 값이면 결과가 같다.
  /// 회원당 기기 1대라 다른 기기에 등록돼 있던 토큰은 서버가 지운다.
  Future<void> registerDeviceToken({
    required String token,
    required String platform,
  }) => _send(
    () => _dio.put<Object?>(
      '/api/v1/device-tokens',
      data: {'token': token, 'platform': platform},
    ),
  );

  /// 내 기기 토큰을 지운다. 없어도 성공한다.
  Future<void> deleteDeviceToken() =>
      _send(() => _dio.delete<Object?>('/api/v1/device-tokens'));

  Future<Map<String, dynamic>> _get(
    String path, {
    Map<String, Object?>? query,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        path,
        queryParameters: query,
      );
      return _dataOf(response, path);
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }

  static Map<String, dynamic> _dataOf(
    Response<Map<String, dynamic>> response,
    String name,
  ) {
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
    throw FormatException('알림 응답 형식이 올바르지 않습니다: $name');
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
