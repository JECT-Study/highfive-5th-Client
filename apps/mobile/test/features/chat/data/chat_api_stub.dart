import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:highfive/features/chat/data/services/chat_socket.dart';
import 'package:highfive/features/performances/data/repositories/my_band_membership_repository.dart';
import 'package:highfive/features/performances/data/services/host_band_service.dart';

/// 기다림이 끝나지 않으면 테스트를 실패시키는 상한.
const chatTestTimeout = Duration(seconds: 5);

/// 채팅 API 대신 정해진 응답을 돌려주고 받은 요청을 기록한다.
/// route는 `GET /api/v1/chat-rooms/3` 모양이다.
typedef _Reply = Future<(int, Map<String, Object?>)> Function(RequestOptions);

class ChatApiStub implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  final _replies = <String, List<_Reply>>{};

  /// 마지막 하나 남은 응답을 이미 쓴 route. 새 응답을 넣으면 그 응답을 대신한다.
  final _served = <String>{};

  /// 성공 응답. 같은 route에 여러 번 넣으면 순서대로 쓰고 마지막 것을 계속 쓴다.
  /// 이미 쓰이고 있는 마지막 응답은 새로 넣은 응답이 대신한다.
  void reply(String route, Object? data, {int status = 200}) =>
      _add(route, (_) async => (status, _envelope(status, data)));

  /// 서버 오류 응답.
  void fail(String route, int status, String code) => _add(
    route,
    (_) async => (
      status,
      <String, Object?>{'status': status, 'code': code, 'message': ''},
    ),
  );

  /// 서버에 닿지 못한다.
  void offline(String route) => _add(
    route,
    (options) async => throw DioException.connectionError(
      requestOptions: options,
      reason: 'offline',
    ),
  );

  /// 돌려준 Completer에 data를 넣을 때까지 응답을 미룬다.
  Completer<Object?> hold(String route, {Completer<void>? requested}) {
    final completer = Completer<Object?>();
    _add(route, (_) async {
      if (requested != null && !requested.isCompleted) requested.complete();
      return (200, _envelope(200, await completer.future));
    });
    return completer;
  }

  List<RequestOptions> requestsTo(String route) => [
    for (final request in requests)
      if ('${request.method} ${request.path}' == route) request,
  ];

  void _add(String route, _Reply reply) {
    if (_served.remove(route)) _replies.remove(route);
    (_replies[route] ??= []).add(reply);
  }

  static Map<String, Object?> _envelope(int status, Object? data) => {
    'status': status,
    'code': 'COMMON_000',
    'message': '',
    'data': data,
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final route = '${options.method} ${options.path}';
    final replies = _replies[route];
    if (replies == null) throw StateError('준비하지 않은 요청: $route');
    if (replies.length == 1) _served.add(route);
    final reply = replies.length > 1 ? replies.removeAt(0) : replies.first;
    final (status, body) = await reply(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Dio chatTestDio(ChatApiStub stub) =>
    Dio(BaseOptions(baseUrl: 'https://api.test'))..httpClientAdapter = stub;

MyBandMembershipRepository chatTestMemberships(ChatApiStub stub) =>
    MyBandMembershipRepository(HostBandService(chatTestDio(stub)));

/// 서버 메시지 형식 (docs/api/chat.md).
Map<String, Object?> chatMessageJson(
  int id, {
  int roomId = 3,
  String? content,
  String? systemType,
  int bandId = 2,
}) => {
  'messageId': id,
  'chatRoomId': roomId,
  'type': systemType == null ? 'TEXT' : 'SYSTEM',
  'systemType': systemType,
  'senderUserId': systemType == null ? bandId : null,
  'senderBandId': bandId,
  'senderNickname': systemType == null ? '밴드$bandId 대표' : null,
  'senderProfileImageUrl': null,
  'content': systemType == null ? content ?? '메시지 $id' : null,
  'createdAt': '2026-11-29T14:00:00',
};

/// 최신순 메시지 한 쪽.
Map<String, Object?> chatPageJson(
  List<int> ids, {
  bool hasNext = false,
  int? nextCursor,
}) => {
  'messages': [for (final id in ids) chatMessageJson(id)],
  'hasNext': hasNext,
  'nextCursor': nextCursor,
};

/// 방 3: 밴드 3(공고)과 밴드 2(문의). 기본은 문의한 밴드 2의 대표자가 본다.
Map<String, Object?> chatDetailJson({
  String status = 'PENDING',
  List<int> myBandIds = const [2],
  bool canWrite = true,
  bool canAnswer = false,
}) => {
  'chatRoomId': 3,
  'type': 'INQUIRY',
  'inquiryStatus': status,
  'recruitPostId': 11,
  'concertId': 7,
  'concertTitle': 'Loud Sunday',
  'targetBand': {'bandId': 3, 'name': '오프비트', 'profileImageUrl': null},
  'inquirerBand': {'bandId': 2, 'name': '소음공장', 'profileImageUrl': null},
  'myBandIds': myBandIds,
  'canWrite': canWrite,
  'canAnswer': canAnswer,
};

/// 테스트가 직접 이벤트를 흘려보내는 STOMP 연결.
class FakeChatSocket implements ChatSocket {
  final _events = StreamController<ChatSocketEvent>.broadcast(sync: true);
  final _connects = StreamController<String>.broadcast(sync: true);

  /// connect마다 받은 액세스 토큰.
  final tokens = <String>[];

  /// 지금 구독 중인 destination과 받는 쪽.
  final subscriptions = <String, void Function(String body)>{};

  /// 구독·해제·종료 순서 기록.
  final log = <String>[];
  bool disposed = false;

  @override
  Stream<ChatSocketEvent> get events => _events.stream;

  /// 다음 connect가 받은 토큰. 연결을 일으키기 전에 받아 두고 기다린다.
  Future<String> get nextConnect =>
      _connects.stream.first.timeout(chatTestTimeout);

  @override
  void connect({required String accessToken}) {
    subscriptions.clear();
    tokens.add(accessToken);
    _connects.add(accessToken);
  }

  @override
  void Function() subscribe(
    String destination,
    void Function(String body) onMessage,
  ) {
    log.add('subscribe $destination');
    subscriptions[destination] = onMessage;
    return () {
      log.add('unsubscribe $destination');
      subscriptions.remove(destination);
    };
  }

  @override
  void disconnect() {
    log.add('disconnect');
    subscriptions.clear();
  }

  @override
  void dispose() {
    disposed = true;
    subscriptions.clear();
  }

  /// 서버가 CONNECT를 받아들였다.
  void open() => _events.add(const ChatSocketConnected());

  /// 서버가 ERROR 프레임을 보내고 연결을 닫았다.
  void reject(String? code) {
    subscriptions.clear();
    _events
      ..add(ChatSocketRejected(code))
      ..add(const ChatSocketClosed());
  }

  /// 연결이 끊겼다.
  void drop() {
    subscriptions.clear();
    _events.add(const ChatSocketClosed());
  }

  /// 구독 중인 방으로 메시지가 왔다.
  void push(String destination, Map<String, Object?> message) =>
      subscriptions[destination]!(jsonEncode(message));
}

/// 테스트가 끝내 줄 때까지 기다리는 재연결 대기.
class HeldDelays {
  final requested = <Duration>[];
  final _pending = <Completer<void>>[];
  final _requests = StreamController<Duration>.broadcast(sync: true);

  Future<void> call(Duration duration) {
    final completer = Completer<void>();
    requested.add(duration);
    _pending.add(completer);
    _requests.add(duration);
    return completer.future;
  }

  /// 다음 대기 요청. 대기를 일으키기 전에 받아 두고 기다린다.
  Future<Duration> get next => _requests.stream.first.timeout(chatTestTimeout);

  /// 가장 오래된 대기를 끝낸다.
  void finish() => _pending.removeAt(0).complete();
}
