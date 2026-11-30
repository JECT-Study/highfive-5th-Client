import 'dart:async';
import 'dart:convert';

import 'package:stomp_dart_client/stomp_dart_client.dart';

import 'chat_socket.dart';

/// `stomp_dart_client`로 여는 [ChatSocket].
class StompChatSocket implements ChatSocket {
  StompChatSocket({required this.url});

  /// `wss://{API 호스트}/ws`.
  final String url;

  /// CONNECT의 `heart-beat: 10000,10000`. 이 값을 요청해야 서버가 10초마다 heartbeat를 보내고,
  /// 없으면 dev 서버의 Nginx가 메시지 없는 연결을 60초 뒤에 끊는다.
  static const heartbeat = Duration(seconds: 10);

  final _events = StreamController<ChatSocketEvent>.broadcast();
  StompClient? _client;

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
      // 연결 실패는 오류로, 끊김은 종료로 알려 온다. 둘 다 오면 한 번만 전한다.
      if (event is ChatSocketClosed) {
        if (closed) return;
        closed = true;
      }
      _events.add(event);
    }

    // 토큰이 들어가므로 프레임 디버그 로그(onDebugMessage)는 켜지 않는다.
    _client = StompClient(
      config: StompConfig(
        url: url,
        stompConnectHeaders: {'Authorization': 'Bearer $accessToken'},
        heartbeatOutgoing: heartbeat,
        heartbeatIncoming: heartbeat,
        reconnectDelay: Duration.zero,
        connectionTimeout: const Duration(seconds: 10),
        onConnect: (_) => emit(const ChatSocketConnected()),
        onStompError: (frame) =>
            emit(ChatSocketRejected(frame.headers['message'])),
        onWebSocketError: (_) => emit(const ChatSocketClosed()),
        onWebSocketDone: () => emit(const ChatSocketClosed()),
      ),
    )..activate();
  }

  @override
  void Function() subscribe(
    String destination,
    void Function(String body) onMessage,
  ) {
    final client = _client;
    if (client == null || !client.connected) {
      throw StateError('연결된 뒤에만 구독한다');
    }
    final unsubscribe = client.subscribe(
      destination: destination,
      callback: (frame) {
        // 패키지는 content-type 헤더가 없는 프레임의 본문을 문자열이 아니라 바이트로만 준다.
        final body =
            frame.body ??
            switch (frame.binaryBody) {
              final bytes? => utf8.decode(bytes, allowMalformed: true),
              null => null,
            };
        if (body != null) onMessage(body);
      },
    );
    return () {
      // 이미 닫힌 연결이면 패키지가 UNSUBSCRIBE를 보내지 않는다.
      if (identical(client, _client)) unsubscribe();
    };
  }

  @override
  void disconnect() {
    _generation++;
    _client?.deactivate();
    _client = null;
  }

  @override
  void dispose() {
    disconnect();
    unawaited(_events.close());
  }
}
