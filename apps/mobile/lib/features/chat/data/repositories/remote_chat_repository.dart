import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import '../../../../core/error/app_exception.dart';
import '../../../../core/network/session_expiry.dart';
import '../../models/chat_inbox_item.dart';
import '../../../performances/data/repositories/my_band_membership_repository.dart';
import '../../models/chat_room.dart';
import '../../models/chat_room_summary.dart';
import '../../models/inquiry_decision.dart';
import '../dto/chat_dto.dart';
import '../services/chat_service.dart';
import '../services/chat_socket.dart';
import 'band_inquiry_repository.dart';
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
/// 안 읽은 수는 서버 목록에서 읽는다. 읽음 PATCH가 확인되면 목록을 다시 조회한다.
class RemoteChatRepository implements ChatRepository, BandInquiryRepository {
  RemoteChatRepository({
    required this._service,
    required this._myBands,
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
  final MyBandMembershipRepository _myBands;
  final _bandInquiries = <(int, int), Future<String>>{};
  late final ChatRealtime _realtime;

  /// 메시지 한 쪽 크기 (서버 기본값).
  static const messagePageSize = 30;

  /// 메시지함 한 쪽 크기 (서버 최대값).
  static const roomPageSize = 100;

  /// 메시지 최대 길이 (서버: 1~1000자).
  static const maxMessageLength = 1000;

  static const _sessionEnded = ChatException(ChatFailure.sessionEnded);

  final _rooms = <String, _OpenRoom>{};
  final _inboxes = <ChatInboxTab, _InboxSubscription>{};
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
    return _openInquiry(
      () => _service.createInquiry(recruitPostId: post, bandId: band),
    );
  }

  @override
  Future<List<InquiryBandMembership>> fetchInquiryBands() =>
      _guard(_myBands.fetch);

  @override
  Future<String> createBandInquiry({
    required int targetBandId,
    required int bandId,
  }) async {
    _ensureActive();
    if (targetBandId <= 0) throw const ChatException(ChatFailure.bandMissing);
    if (bandId <= 0) throw const ChatException(ChatFailure.forbidden);
    if (bandId == targetBandId) throw const ChatException(ChatFailure.ownBand);
    final pair = (targetBandId, bandId);
    return _bandInquiries[pair] ??= _openBandInquiry(targetBandId, bandId)
        .whenComplete(() {
          _bandInquiries.remove(pair);
        });
  }

  Future<String> _openBandInquiry(int targetBandId, int bandId) async {
    final bands = await fetchInquiryBands();
    if (bands.any((band) => band.bandId == targetBandId)) {
      throw const ChatException(ChatFailure.ownBand);
    }
    if (!bands.any((band) => band.bandId == bandId && band.isLeader)) {
      throw const ChatException(ChatFailure.forbidden);
    }
    try {
      return await _openInquiry(
        () => _service.createBandInquiry(
          targetBandId: targetBandId,
          bandId: bandId,
        ),
      );
    } on ChatException catch (error) {
      if (error.reason == ChatFailure.ownPost) {
        throw const ChatException(ChatFailure.ownBand);
      }
      rethrow;
    }
  }

  Future<String> _openInquiry(
    Future<InquiryCreatedDto> Function() create,
  ) async {
    InquiryCreatedDto created;
    try {
      created = await _guard(create);
    } on ChatException catch (error) {
      // CHAT_006은 같은 문의가 동시에 생성될 때만 한 번 다시 요청한다.
      if (error.reason != ChatFailure.inquiryBusy) rethrow;
      created = await _guard(create);
    }
    _ensureActive();
    _refreshInbox();
    return '${created.chatRoomId}';
  }

  @override
  Stream<List<ChatRoomSummary>> inbox({ChatInboxTab tab = ChatInboxTab.all}) =>
      Stream<void>.multi((sink) {
            if (_disposed) {
              sink
                ..addError(_sessionEnded)
                ..close();
              return;
            }
            final inbox = _inboxes.putIfAbsent(tab, _InboxSubscription.new);
            inbox.listeners.add(sink);
            sink.onCancel = () {
              inbox.listeners.remove(sink);
              if (inbox.listeners.isEmpty) _inboxes.remove(tab);
            };
            unawaited(_loadInbox(tab, inbox));
          })
          .where((_) => !_disposed)
          .map((_) => _inboxes[tab]!.snapshot)
          .distinct();

  @override
  Future<void> leaveRoom(String roomId) async {
    _ensureActive();
    final serverId = _serverIdOf(roomId);
    await _guard(() => _service.leaveRoom(serverId));
    _refreshInbox();
  }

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
  Future<void> send(String roomId, String text, {String? bandId}) async {
    _ensureActive();
    final serverId = _serverIdOf(roomId);
    final content = text.trim();
    if (content.isEmpty) throw const ChatException(ChatFailure.emptyMessage);
    if (content.length > maxMessageLength) {
      throw const ChatException(ChatFailure.invalidInput);
    }
    final open = _rooms[roomId];
    final detail = open?.detail;
    final band = bandId == null ? null : int.tryParse(bandId);
    if (bandId != null &&
        (band == null ||
            band <= 0 ||
            detail == null ||
            (band != detail.targetBand.bandId &&
                band != detail.inquirerBand.bandId))) {
      throw const ChatException(ChatFailure.invalidInput);
    }
    final ChatMessageDto message;
    try {
      message = await _guard(
        () => _service.sendMessage(serverId, content: content, bandId: band),
      );
    } on ChatException catch (error) {
      if (error.reason == ChatFailure.senderBandRequired && open != null) {
        open.senderBandRequired = true;
        _emit(open);
      }
      rethrow;
    }
    _ensureActive();
    if (_rooms[roomId] case final room? when !room.accessLost) {
      room.merge([message]);
      _emit(room);
    }
    _refreshInbox();
  }

  @override
  void markRead(String roomId, String throughMessageId) {
    _ensureActive();
    final room = _rooms[roomId];
    final id = int.tryParse(throughMessageId);
    if (room == null ||
        room.accessLost ||
        room.read.blocked ||
        id == null ||
        !room.messages.containsKey(id) ||
        !room.read.observe(id)) {
      return;
    }
    // 소켓·전송 응답의 단일 ID는 그 앞에 빠진 메시지가 없다는 증거가 아니다.
    if (id > (room.filledThrough ?? 0)) _refill(room);
    _scheduleRead(room);
  }

  void _scheduleRead(_OpenRoom room) {
    if (room.read.busy ||
        room.read.blocked ||
        room.detail == null ||
        room.read.seen.isEmpty) {
      return;
    }
    room.read.busy = true;
    // 한 프레임에서 여러 행이 노출돼도 한 방에 요청은 하나만 보낸다.
    scheduleMicrotask(() => unawaited(_flushRead(room)));
  }

  Future<void> _flushRead(_OpenRoom room) async {
    try {
      while (_isOpen(room) && !room.accessLost && !room.read.blocked) {
        final target = room.read.nextTarget(room.messages);
        if (target == null) return;
        await _service.markRead(room.serverId, target);
        if (_disposed) return;
        _refreshInbox();
        if (!_isOpen(room) || room.accessLost) return;
        room.read.confirm(target);
      }
    } on AppException catch (error, stack) {
      if (!_isOpen(room) || room.accessLost) return;
      final failure = chatFailureOf(error);
      if (failure == ChatFailure.forbidden ||
          failure == ChatFailure.roomMissing) {
        _fail(room, ChatException(failure!), stack);
      } else if (error is ApiException && error.code == 'CHAT_007') {
        // 현재 방에 속하지 않는 ID: 같은 관찰을 반복 전송하지 않는다.
        room.read.blocked = true;
      }
      // 통신 실패는 확인 위치를 그대로 둔다. 다음 새 노출/재진입 때 재검사한다.
    } on FormatException {
      // 확인할 수 없는 응답은 성공이 아니다.
    } on TypeError {
      // 필수 응답 필드가 없었던 경우도 읽음 위치를 올리지 않는다.
    } finally {
      room.read.busy = false;
    }
  }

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
    if (room.detail?.inquiryStatus == null ||
        decision == InquiryDecision.pending) {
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
    _myBands.dispose();
    _bandInquiries.clear();
    _realtime.dispose();
    final sinks = <MultiStreamController<void>>[
      for (final room in _rooms.values) ...room.listeners,
      for (final inbox in _inboxes.values) ...inbox.listeners,
    ];
    for (final room in _rooms.values) {
      room
        ..messages.clear()
        ..latest = null
        ..detail = null
        ..grant = null;
    }
    _rooms.clear();
    _inboxes.clear();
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
          if (!room.refillAgain) {
            _emit(room);
            _scheduleRead(room);
          }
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
    room.read.recordPage(page);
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
      room.read.recordPage(page, before: before);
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
      room.read.recordPage(page, before: before);
      room.merge(page.messages);
      room.olderFrom(page, before: before);
      _scheduleRead(room);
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
    for (final entry in _inboxes.entries.toList()) {
      unawaited(_loadInbox(entry.key, entry.value));
    }
  }

  Future<void> _loadInbox(ChatInboxTab tab, _InboxSubscription inbox) async {
    if (inbox.loading) {
      inbox.reload = true;
      return;
    }
    inbox.loading = true;
    try {
      do {
        inbox.reload = false;
        try {
          final rooms = await _fetchInbox(tab, inbox);
          if (inbox.reload || inbox.listeners.isEmpty || _disposed) continue;
          inbox.snapshot = rooms;
          for (final sink in inbox.listeners.toList()) {
            sink.add(null);
          }
        } on Object catch (error, stack) {
          if (inbox.reload || _disposed) continue;
          for (final sink in inbox.listeners.toList()) {
            sink.addError(error, stack);
          }
        }
      } while (inbox.reload && inbox.listeners.isNotEmpty && !_disposed);
    } finally {
      inbox.loading = false;
    }
  }

  Future<List<ChatRoomSummary>> _fetchInbox(
    ChatInboxTab tab,
    _InboxSubscription inbox,
  ) async {
    // 전용 공연 채팅 API는 아직 없다.
    if (tab == ChatInboxTab.concert) return const [];
    final rooms = <ChatRoomSummary>[];
    for (var page = 1; ; page++) {
      final result = await _guard(
        () => _service.fetchRooms(
          page: page,
          size: roomPageSize,
          tab: tab.name.toUpperCase(),
        ),
      );
      // 다른 탭으로 이동했거나 목록이 바뀌었다면 오래된 다음 쪽을 요청하지 않는다.
      if (inbox.listeners.isEmpty || inbox.reload) break;
      rooms.addAll(result.content.map(chatRoomSummaryOf));
      if (!result.hasNext || result.content.isEmpty) break;
    }
    return List.unmodifiable(rooms);
  }
}

class _InboxSubscription {
  final listeners = <MultiStreamController<void>>{};
  List<ChatRoomSummary> snapshot = const [];
  bool loading = false;
  bool reload = false;
}

/// 메시지 하나가 아니라 '그 ID까지 전부' 읽음이 되는 PATCH의 방별 진행 상태.
/// REST 페이지로 이웃임이 확인된 메시지만 연결한다. ID 차이가 1일 필요는 없다.
class _RoomReadProgress {
  int _confirmed = 0;
  final seen = <int>{};
  final _predecessor = <int, int>{};
  bool busy = false;
  bool blocked = false;

