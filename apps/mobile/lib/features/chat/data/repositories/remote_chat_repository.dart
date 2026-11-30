import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import '../../../../core/error/app_exception.dart';
import '../../../../core/network/session_expiry.dart';
import '../../models/chat_room.dart';
import '../../models/chat_room_summary.dart';
import '../../models/inquiry_decision.dart';
import '../dto/chat_dto.dart';
import '../services/chat_service.dart';
import '../services/chat_socket.dart';
import 'chat_dto_mapper.dart';
import 'chat_realtime.dart';
import 'chat_repository.dart';

/// 실서버 채팅 저장소 (docs/api/chat.md). 로그인 세션마다 하나 만들고 세션이 끝나면 [dispose]한다.
///
/// - 조회·보내기·수락·거절은 REST, 새 메시지는 열려 있는 방의 WebSocket 구독으로 받는다.
/// - 내가 보낸 메시지도 구독으로 한 번 더 오므로 `messageId`로 한 번만 담는다.
/// - 연결될 때마다 REST로 최신 메시지를 다시 받아 끊긴 동안의 빈 곳을 채운다.
/// - 폐기된 뒤 도착한 이전 세션의 응답은 버린다.
///
/// 서버에 없는 것: 안 읽은 수(항상 0), 공연 채팅방, 대표자 변경 안내, 메시지함 실시간 갱신.
/// 메시지함은 구독을 시작할 때, 방에서 나올 때, 문의를 만든 뒤에 다시 조회한다.
class RemoteChatRepository implements ChatRepository {
  RemoteChatRepository({
    required this._service,
    required ChatSocket socket,
    required Future<String?> Function() readAccessToken,
    required SessionExpiry expiry,
    Future<void> Function(Duration)? delay,
  }) {
    _realtime = ChatRealtime(
      socket: socket,
      readAccessToken: readAccessToken,
      refreshToken: _refreshOpenRooms,
      expiry: expiry,
      onConnected: () => _rooms.values.toList().forEach(_refill),
      delay: delay,
    );
  }

  final ChatService _service;
  late final ChatRealtime _realtime;

  /// 메시지 한 쪽 크기 (서버 기본값).
  static const messagePageSize = 30;

  /// 메시지함 한 쪽 크기 (서버 최대값).
  static const roomPageSize = 100;

  /// 메시지 최대 길이 (서버: 1~1000자).
  static const maxMessageLength = 1000;

  static const _sessionEnded = ChatException(ChatFailure.sessionEnded);

  final _rooms = <String, _OpenRoom>{};
  final _inboxListeners = <MultiStreamController<List<ChatRoomSummary>>>{};
  bool _inboxLoading = false;
  bool _inboxAgain = false;
  bool _disposed = false;

  @override
  int get roleRevision {
    _ensureActive();
    return 0;
  }

  @override
  Future<String> createInquiry({
    required String recruitPostId,
    required String bandId,
  }) async {
    _ensureActive();
    final post = int.tryParse(recruitPostId);
    if (post == null) throw const ChatException(ChatFailure.postMissing);
    final band = int.tryParse(bandId);
    if (band == null) throw const ChatException(ChatFailure.forbidden);
    Future<InquiryCreatedDto> request() =>
        _guard(() => _service.createInquiry(recruitPostId: post, bandId: band));
    InquiryCreatedDto created;
    try {
      created = await request();
    } on ChatException catch (error) {
      // CHAT_006: 같은 문의가 동시에 들어왔다. 다시 요청하면 기존 방을 받는다.
      if (error.reason != ChatFailure.inquiryBusy) rethrow;
      created = await request();
    }
    _refreshInbox();
    return '${created.chatRoomId}';
  }

  @override
  Stream<List<ChatRoomSummary>> inbox() => Stream.multi((sink) {
    if (_disposed) {
      sink
        ..addError(_sessionEnded)
        ..close();
      return;
    }
    _inboxListeners.add(sink);
    sink.onCancel = () => _inboxListeners.remove(sink);
    _refreshInbox();
  });

