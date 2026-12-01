import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/features/chat/data/repositories/chat_realtime.dart';

import '../chat_api_stub.dart';

const _room3 = '/topic/chat-rooms/3';
const _room4 = '/topic/chat-rooms/4';

void main() {
  late FakeChatSocket socket;
  late HeldDelays delays;
  late SessionExpiry expiry;
  late String? token;
  late int connected;
  late int refreshes;
  late Future<void> Function() refresh;
  late ChatRealtime realtime;

  setUp(() {
    socket = FakeChatSocket();
    delays = HeldDelays();
    expiry = SessionExpiry();
    token = 'token-1';
    connected = 0;
    refreshes = 0;
    refresh = () async {
      refreshes++;
      token = 'token-2';
    };
    realtime = ChatRealtime(
      socket: socket,
      readAccessToken: () async => token,
      refreshToken: () => refresh(),
      expiry: expiry,
      onConnected: () => connected++,
      delay: delays.call,
    );
  });
  tearDown(() => realtime.dispose());

  /// 방 3에 들어가 연결까지 마친다.
  Future<void Function()> enterRoom3() async {
    final connecting = socket.nextConnect;
    final leave = realtime.watch('3', (_) {});
    await connecting;
    socket.open();
    return leave;
  }

  test('방에 들어가면 저장된 토큰으로 연결하고, 연결된 뒤 그 방을 구독한다', () async {
    final received = <String>[];
    final connecting = socket.nextConnect;
    realtime.watch('3', received.add);

    expect(await connecting, 'token-1');
    expect(socket.subscriptions, isEmpty);
    socket.open();

    expect(socket.subscriptions.keys, [_room3]);
    expect(connected, 1);
    socket.subscriptions[_room3]!('body');
    expect(received, ['body']);
  });

  test('연결된 뒤 들어간 방은 바로 구독하고, 나가면 그 방만 해제한다', () async {
    await enterRoom3();
    final leave4 = realtime.watch('4', (_) {});

    expect(socket.tokens, hasLength(1));
    expect(socket.subscriptions.keys, [_room3, _room4]);
    leave4();

    expect(socket.subscriptions.keys, [_room3]);
    expect(socket.log, isNot(contains('disconnect')));
  });

  test('마지막 방에서 나가면 구독을 해제하고 연결을 닫는다', () async {
    final leave = await enterRoom3();
    leave();

    expect(socket.log, [
      'subscribe $_room3',
      'unsubscribe $_room3',
      'disconnect',
    ]);
  });

  test('연결 전에 방에서 나가면 늦게 읽은 토큰으로 연결하지 않는다', () async {
    final reading = Completer<String?>();
    final held = ChatRealtime(
      socket: socket,
      readAccessToken: () => reading.future,
      refreshToken: () async {},
      expiry: expiry,
      onConnected: () {},
    );
    addTearDown(held.dispose);
    held.watch('3', (_) {})();
    reading.complete('token-1');
    await reading.future;
    await pumpEventQueue();

    expect(socket.tokens, isEmpty);
  });

  test('끊기면 간격을 늘려 가며 다시 연결하고 열려 있는 방을 다시 구독한다', () async {
    await enterRoom3();
    realtime.watch('4', (_) {});

    var waiting = delays.next;
    socket.drop();
    expect(await waiting, const Duration(seconds: 1));
    expect(socket.tokens, hasLength(1));

    var connecting = socket.nextConnect;
    delays.finish();
    await connecting;
    waiting = delays.next;
    socket.drop();
    expect(await waiting, const Duration(seconds: 2));

    connecting = socket.nextConnect;
    delays.finish();
    await connecting;
    socket.open();

    expect(socket.subscriptions.keys, [_room3, _room4]);
    expect(connected, 2);
    // 다시 연결되면 간격은 처음으로 돌아간다.
    waiting = delays.next;
    socket.drop();
    expect(await waiting, const Duration(seconds: 1));
  });

  test('ERROR AUTH_002면 기다리지 않고 토큰을 재발급받아 새 토큰으로 다시 연결한다', () async {
    await enterRoom3();
    final connecting = socket.nextConnect;
    socket.reject('AUTH_002');

    expect(await connecting, 'token-2');
    expect(refreshes, 1);
    expect(delays.requested, isEmpty);
    socket.open();
    expect(socket.subscriptions.keys, [_room3]);
    expect(connected, 2);
  });

  test('재발급 뒤에도 AUTH_002면 간격을 두고 다시 재발급한다', () async {
    await enterRoom3();
    var connecting = socket.nextConnect;
    socket.reject('AUTH_002');
    await connecting;

    final waiting = delays.next;
    socket.reject('AUTH_002');
    expect(await waiting, const Duration(seconds: 2));
    expect(refreshes, 1);

    connecting = socket.nextConnect;
    delays.finish();
    await connecting;
    expect(refreshes, 2);
  });

  test('재발급에 실패하면 예전 토큰으로 연결하지 않고 간격을 두고 다시 시도한다', () async {
    await enterRoom3();
    refresh = () async => throw Exception('network');
    final waiting = delays.next;
    socket.reject('AUTH_002');

    expect(await waiting, const Duration(seconds: 2));
    expect(socket.tokens, ['token-1']);
  });

  for (final code in ['AUTH_001', 'AUTH_003']) {
    test('ERROR $code면 SessionExpiry로 알리고 다시 연결하지 않는다', () async {
      await enterRoom3();
      final notified = expiry.stream.first.timeout(chatTestTimeout);
      socket.reject(code);

      expect(await notified, code);
      await pumpEventQueue();
      expect(socket.tokens, hasLength(1));
      expect(delays.requested, isEmpty);
      expect(refreshes, 0);
    });
  }

  test('모르는 ERROR 코드는 끊김처럼 간격을 두고 다시 연결한다', () async {
    await enterRoom3();
    final waiting = delays.next;
    socket.reject('CHAT_999');

    expect(await waiting, const Duration(seconds: 1));
    expect(delays.requested, hasLength(1));
  });

  test('저장된 토큰이 없으면 연결하지 않는다', () async {
    token = null;
    realtime.watch('3', (_) {});
    await pumpEventQueue();

    expect(socket.tokens, isEmpty);
  });

  test('폐기하면 소켓을 닫고 그 뒤 이벤트로 다시 연결하지 않는다', () async {
    await enterRoom3();
    realtime.dispose();

    expect(socket.disposed, isTrue);
    socket.drop();
    await pumpEventQueue();
    expect(socket.tokens, hasLength(1));
    expect(delays.requested, isEmpty);
  });
}
