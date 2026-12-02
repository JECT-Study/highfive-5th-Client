import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/network/api_log_interceptor.dart';

/// 네트워크 대신 정해진 응답을 돌려준다.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.statusCode, this.body);

  final int statusCode;
  final Map<String, Object?> body;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}

Future<List<String>> _logsOf(int statusCode, Map<String, Object?> body) async {
  final logs = <String>[];
  final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
    ..httpClientAdapter = _FakeAdapter(statusCode, body)
    ..interceptors.add(ApiLogInterceptor(log: logs.add));
  try {
    await dio.post<Object?>(
      '/login?search=private-query',
      data: {
        'token': 'social-secret',
        'title': 'private-input',
        'content': 'private-chat',
      },
      options: Options(headers: {'Authorization': 'Bearer private-header'}),
    );
  } on DioException {
    // 오류 응답도 로그만 본다.
  }
  return logs;
}

void main() {
  test('기본 요청과 응답은 공개할 메타데이터만 기록한다', () async {
    for (final status in [200, 403]) {
      final logs = await _logsOf(status, {
        'code': 'private-error-message',
        'data': {
          'nickname': 'private-nickname',
          'inviteCode': 'private-invite',
          'uploadUrl': 'https://cdn.test/photo?signature=private-signature',
        },
      });

      expect(logs, [
        '[API] → POST /login',
        '[API] ${status == 200 ? '←' : '✕'} $status POST /login',
      ]);
    }
  });

  test('서버 오류는 계약 형식의 코드와 상태로 구별한다', () async {
    final logs = await _logsOf(401, {
      'code': 'AUTH_006',
      'message': 'private-message',
    });

    expect(logs.last, '[API] ✕ 401 POST /login AUTH_006');
  });
}
