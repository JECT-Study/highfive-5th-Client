import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/notifications/data/services/notification_service.dart';

/// 네트워크 대신 쓰는 어댑터. 받은 요청을 기록하고 정해진 응답을 돌려준다.
class _Adapter implements HttpClientAdapter {
  _Adapter(this.statusCode, this.body);

  final int statusCode;
  final Object? body;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, Object?> _ok(Object? data) => {
  'status': 200,
  'code': 'COMMON_000',
  'message': '성공',
  'data': data,
};

(NotificationService, _Adapter) _service(int statusCode, Object? body) {
  final adapter = _Adapter(statusCode, body);
  final dio = Dio(BaseOptions(baseUrl: 'http://localhost'))
    ..httpClientAdapter = adapter;
  return (NotificationService(dio), adapter);
}

void main() {
  test('목록은 page·size를 붙여 GET하고 data를 읽는다', () async {
    final (service, adapter) = _service(
      200,
      _ok({'content': <Object?>[], 'hasNext': true}),
    );

    final page = await service.fetchNotifications(page: 2, size: 20);

    final request = adapter.requests.single;
    expect(request.method, 'GET');
    expect(request.path, '/api/v1/notifications');
    expect(request.queryParameters, {'page': 2, 'size': 20});
    expect(page.hasNext, isTrue);
  });

  test('안 읽은 수는 unreadCount를 읽는다', () async {
    final (service, adapter) = _service(200, _ok({'unreadCount': 4}));

    expect(await service.fetchUnreadCount(), 4);
    expect(adapter.requests.single.path, '/api/v1/notifications/unread-count');
  });

  test('안 읽은 수 형식이 다르면 FormatException', () async {
    final (service, _) = _service(200, _ok({'count': 4}));

    await expectLater(service.fetchUnreadCount(), throwsFormatException);
  });

  test('읽음·모두 읽음은 PATCH다', () async {
    final (service, adapter) = _service(200, _ok({}));

    await service.markRead(9);
    await service.markAllRead();

    expect(
      [for (final r in adapter.requests) '${r.method} ${r.path}'],
      [
        'PATCH /api/v1/notifications/9/read',
        'PATCH /api/v1/notifications/read-all',
      ],
    );
  });

  test('설정은 GET으로 읽고 PUT으로 4개를 보내 저장된 값을 읽는다', () async {
    final (service, adapter) = _service(
      200,
      _ok({
        'chatEnabled': false,
        'inviteEnabled': true,
        'concertEnabled': true,
        'ticketEnabled': true,
      }),
    );

    final loaded = await service.fetchSettings();
    final saved = await service.saveSettings(loaded);

    expect(loaded.chatEnabled, isFalse);
    expect(saved.inviteEnabled, isTrue);
    final [get, put] = adapter.requests;
    expect(
      '${get.method} ${get.path}',
      'GET /api/v1/users/me/notification-settings',
    );
    expect(
      '${put.method} ${put.path}',
      'PUT /api/v1/users/me/notification-settings',
    );
    expect(put.data, {
      'chatEnabled': false,
      'inviteEnabled': true,
      'concertEnabled': true,
      'ticketEnabled': true,
    });
  });

  test('기기 토큰은 PUT으로 토큰·기기 종류를 보내고 DELETE로 지운다', () async {
    final (service, adapter) = _service(200, _ok({}));

    await service.registerDeviceToken(token: 'fcm', platform: 'IOS');
    await service.deleteDeviceToken();

    final [put, delete] = adapter.requests;
    expect('${put.method} ${put.path}', 'PUT /api/v1/device-tokens');
    expect(put.data, {'token': 'fcm', 'platform': 'IOS'});
    expect('${delete.method} ${delete.path}', 'DELETE /api/v1/device-tokens');
  });

  test('오류 응답은 서버 코드를 담은 ApiException이다', () async {
    final (service, _) = _service(404, {
      'status': 404,
      'code': 'NOTIFICATION_001',
      'message': '알림을 찾을 수 없습니다.',
    });

    await expectLater(
      service.markRead(1),
      throwsA(
        isA<ApiException>().having((e) => e.code, 'code', 'NOTIFICATION_001'),
      ),
    );
  });
}
