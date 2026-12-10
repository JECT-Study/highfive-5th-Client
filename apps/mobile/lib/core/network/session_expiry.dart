import 'dart:async';

/// 서버가 세션을 끝낸 코드와 오류 응답의 `data` (예: `AUTH_010`의 제한 사유·기간·문의 이메일).
typedef SessionEnd = ({String code, Object? data});

/// 서버가 세션을 끝냈다고 알려 온 것을 앱에 전한다.
/// `AuthInterceptor`가 알리고, 세션 ViewModel이 듣고 로그아웃한다 (core는 기능을 모르므로 이렇게 잇는다).
class SessionExpiry {
  SessionExpiry({this._currentGeneration});

  final int Function()? _currentGeneration;

  /// 만료를 보고할 비동기 작업이 시작될 때의 세션과 비교한다.
  int get sessionGeneration => _currentGeneration?.call() ?? 0;

  // 세션을 확인한 시점에 바로 전달해, 다음 로그인 뒤에 이전 만료가 전달되지 않게 한다.
  final _controller = StreamController<SessionEnd>.broadcast(sync: true);

  /// 세션을 끝낸 서버 오류 코드 (`AUTH_001`·`AUTH_003`·`AUTH_004`·`AUTH_008`·`AUTH_010` 등).
  Stream<String> get stream => _controller.stream.map((end) => end.code);

  /// 코드와 함께 오류 응답의 `data`까지 받는다. 로그인 화면이 다른 기기 로그인·이용 제한 안내를 고른다.
  Stream<SessionEnd> get ends => _controller.stream;

  void notify(String code, {Object? data}) =>
      _controller.add((code: code, data: data));
}
