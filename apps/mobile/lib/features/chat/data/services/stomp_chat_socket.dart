import 'dart:async';
import 'dart:convert';

import 'package:stomp_dart_client/stomp_dart_client.dart';

import 'chat_socket.dart';

/// `stomp_dart_client`로 여는 [ChatSocket].
class StompChatSocket implements ChatSocket {
  StompChatSocket({
    required this.url,
    this.connectTimeout = const Duration(seconds: 10),
  });

  /// `wss://{API 호스트}/ws`.
  final String url;
  final Duration connectTimeout;

  /// CONNECT의 `heart-beat: 10000,10000`. 이 값을 요청해야 서버가 10초마다 heartbeat를 보내고,
  /// 없으면 dev 서버의 Nginx가 메시지 없는 연결을 60초 뒤에 끊는다.
  static const heartbeat = Duration(seconds: 10);

  final _events = StreamController<ChatSocketEvent>.broadcast();
  StompClient? _client;
  Timer? _handshake;

  /// 연결마다 바뀐다. 닫은 연결이 늦게 보낸 이벤트를 버린다.
  int _generation = 0;

  @override
  Stream<ChatSocketEvent> get events => _events.stream;

  @override
  void connect({required String accessToken}) {
    disconnect();
    final generation = _generation;
    var closed = false;
    void emit(ChatSocketEvent event) {
      if (generation != _generation || _events.isClosed) return;
      _handshake?.cancel();
      // 연결 실패는 오류로, 끊김은 종료로 알려 온다. 둘 다 오면 한 번만 전한다.
      if (event is ChatSocketClosed) {
        if (closed) return;
        closed = true;
      }
      _events.add(event);
    }

    // 토큰이 들어가므로 프레임 디버그 로그(onDebugMessage)는 켜지 않는다.
    _handshake = Timer(connectTimeout, () {
      emit(const ChatSocketClosed());
      disconnect();
    });
    _client = StompClient(
      config: StompConfig(
        url: url,
        stompConnectHeaders: {'Authorization': 'Bearer $accessToken'},
        heartbeatOutgoing: heartbeat,
        heartbeatIncoming: heartbeat,
        reconnectDelay: Duration.zero,
        connectionTimeout: connectTimeout,
        onConnect: (_) => emit(const ChatSocketConnected()),
        onStompError: (frame) =>
            emit(ChatSocketRejected(frame.headers['message'])),
        onWebSocketError: (_) => emit(const ChatSocketClosed()),
        onWebSocketDone: () => emit(const ChatSocketClosed()),
      ),
    )..activate();
  }

  /// 연결이 이미 끊겼으면 아무것도 보내지 않는다. 종료 이벤트 뒤 다시 연결되면
  /// 쓰는 쪽이 다시 구독한다.
  @override
  void Function() subscribe(
    String destination,
    void Function(String body) onMessage,
  ) {
    final client = _client;
    if (client == null || !client.connected) return () {};
    final StompUnsubscribe unsubscribe;
    try {
      unsubscribe = client.subscribe(
        destination: destination,
        callback: (frame) => _deliver(frame, onMessage),
      );
    } on StompBadStateException {
      // 보내는 순간 끊긴 연결이다. 종료 이벤트가 뒤따라온다.
      return () {};
    }
    return () {
      if (!identical(client, _client)) return;
      try {
        // 이미 닫힌 연결이면 패키지가 UNSUBSCRIBE를 보내지 않는다.
        unsubscribe();
      } on StompBadStateException {
        // 보내는 순간 끊긴 연결이라 해제할 구독도 없다.
      }
    };
  }

  static void _deliver(StompFrame frame, void Function(String body) onMessage) {
    // 패키지는 content-type 헤더가 없는 프레임의 본문을 문자열이 아니라 바이트로만 준다.
    final body =
        frame.body ??
        switch (frame.binaryBody) {
          final bytes? => utf8.decode(bytes, allowMalformed: true),
          null => null,
        };
    if (body != null) onMessage(body);
  }

  @override
  void disconnect() {
    _generation++;
    _handshake?.cancel();
    _handshake = null;
    _client?.deactivate();
    _client = null;
  }

  @override
  void dispose() {
    disconnect();
    unawaited(_events.close());
  }
}
