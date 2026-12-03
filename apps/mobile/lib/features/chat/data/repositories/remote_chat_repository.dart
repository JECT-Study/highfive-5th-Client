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
      onConnected: () {
        for (final room in _rooms.values) {
          if (room.unsubscribe != null) _refill(room);
        }
      },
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
  final _inboxListeners = <MultiStreamController<void>>{};
  List<ChatRoomSummary> _inboxSnapshot = const [];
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
  Stream<List<ChatRoomSummary>> inbox() => Stream<void>.multi((sink) {
    if (_disposed) {
      sink
        ..addError(_sessionEnded)
        ..close();
      return;
    }
    _inboxListeners.add(sink);
    sink.onCancel = () => _inboxListeners.remove(sink);
    _refreshInbox();
  }).where((_) => !_disposed).map((_) => _inboxSnapshot).distinct();

  @override
  Stream<ChatRoom> watchRoom(String roomId) =>
      Stream<void>.multi((sink) {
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
            final room =
                existing ?? (_rooms[roomId] = _OpenRoom(roomId, serverId));
            room.listeners.add(sink);
            sink.onCancel = () {
              room.listeners.remove(sink);
              if (room.listeners.isEmpty) _leave(room);
            };
            if (existing == null) {
              _enter(room);
            } else if (room.error case final error?) {
              sink.addError(error);
            } else if (room.latest != null) {
              sink.add(null);
            }
          })
          .map((_) => _rooms[roomId]?.latest)
          .where((room) => room != null)
          .cast<ChatRoom>()
          .distinct();

  @override
  Future<void> loadOlder(String roomId) {
    _ensureActive();
    final room = _rooms[roomId];
    if (room == null || room.accessLost || !room.hasOlder) {
      return Future.value();
    }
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
    _ensureActive();
    if (_rooms[roomId] case final room? when !room.accessLost) {
      room.merge([message]);
      _emit(room);
    } else {
      _refreshInbox();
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
      _ensureActive();
      if (room.accessLost) throw room.error!;
      room.merge([message]);
    } on ChatException catch (error) {
      // CHAT_003: 이미 수락·거절한 문의다. 지금 결과를 다시 받아 보여 준다.
      if (error.reason == ChatFailure.decisionConflict &&
          _isOpen(room) &&
          !room.accessLost) {
        unawaited(_loadDetail(room));
        _refill(room);
      }
      rethrow;
    }
    if (_isOpen(room)) {
      _emit(room);
    } else {
      _refreshInbox();
    }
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
    _service.dispose();
    _realtime.dispose();
    final sinks = <MultiStreamController<void>>[
      for (final room in _rooms.values) ...room.listeners,
      ..._inboxListeners,
    ];
    for (final room in _rooms.values) {
      room
        ..messages.clear()
        ..latest = null
        ..detail = null
        ..grant = null;
    }
    _rooms.clear();
    _inboxListeners.clear();
    _inboxSnapshot = const [];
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
    if (!_isOpen(room) || room.accessLost) return;
    final snapshot = room.snapshot();
    if (snapshot == null) return;
    room
      ..error = null
      ..latest = snapshot;
    // Paused subscriptions hold signals, never chat data from this session.
    for (final sink in room.listeners.toList()) {
      sink.add(null);
    }
  }

  void _fail(_OpenRoom room, Object error, StackTrace stack) {
    if (!_isOpen(room) || room.accessLost) return;
    if (_accessLost(error)) {
      room.unsubscribe?.call();
      room
        ..accessLost = true
        ..unsubscribe = null
        ..detail = null
        ..latest = null
        ..grant = null
        ..messages.clear();
    }
    room.error = error;
    for (final sink in room.listeners.toList()) {
      sink.addError(error, stack);
    }
  }

  static bool _accessLost(Object error) =>
      error is ChatException &&
      (error.reason == ChatFailure.forbidden ||
          error.reason == ChatFailure.roomMissing);

  Future<void> _loadDetail(_OpenRoom room) async {
    try {
      final detail = await _guard(() => _service.fetchRoom(room.serverId));
      // 상세 조회가 시작된 뒤 권한을 잃었으면 이 구독에서는 다시 열지 않는다.
      if (!_isOpen(room) || room.accessLost) return;
      room.setDetail(detail);
      room.unsubscribe ??= _realtime.watch(
        room.id,
        (body) => _onSocketMessage(room, body),
      );
      _emit(room);
    } on Object catch (error, stack) {
      _fail(room, error, stack);
    }
  }

  /// 토큰이 만료됐을 때 [ChatRealtime]이 부른다. 인증이 필요한 호출이라 인터셉터가 토큰을 재발급한다.
  /// 방 상세를 다시 받으므로 그 사이 바뀐 권한·상태도 반영된다.
  Future<void> _refreshOpenRooms() async {
    final rooms = _rooms.values.where((room) => room.unsubscribe != null);
    await Future.wait(rooms.map(_refreshRoom));
  }

  Future<void> _refreshRoom(_OpenRoom room) async {
    try {
      final detail = await _guard(() => _service.fetchRoom(room.serverId));
      if (!_isOpen(room) || room.unsubscribe == null) return;
      room.setDetail(detail);
      _emit(room);
    } on Object catch (error, stack) {
      if (!_accessLost(error)) rethrow;
      _fail(room, error, stack);
    }
  }

  /// 최신 메시지를 다시 받아 빈 곳을 채운다. 처음 들어올 때와 (재)연결될 때 부른다.
  /// 받는 중에 또 부르면 끝난 뒤 한 번 더 받는다.
  void _refill(_OpenRoom room) {
    if (!_isOpen(room) || room.accessLost) return;
    if (room.refilling) {
      room.refillAgain = true;
      return;
    }
    room.refilling = true;
    unawaited(() async {
      do {
        room.refillAgain = false;
        try {
          await _fetchLatest(room);
          if (!room.refillAgain) _emit(room);
        } on Object catch (error, stack) {
          if (!room.refillAgain) _fail(room, error, stack);
        }
      } while (room.refillAgain && _isOpen(room) && !room.accessLost);
      room.refilling = false;
    }());
  }

  Future<void> _fetchLatest(_OpenRoom room) async {
    final filledThrough = room.filledThrough;
    var page = await _guard(
      () => _service.fetchMessages(room.serverId, size: messagePageSize),
    );
    if (!_isOpen(room) || room.accessLost) return;
    final incoming = [...page.messages];
    if (!room.loaded) {
      // 처음 받은 쪽이다: 여기서부터 위로 올라가며 더 불러온다.
      room
        ..merge(incoming)
        ..loaded = true
        ..filledThrough = page.messages.firstOrNull?.messageId
        ..olderFrom(page);
      return;
    }
    // 실시간·전송 응답으로 먼저 본 최신 메시지는 빈틈 없는 조회 기준이 아니다.
    int? previousCursor;
    while (page.hasNext &&
        page.nextCursor != null &&
        page.messages.isNotEmpty &&
        page.messages.every(
          (message) =>
              filledThrough == null || message.messageId > filledThrough,
        )) {
      final before = page.nextCursor!;
      if (previousCursor != null && before >= previousCursor) {
        throw const FormatException('메시지 커서가 이전으로 이동하지 않음');
      }
      previousCursor = before;
      page = await _guard(
        () => _service.fetchMessages(
          room.serverId,
          before: before,
          size: messagePageSize,
        ),
      );
      if (!_isOpen(room) || room.accessLost) return;
      incoming.addAll(page.messages);
    }
    // 모든 쪽을 성공적으로 읽은 뒤에만 다음 재연결의 기준을 앞으로 옮긴다.
    room.merge(incoming);
    if (incoming.firstOrNull?.messageId case final newest?
        when filledThrough == null || newest > filledThrough) {
      room.filledThrough = newest;
    }
  }

  Future<void> _loadOlder(_OpenRoom room) async {
    final before = room.olderCursor;
    try {
      final page = await _guard(
        () => _service.fetchMessages(
          room.serverId,
          before: before,
          size: messagePageSize,
        ),
      );
      if (!_isOpen(room) || room.accessLost) return;
      room.merge(page.messages);
      room.olderFrom(page, before: before);
      _emit(room);
    } on ChatException catch (error, stack) {
      if (_accessLost(error)) _fail(room, error, stack);
      rethrow;
    }
  }

  void _onSocketMessage(_OpenRoom room, String body) {
    if (!_isOpen(room) || room.accessLost) return;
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
        if (_disposed) return;
        _inboxSnapshot = rooms;
        for (final sink in _inboxListeners.toList()) {
          sink.add(null);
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
  final listeners = <MultiStreamController<void>>{};
  final messages = SplayTreeMap<int, ChatMessageDto>();
  ChatRoomDetailDto? detail;
  InquiryDecision decision = InquiryDecision.pending;
  ConcertMembershipGrant? grant;
  ChatRoom? latest;
  bool accessLost = false;

  /// 첫 메시지 쪽을 받았다.
  bool loaded = false;
  int? filledThrough;
  int? olderCursor;
  bool hasOlder = false;
  Future<void>? loadingOlder;
  bool refilling = false;
  bool refillAgain = false;
  Object? error;
  void Function()? unsubscribe;

  /// [page] 위로 더 불러올 위치를 기록한다.
  /// 빈 쪽이나 커서 없는 쪽이 더 있다고 해도 끝으로 본다: 같은 요청을 끝없이 반복하지 않는다.
  void olderFrom(ChatMessagePageDto page, {int? before}) {
    final next = page.nextCursor;
    olderCursor = next;
    hasOlder =
        page.hasNext &&
        next != null &&
        (before == null || next < before) &&
        page.messages.isNotEmpty;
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