  bool observe(int id) => id > _confirmed && seen.add(id);

  void confirm(int id) {
    if (id <= _confirmed) return;
    _confirmed = id;
    seen.removeWhere((key) => key <= id);
    _predecessor.removeWhere((key, _) => key <= id);
  }

  void recordPage(ChatMessagePageDto page, {int? before}) {
    var newer = before;
    for (final message in page.messages) {
      final id = message.messageId;
      if (id <= 0 || (newer != null && id >= newer)) return;
      if (newer != null && newer > _confirmed) _predecessor[newer] = id;
      newer = id;
    }
    // before의 직전 쪽 끝 또는 방의 실제 시작을 확인한 경우에만 0과 연결한다.
    if (!page.hasNext && newer != null && newer > _confirmed) {
      _predecessor[newer] = 0;
    }
  }

  int? nextTarget(SplayTreeMap<int, ChatMessageDto> messages) {
    var through = _confirmed;
    for (
      var id = messages.firstKeyAfter(through);
      id != null && seen.contains(id);
      id = messages.firstKeyAfter(through)
    ) {
      final previous = _predecessor[id];
      if (previous == null || previous > through) break;
      through = id;
    }
    return through == _confirmed ? null : through;
  }
}

/// 열려 있는 방 하나의 캐시. 메시지는 `messageId` 순서로 한 번씩만 담는다.
class _OpenRoom {
  _OpenRoom(this.id, this.serverId);