  @override
  Stream<ChatRoom> watchRoom(String roomId) => Stream.multi((sink) {
    if (_disposed) {
      sink
        ..addError(_sessionEnded)
        ..close();
      return;
    }
    final serverId = int.tryParse(roomId);
    if (serverId == null) {
      sink
        ..addError(const ChatException(ChatFailure.roomMissing))
        ..close();
      return;
    }
    final existing = _rooms[roomId];
    final room = existing ?? (_rooms[roomId] = _OpenRoom(roomId, serverId));
    room.listeners.add(sink);
    sink.onCancel = () {
      room.listeners.remove(sink);
      if (room.listeners.isEmpty) _leave(room);
    };
    if (existing == null) {
      _enter(room);
    } else if (room.error case final error?) {
      sink.addError(error);
    } else if (room.snapshot() case final snapshot?) {
      sink.add(snapshot);
    }
  });

  @override
  Future<void> loadOlder(String roomId) {
    _ensureActive();
    final room = _rooms[roomId];
    if (room == null || !room.hasOlder) return Future.value();
    return room.loadingOlder ??= _loadOlder(room)
        .whenComplete(() => room.loadingOlder = null);
  }

  @override
  Future<void> send(String roomId, String text) async {
    _ensureActive();
    final serverId = _serverIdOf(roomId);
    final content = text.trim();
    if (content.isEmpty) throw const ChatException(ChatFailure.emptyMessage);
    if (content.length > maxMessageLength) {
      throw const ChatException(ChatFailure.invalidInput);
    }
    final message = await _guard(
      () => _service.sendMessage(serverId, content: content),
    );
    if (_rooms[roomId] case final room?) {
      room.merge([message]);
      _emit(room);
    }
  }

  /// 서버에 안 읽은 수·읽음 API가 없다. 읽음 위치를 보낼 곳도, 셀 근거도 없어 아무것도 하지 않는다.
  @override
  void markRead(String roomId, String throughMessageId) => _ensureActive();

  /// 열려 있는([watchRoom]으로 구독 중이고 불러온) 방에서만 결정한다.
  @override
  Future<ChatRoom> decideInquiry(
    String roomId,
    InquiryDecision decision,
  ) async {
    _ensureActive();
    final room = _rooms[roomId];
    if (room == null || room.snapshot() == null) {
      throw const ChatException(ChatFailure.roomMissing);
    }
    if (decision == InquiryDecision.pending) {
      throw const ChatException(ChatFailure.decisionConflict);
    }
    try {
      final message = await _guard(
        () => decision == InquiryDecision.accepted
            ? _service.accept(room.serverId)
            : _service.reject(room.serverId),
      );
      room.merge([message]);
    } on ChatException catch (error) {
      // CHAT_003: 이미 수락·거절한 문의다. 지금 결과를 다시 받아 보여 준다.
      if (error.reason == ChatFailure.decisionConflict && _isOpen(room)) {
        unawaited(_loadDetail(room));
        _refill(room);
      }
      rethrow;
    }
    _emit(room);
    return room.snapshot()!;
  }

  @override
  Future<ConcertMembershipGrant?> membershipGrant(String roomId) async {
    _ensureActive();
    return _rooms[roomId]?.snapshot()?.membershipGrant;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _realtime.dispose();
    final sinks = <MultiStreamController<Object?>>[
      for (final room in _rooms.values) ...room.listeners,
      ..._inboxListeners,
    ];
    _rooms.clear();
    _inboxListeners.clear();
    for (final sink in sinks) {
      sink
        ..addError(_sessionEnded)
        ..close();
    }
  }

  void _ensureActive() {
    if (_disposed) throw _sessionEnded;
  }

  int _serverIdOf(String roomId) =>
      int.tryParse(roomId) ??
      (throw const ChatException(ChatFailure.roomMissing));

  bool _isOpen(_OpenRoom room) =>
      !_disposed && identical(_rooms[room.id], room);

  /// REST 호출 하나. 폐기된 뒤 끝난 호출의 결과·오류는 버리고, 서버 오류는 화면 상태로 바꾼다.
  Future<T> _guard<T>(Future<T> Function() call) async {
    _ensureActive();
    try {
      final result = await call();
      _ensureActive();
      return result;
    } on AppException catch (error) {
      _ensureActive();
      final failure = chatFailureOf(error);
      if (failure == null) rethrow;
      throw ChatException(failure);
    }
  }

  void _enter(_OpenRoom room) {
    room.unsubscribe = _realtime.watch(
      room.id,
      (body) => _onSocketMessage(room, body),
    );
    unawaited(_loadDetail(room));
    _refill(room);
  }

