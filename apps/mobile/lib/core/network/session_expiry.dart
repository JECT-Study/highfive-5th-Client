import 'dart:async';

/// 서버가 세션을 끝냈다고 알려 온 것을 앱에 전한다.
/// `AuthInterceptor`가 알리고, 세션 ViewModel이 듣고 로그아웃한다 (core는 기능을 모르므로 이렇게 잇는다).
class SessionExpiry {
  SessionExpiry({this._currentGeneration});

  final int Function()? _currentGeneration;

  /// 만료를 보고할 비동기 작업이 시작될 때의 세션과 비교한다.
  int get sessionGeneration => _currentGeneration?.call() ?? 0;

  // 세션을 확인한 시점에 바로 전달해, 다음 로그인 뒤에 이전 만료가 전달되지 않게 한다.
  final _controller = StreamController<String>.broadcast(sync: true);

  /// 세션을 끝낸 서버 오류 코드 (`AUTH_001`·`AUTH_003`·`AUTH_004`).
  Stream<String> get stream => _controller.stream;

  void notify(String code) => _controller.add(code);
}
