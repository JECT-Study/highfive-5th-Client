import 'dart:async';

import '../../../../core/network/session_expiry.dart';
import '../services/chat_socket.dart';

/// 열려 있는 채팅방의 실시간 구독을 유지한다 (docs/api/chat.md WebSocket).
///
/// - 방에 들어가면 연결하고 `/topic/chat-rooms/{roomId}`를 구독한다. 마지막 방에서 나가면 연결을 닫는다.
/// - 끊기면 간격을 늘려 가며 다시 연결하고, 열려 있는 방을 다시 구독한다.
/// - ERROR `AUTH_002`(토큰 만료)면 [refreshToken]으로 토큰을 재발급받은 뒤 새 토큰으로 다시 연결한다.
/// - ERROR `AUTH_001`·`AUTH_003`이면 [SessionExpiry]로 알리고 다시 연결하지 않는다.
/// - 연결될 때마다 [onConnected]를 부른다. 끊긴 동안의 메시지는 다시 오지 않으므로 REST로 채워야 한다.
class ChatRealtime {
  ChatRealtime({
    required this._socket,
    required this._readAccessToken,
    required this._refreshToken,
    required this._expiry,
    required this._onConnected,
    Future<void> Function(Duration)? delay,
  }) : _delay = delay ?? Future<void>.delayed {
    _events = _socket.events.listen(_onEvent);
  }

  final ChatSocket _socket;
  final Future<String?> Function() _readAccessToken;

  /// 인증이 필요한 REST 호출 하나. 토큰이 만료됐으면 `AuthInterceptor`가 재발급한다.
  /// 재발급을 인터셉터 밖에서 따로 하면 리프레시 토큰을 두 번 쓰게 되어 세션이 끊긴다.
  final Future<void> Function() _refreshToken;
  final SessionExpiry _expiry;
  final void Function() _onConnected;
  final Future<void> Function(Duration) _delay;

  static const _firstRetry = Duration(seconds: 1);
  static const _maxRetry = Duration(seconds: 30);

  late final StreamSubscription<ChatSocketEvent> _events;
  final _handlers = <String, void Function(String body)>{};
  final _subscriptions = <String, void Function()>{};

  /// 연결 시도마다 바뀐다. 그 사이 끝난 대기·토큰 읽기를 버린다.
  int _attempt = 0;

  /// 마지막으로 연결된 뒤 연달아 실패한 횟수.
  int _failures = 0;
  bool _connecting = false;
  bool _connected = false;

  /// ERROR를 처리했다. 서버가 이어서 닫는 연결의 종료 이벤트는 다시 처리하지 않는다.
  bool _rejected = false;
  bool _disposed = false;

  static String destinationOf(String roomId) => '/topic/chat-rooms/$roomId';

  /// 방을 구독한다. 돌려준 함수를 부르면 구독을 해제한다.
  void Function() watch(String roomId, void Function(String body) onMessage) {
    final destination = destinationOf(roomId);
    _handlers[destination] = onMessage;
    if (_connected) {
      _subscribe(destination);
    } else if (!_connecting) {
      unawaited(_connect());
    }
    return () {
      if (!identical(_handlers[destination], onMessage)) return;
      _handlers.remove(destination);
      _subscriptions.remove(destination)?.call();
      if (_handlers.isEmpty && !_disposed) _stop();
    };
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _attempt++;
    _handlers.clear();
    _subscriptions.clear();
    unawaited(_events.cancel());
    _socket.dispose();
  }

  void _stop() {
    _attempt++;
    _connecting = false;
    _connected = false;
    _failures = 0;
    _subscriptions.clear();
    _socket.disconnect();
  }

  Future<void> _connect({
    Duration wait = Duration.zero,
    bool refresh = false,
  }) async {
    final attempt = ++_attempt;
    bool stale() => _disposed || attempt != _attempt || _handlers.isEmpty;
    _connecting = true;
    _connected = false;
    if (wait > Duration.zero) {
      await _delay(wait);
      if (stale()) return;
    }
    if (refresh) {
      try {
        await _refreshToken();
      } on Object {
        // 재발급을 못 했다. 세션이 끝난 것이면 인터셉터가 SessionExpiry로 알려 이 객체가 폐기되고,
        // 네트워크·응답 문제면 간격을 두고 다시 시도한다. 예전 토큰으로는 연결하지 않는다.
        if (!stale()) unawaited(_connect(wait: _nextWait(), refresh: true));
        return;
      }
      if (stale()) return;
    }
    final String? accessToken;
    try {
      accessToken = await _readAccessToken();
    } on Exception {
      if (!stale()) unawaited(_connect(wait: _nextWait()));
      return;
    }
    if (stale()) return;
    if (accessToken == null) {
      // 저장된 토큰이 없다: 로그인 세션이 끝났다.
      _connecting = false;
      return;
    }
    _rejected = false;
    _socket.connect(accessToken: accessToken);
  }

  /// 1초에서 시작해 실패할 때마다 두 배, 최대 30초.
  Duration _nextWait() {
    final wait = _firstRetry * (1 << _failures.clamp(0, 5));
    _failures++;
    return wait > _maxRetry ? _maxRetry : wait;
  }

  void _onEvent(ChatSocketEvent event) {
    if (_disposed || _handlers.isEmpty) return;
    switch (event) {
      case ChatSocketConnected():
        _connecting = false;
        _connected = true;
        _failures = 0;
        _handlers.keys.forEach(_subscribe);
        _onConnected();
      case ChatSocketRejected(:final code):
        _rejected = true;
        _connected = false;
        _subscriptions.clear();
        switch (code) {
          case 'AUTH_001' || 'AUTH_003':
            _attempt++;
            _connecting = false;
            _expiry.notify(code!);
          case 'AUTH_002':
            // 처음에는 바로 재발급하고, 재발급 뒤에도 거절되면 간격을 둔다.
            final wait = _failures == 0 ? Duration.zero : _nextWait();
            if (_failures == 0) _failures = 1;
            unawaited(_connect(wait: wait, refresh: true));
          default:
            unawaited(_connect(wait: _nextWait()));
        }
      case ChatSocketClosed():
        if (_rejected) {
          _rejected = false;
          return;
        }
        _connected = false;
        _subscriptions.clear();
        unawaited(_connect(wait: _nextWait()));
    }
  }

  void _subscribe(String destination) {
    _subscriptions[destination] = _socket.subscribe(
      destination,
      (body) => _handlers[destination]?.call(body),
    );
  }
}