  void _leave(_OpenRoom room) {
    if (!_isOpen(room)) return;
    _rooms.remove(room.id);
    room.unsubscribe?.call();
    // 방에서 주고받은 메시지·결정이 메시지함에 보이게 한다.
    _refreshInbox();
  }

  void _emit(_OpenRoom room) {
    if (!_isOpen(room)) return;
    final snapshot = room.snapshot();
    if (snapshot == null) return;
    room.error = null;
    for (final sink in room.listeners.toList()) {
      sink.add(snapshot);
    }
  }

  void _fail(_OpenRoom room, Object error, StackTrace stack) {
    if (!_isOpen(room)) return;
    room.error = error;
    for (final sink in room.listeners.toList()) {
      sink.addError(error, stack);
    }
  }

  Future<void> _loadDetail(_OpenRoom room) async {
    try {
      final detail = await _guard(() => _service.fetchRoom(room.serverId));
      if (!_isOpen(room)) return;
      room.setDetail(detail);
      _emit(room);
    } on Object catch (error, stack) {
      _fail(room, error, stack);
    }
  }

  /// 토큰이 만료됐을 때 [ChatRealtime]이 부른다. 인증이 필요한 호출이라 인터셉터가 토큰을 재발급한다.
  /// 방 상세를 다시 받으므로 그 사이 바뀐 권한·상태도 반영된다.
  Future<void> _refreshOpenRooms() async {
    final rooms = _rooms.values.toList();
    final details = await Future.wait([
      for (final room in rooms) _guard(() => _service.fetchRoom(room.serverId)),
    ]);
    for (final (index, room) in rooms.indexed) {
      if (!_isOpen(room)) continue;
      room.setDetail(details[index]);
      _emit(room);
    }
  }

  /// 최신 메시지를 다시 받아 빈 곳을 채운다. 처음 들어올 때와 (재)연결될 때 부른다.
  /// 받는 중에 또 부르면 끝난 뒤 한 번 더 받는다.
  void _refill(_OpenRoom room) {
    if (!_isOpen(room)) return;
    if (room.refilling) {
      room.refillAgain = true;
      return;
    }
    room.refilling = true;
    unawaited(() async {
      try {
        do {
          room.refillAgain = false;
          await _fetchLatest(room);
        } while (room.refillAgain && _isOpen(room));
        _emit(room);
      } on Object catch (error, stack) {
        _fail(room, error, stack);
      } finally {
        room.refilling = false;
      }
    }());
  }

  Future<void> _fetchLatest(_OpenRoom room) async {
    final newestKnown = room.messages.lastKey();
    var page = await _guard(
      () => _service.fetchMessages(room.serverId, size: messagePageSize),
    );
    if (!_isOpen(room)) return;
    room.merge(page.messages);
    if (!room.loaded || newestKnown == null) {
      // 처음 받은 쪽이다: 여기서부터 위로 올라가며 더 불러온다.
      room
        ..loaded = true
        ..olderFrom(page);
      return;
    }
    // 끊긴 동안 한 쪽보다 많이 왔으면, 알고 있던 메시지와 이어질 때까지 더 받는다.
    while (page.hasNext &&
        page.nextCursor != null &&
        page.messages.isNotEmpty &&
        page.messages.every((message) => message.messageId > newestKnown)) {
      final before = page.nextCursor;
      page = await _guard(
        () => _service.fetchMessages(
          room.serverId,
          before: before,
          size: messagePageSize,
        ),
      );
      if (!_isOpen(room)) return;
      room.merge(page.messages);
    }
  }

  Future<void> _loadOlder(_OpenRoom room) async {
    final page = await _guard(
      () => _service.fetchMessages(
        room.serverId,
        before: room.olderCursor,
        size: messagePageSize,
      ),
    );
    if (!_isOpen(room)) return;
    room
      ..merge(page.messages)
      ..olderFrom(page);
    _emit(room);
  }

  void _onSocketMessage(_OpenRoom room, String body) {
    if (!_isOpen(room)) return;
    final ChatMessageDto message;
    try {
      message = ChatMessageDto.fromJson(
        jsonDecode(body) as Map<String, dynamic>,
      );
    } on Object {
      // 읽을 수 없는 프레임이다. 기준인 REST로 다시 받는다.
      _refill(room);
      return;
    }
    if (message.chatRoomId != room.serverId) return;
    if (room.messages.containsKey(message.messageId)) return;
    room.merge([message]);
    _emit(room);
  }

