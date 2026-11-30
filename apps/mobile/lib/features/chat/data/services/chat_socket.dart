/// 채팅 WebSocket(STOMP) 연결 하나 (docs/api/chat.md). 받기 전용이다: 메시지 보내기는 REST로만 한다.
///
/// 재연결·토큰 재발급·재구독은 이 연결을 쓰는 쪽(`ChatRealtime`)이 정한다.
/// 연결할 때마다 새 토큰을 넣어야 하므로 스스로 다시 연결하지 않는다.
abstract interface class ChatSocket {
  Stream<ChatSocketEvent> get events;

  /// CONNECT를 보낸다. 앞선 연결이 있으면 먼저 닫는다.
  void connect({required String accessToken});

  /// [ChatSocketConnected] 뒤에 부른다. 돌려준 함수를 부르면 구독을 해제한다.
  /// 연결이 그 사이 끊겼으면 아무것도 하지 않는다: [ChatSocketClosed] 뒤 다시 연결되면 다시 구독한다.
  void Function() subscribe(
    String destination,
    void Function(String body) onMessage,
  );

  /// 연결을 닫는다. 닫은 연결의 이벤트는 더 오지 않는다.
  void disconnect();

  void dispose();
}

sealed class ChatSocketEvent {
  const ChatSocketEvent();
}

/// 서버가 CONNECT를 받아들였다.
final class ChatSocketConnected extends ChatSocketEvent {
  const ChatSocketConnected();
}

/// 서버가 ERROR 프레임을 보냈다. 서버는 이 뒤에 연결을 닫는다.
final class ChatSocketRejected extends ChatSocketEvent {
  const ChatSocketRejected(this.code);

  /// ERROR 프레임 `message` 헤더의 서버 오류 코드 (예: `AUTH_002`).
  final String? code;
}

/// 연결을 맺지 못했거나 끊겼다.
final class ChatSocketClosed extends ChatSocketEvent {
  const ChatSocketClosed();
}