  final String id;
  final int serverId;
  final listeners = <MultiStreamController<void>>{};
  final messages = SplayTreeMap<int, ChatMessageDto>();
  final read = _RoomReadProgress();
  ChatRoomDetailDto? detail;
  InquiryDecision decision = InquiryDecision.pending;
  ConcertMembershipGrant? grant;
  ChatRoom? latest;
  bool accessLost = false;
  bool senderBandRequired = false;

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
    read.confirm(value.myLastReadMessageId ?? 0);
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
  void _decide(InquiryDecision? next) {
    if (next != null && next != InquiryDecision.pending) decision = next;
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
    final postDecision = detail.inquiryStatus == null ? null : decision;
    if (postDecision == InquiryDecision.accepted &&
        target.concertId.isNotEmpty) {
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
        senderBandRequired: senderBandRequired,
        canDecide: detail.canAnswer && postDecision == InquiryDecision.pending,
      ),
      decision: postDecision,
      membershipGrant: postDecision == InquiryDecision.accepted ? grant : null,
      decisionAfterMessageId: history
          .where((message) => message.kind != ChatMessageKind.text)
          .lastOrNull
          ?.id,
      viewer: ChatViewer(teamIds: {for (final id in detail.myBandIds) '$id'}),
      hasOlder: hasOlder,
    );
  }
}