  void _refreshInbox() {
    if (_disposed || _inboxListeners.isEmpty) return;
    if (_inboxLoading) {
      _inboxAgain = true;
      return;
    }
    _inboxLoading = true;
    unawaited(() async {
      try {
        List<ChatRoomSummary> rooms;
        do {
          _inboxAgain = false;
          rooms = await _fetchInbox();
        } while (_inboxAgain && !_disposed);
        for (final sink in _inboxListeners.toList()) {
          sink.add(rooms);
        }
      } on Object catch (error, stack) {
        // 폐기된 뒤라면 dispose가 구독자에게 이미 알렸다.
        if (_disposed) return;
        for (final sink in _inboxListeners.toList()) {
          sink.addError(error, stack);
        }
      } finally {
        _inboxLoading = false;
      }
    }());
  }

  Future<List<ChatRoomSummary>> _fetchInbox() async {
    final rooms = <ChatRoomSummary>[];
    for (var page = 1; ; page++) {
      final result = await _guard(
        () => _service.fetchRooms(page: page, size: roomPageSize),
      );
      rooms.addAll(result.content.map(chatRoomSummaryOf));
      if (!result.hasNext || result.content.isEmpty) {
        return List.unmodifiable(rooms);
      }
    }
  }
}

/// 열려 있는 방 하나의 캐시. 메시지는 `messageId` 순서로 한 번씩만 담는다.
class _OpenRoom {
  _OpenRoom(this.id, this.serverId);

  final String id;
  final int serverId;
  final listeners = <MultiStreamController<ChatRoom>>{};
  final messages = SplayTreeMap<int, ChatMessageDto>();
  ChatRoomDetailDto? detail;
  InquiryDecision decision = InquiryDecision.pending;
  ConcertMembershipGrant? grant;

  /// 첫 메시지 쪽을 받았다.
  bool loaded = false;
  int? olderCursor;
  bool hasOlder = false;
  Future<void>? loadingOlder;
  bool refilling = false;
  bool refillAgain = false;
  Object? error;
  void Function()? unsubscribe;

  /// [page] 위로 더 불러올 위치를 기록한다.
  /// 빈 쪽이나 커서 없는 쪽이 더 있다고 해도 끝으로 본다: 같은 요청을 끝없이 반복하지 않는다.
  void olderFrom(ChatMessagePageDto page) {
    olderCursor = page.nextCursor;
    hasOlder =
        page.hasNext && page.nextCursor != null && page.messages.isNotEmpty;
  }

  void setDetail(ChatRoomDetailDto value) {
    detail = value;
    _decide(inquiryDecisionOf(value.inquiryStatus));
  }

  void merge(List<ChatMessageDto> incoming) {
    for (final message in incoming) {
      messages[message.messageId] = message;
      if (message.type == 'SYSTEM') {
        _decide(inquiryDecisionOf(message.systemType));
      }
    }
  }

  /// 확정된 결정은 되돌리지 않는다. 늦게 온 방 상세가 대기 중이라고 해도 유지한다.
  void _decide(InquiryDecision next) {
    if (next != InquiryDecision.pending) decision = next;
  }

  /// 방 상세와 첫 메시지 쪽을 모두 받기 전에는 null.
  ChatRoom? snapshot() {
    final detail = this.detail;
    if (detail == null || !loaded) return null;
    final target = inquiryTargetOf(detail);
    final history = [
      for (final message in messages.values)
        chatMessageOf(message, inquirerName: detail.inquirerBand.name),
    ];
    if (decision == InquiryDecision.accepted && target.concertId.isNotEmpty) {
      grant ??= ConcertMembershipGrant(
        concertId: target.concertId,
        hostTeamId: target.host.id,
        applicantTeamId: target.applicant.id,
      );
    }
    return ChatRoom(
      id: id,
      target: target,
      kind: ChatRoomKind.inquiry,
      messages: history,
      access: ChatRoomAccess(
        canSend: detail.canWrite,
        canDecide: detail.canAnswer && decision == InquiryDecision.pending,
      ),
      decision: decision,
      membershipGrant: decision == InquiryDecision.accepted ? grant : null,
      decisionAfterMessageId: history
          .where((message) => message.kind != ChatMessageKind.text)
          .lastOrNull
          ?.id,
      viewer: ChatViewer(teamIds: {for (final id in detail.myBandIds) '$id'}),
      hasOlder: hasOlder,
    );
  }
}
