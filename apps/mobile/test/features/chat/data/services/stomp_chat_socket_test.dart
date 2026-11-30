import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/services/chat_socket.dart';
import 'package:highfive/features/chat/data/services/stomp_chat_socket.dart';

import '../chat_api_stub.dart';

const _topic = '/topic/chat-rooms/3';

typedef _Frame = ({String command, Map<String, String> headers, String body});

/// 이 기기 안에서만 도는 STOMP 서버. 앱이 실제로 보낸 프레임을 기록하고, 테스트가 시킨 프레임을 보낸다.
class _StompServer {
  _StompServer._(this._server) {
    _server.listen((request) async {
      final socket = await WebSocketTransformer.upgrade(request);
      _sockets.add(socket);
      socket.listen((data) {
        for (final text in (data as String).split('\u0000')) {
          final frame = _parse(text);
          if (frame == null) continue;
          commands.add(frame.command);
          _frames.add(frame);
          if (frame.command == 'DISCONNECT') {
            _write(socket, 'RECEIPT', {
              'receipt-id': frame.headers['receipt']!,
            });
          }
        }
      });
    });
  }

  static Future<_StompServer> start() async =>
      _StompServer._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  final HttpServer _server;
  final _sockets = <WebSocket>[];
  final _frames = StreamController<_Frame>.broadcast(sync: true);
  final commands = <String>[];

  String get url => 'ws://127.0.0.1:${_server.port}/ws';

  /// 다음에 받을 [command] 프레임. 프레임을 일으키기 전에 받아 두고 기다린다.
  Future<_Frame> next(String command) => _frames.stream
      .firstWhere((frame) => frame.command == command)
      .timeout(chatTestTimeout);

  /// 가장 최근 연결로 프레임을 보낸다.
  void send(String command, Map<String, String> headers, [String body = '']) =>
      _write(_sockets.last, command, headers, body);

  static void _write(
    WebSocket socket,
    String command,
    Map<String, String> headers, [
    String body = '',
  ]) {
    final lines = [
      command,
      for (final MapEntry(:key, :value) in headers.entries) '$key:$value',
    ];
    socket.add('${lines.join('\n')}\n\n$body\u0000');
  }

  /// 서버가 연결을 닫는다.
  Future<void> drop() => _sockets.last.close();

  Future<void> close() => _server.close(force: true);

  static _Frame? _parse(String text) {
    final lines = text.split('\n');
    while (lines.isNotEmpty && lines.first.isEmpty) {
      lines.removeAt(0);
    }
    if (lines.isEmpty) return null; // heartbeat
    final blank = lines.indexOf('');
    final head = blank < 0 ? lines.skip(1) : lines.sublist(1, blank);
    return (
      command: lines.first,
      headers: {
        for (final line in head)
          line.substring(0, line.indexOf(':')): line.substring(
            line.indexOf(':') + 1,
          ),
      },
      body: blank < 0 ? '' : lines.sublist(blank + 1).join('\n'),
    );
  }
}

void main() {
  late _StompServer server;
  late StompChatSocket socket;
  late StreamIterator<ChatSocketEvent> events;

  setUp(() async {
    server = await _StompServer.start();
    socket = StompChatSocket(url: server.url);
    events = StreamIterator(socket.events);
  });
  tearDown(() async {
    await events.cancel();
    socket.dispose();
    await server.close();
  });

  Future<ChatSocketEvent> nextEvent() async {
    expect(await events.moveNext().timeout(chatTestTimeout), isTrue);
    return events.current;
  }

  /// CONNECT를 받고 받아들인다. 받은 CONNECT 프레임을 돌려준다.
  Future<_Frame> accept(String accessToken) async {
    final connecting = server.next('CONNECT');
    socket.connect(accessToken: accessToken);
    final frame = await connecting;
    server.send('CONNECTED', {'version': '1.2', 'heart-beat': '0,0'});
    expect(await nextEvent(), isA<ChatSocketConnected>());
    return frame;
  }

  test('CONNECT에 Bearer 토큰과 heart-beat 10000,10000을 보낸다', () async {
    final frame = await accept('token-1');

    expect(frame.headers['Authorization'], 'Bearer token-1');
    expect(frame.headers['heart-beat'], '10000,10000');
  });

  // 서버가 MESSAGE에 content-type을 붙이는지에 따라 패키지가 본문을 다르게 넘긴다.
  for (final contentType in ['application/json', null]) {
    test(
      '방 topic을 구독해 본문을 받고 해제하면 UNSUBSCRIBE를 보낸다 (content-type: $contentType)',
      () async {
        await accept('token-1');
        final subscribing = server.next('SUBSCRIBE');
        final received = Completer<String>();
        final unsubscribe = socket.subscribe(_topic, received.complete);
        final subscribed = await subscribing;
        expect(subscribed.headers['destination'], _topic);

        server.send('MESSAGE', {
          'subscription': subscribed.headers['id']!,
          'message-id': '1',
          'destination': _topic,
          'content-type': ?contentType,
        }, '{"messageId":12,"content":"안녕하세요"}');
        expect(
          await received.future.timeout(chatTestTimeout),
          '{"messageId":12,"content":"안녕하세요"}',
        );

        final unsubscribing = server.next('UNSUBSCRIBE');
        unsubscribe();
        expect((await unsubscribing).headers['id'], subscribed.headers['id']);
        // 메시지 보내기는 REST로만 한다.
        expect(server.commands, isNot(contains('SEND')));
      },
    );
  }

  test('ERROR 프레임의 message 헤더를 오류 코드로 전하고, 이어진 종료는 한 번만 전한다', () async {
    await accept('token-1');

    server.send('ERROR', {'message': 'AUTH_002'});
    await server.drop();

    expect(
      await nextEvent(),
      isA<ChatSocketRejected>().having(
        (event) => event.code,
        'code',
        'AUTH_002',
      ),
    );
    expect(await nextEvent(), isA<ChatSocketClosed>());
  });

  test('CONNECT를 거절당하면 연결됨 없이 오류 코드를 전한다', () async {
    final connecting = server.next('CONNECT');
    socket.connect(accessToken: 'expired');
    await connecting;

    server.send('ERROR', {'message': 'AUTH_003'});
    await server.drop();

    expect(
      await nextEvent(),
      isA<ChatSocketRejected>().having(
        (event) => event.code,
        'code',
        'AUTH_003',
      ),
    );
  });

  test('서버에 닿지 못하면 종료로 알린다', () async {
    await server.close();

    socket.connect(accessToken: 'token-1');

    expect(await nextEvent(), isA<ChatSocketClosed>());
  });

  test('다시 connect하면 새 토큰으로 새 연결을 맺는다', () async {
    await accept('token-1');

    final frame = await accept('token-2');

    expect(frame.headers['Authorization'], 'Bearer token-2');
  });

  test('끊긴 연결에 구독하거나 해제해도 실패하지 않고 프레임도 보내지 않는다', () async {
    await accept('token-1');
    final subscribing = server.next('SUBSCRIBE');
    final unsubscribe = socket.subscribe(_topic, (_) {});
    await subscribing;

    await server.drop();
    expect(await nextEvent(), isA<ChatSocketClosed>());
    unsubscribe();
    socket.subscribe(_topic, (_) {})();

    expect(server.commands, ['CONNECT', 'SUBSCRIBE']);
  });
}
