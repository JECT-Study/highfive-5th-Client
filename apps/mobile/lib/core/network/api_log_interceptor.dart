import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// 디버그용 API 로그. 본문과 쿼리에는 사용자 입력·초대 코드가 들어갈 수 있다.
class ApiLogInterceptor extends Interceptor {
  ApiLogInterceptor({void Function(String message)? log})
    : _log = log ?? debugPrint;

  final void Function(String message) _log;
  static final _apiCode = RegExp(r'^[A-Z]+_[0-9]{3}$');

  String _route(RequestOptions options) =>
      '${options.method} ${options.uri.path}';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    _log('[API] → ${_route(options)}');
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    _log('[API] ← ${response.statusCode} ${_route(response.requestOptions)}');
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final response = err.response;
    final route = _route(err.requestOptions);
    if (response == null) {
      _log('[API] ✕ $route ${err.type.name}');
    } else {
      final code = switch (response.data) {
        {'code': final String code} when _apiCode.hasMatch(code) => ' $code',
        _ => '',
      };
      _log('[API] ✕ ${response.statusCode} $route$code');
    }
    handler.next(err);
  }
}
