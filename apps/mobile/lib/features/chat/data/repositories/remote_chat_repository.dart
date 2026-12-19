import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:math' show max;

import '../../../../core/error/app_exception.dart';
import '../../../../core/network/session_expiry.dart';
import '../../models/chat_inbox_item.dart';
import '../../../performances/data/repositories/my_band_membership_repository.dart';
import '../../models/chat_room.dart';
import '../../models/chat_report_reason.dart';
import '../../models/chat_room_summary.dart';
import '../../models/inquiry_decision.dart';
import '../dto/chat_dto.dart';
import '../services/chat_service.dart';
import '../services/chat_socket.dart';
import 'band_inquiry_repository.dart';
import 'chat_dto_mapper.dart';
import 'chat_realtime.dart';
import 'chat_repository.dart';

class _BandInquiryCancelled implements Exception {
  const _BandInquiryCancelled();
}

/// 실서버 채팅 저장소 (docs/api/chat.md). 로그인 세션마다 하나 만들고 세션이 끝나면 [dispose]한다.
///
/// - 조회·보내기·수락·거절은 REST, 새 메시지는 열려 있는 방의 WebSocket 구독으로 받는다.
/// - 내가 보낸 메시지도 구독으로 한 번 더 오므로 `messageId`로 한 번만 담는다.
/// - 연결될 때마다 REST로 최신 메시지를 다시 받아 끊긴 동안의 빈 곳을 채운다.
/// - 폐기된 뒤 도착한 이전 세션의 응답은 버린다.
///
/// 안 읽은 수는 서버 목록에서 읽는다. 읽음 PATCH가 확인되면 목록을 다시 조회한다.
class RemoteChatRepository
    implements
        ChatRepository,
        BandInquiryRepository,
        ConcertChatLookup,
        ChatActivityRefresh {
  RemoteChatRepository({
    required this._service,
    required this._myBands,
    this._viewerUserId,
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
        final reconnecting = _hasConnected;
        _hasConnected = true;
        for (final room in _rooms.values) {
          if (room.unsubscribe != null) {
            unawaited(_syncConnectedRoom(room, reconnecting: reconnecting));
          }
        }
      },
      delay: delay,
    );
  }

  final ChatService _service;
  final MyBandMembershipRepository _myBands;
  final String? _viewerUserId;
  Future<List<InquiryBandMembership>>? _checkingInquiryBands;
  final _bandInquiries = <(int, int), Future<String?>>{};
  late final ChatRealtime _realtime;

  /// 메시지 한 쪽 크기 (서버 기본값).
  static const messagePageSize = 30;

  static const _concertReadInterval = Duration(seconds: 2);

  /// 메시지함 한 쪽 크기 (서버 최대값).
  static const roomPageSize = 100;

  /// 메시지 최대 길이 (서버: 1~1000자).
  static const maxMessageLength = 1000;

  static const _sessionEnded = ChatException(ChatFailure.sessionEnded);

  final _rooms = <String, _OpenRoom>{};
  final _inboxes = <ChatInboxTab, _InboxSubscription>{};
  bool _disposed = false;
  bool _hasConnected = false;
  int _roleRevision = 0;

  @override
  int get roleRevision {
    _ensureActive();
    return _roleRevision;
  }

  @override
  Future<String> findConcertRoom(int concertId) async {
    _ensureActive();
    if (concertId <= 0) throw const ChatException(ChatFailure.concertMissing);
    final detail = await _guard(() => _service.fetchConcertRoom(concertId));
    if (detail.type != 'CONCERT' ||
        detail.concertId != concertId ||
        detail.chatRoomId <= 0) {
      throw const FormatException('요청한 공연의 채팅방이 아닙니다.');
    }
    return '${detail.chatRoomId}';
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
  Future<String?> createBandInquiry({
    required int targetBandId,
    required int bandId,
    bool requireSingleLeader = false,
    bool Function()? canSubmit,
  }) async {
    _ensureActive();
    if (targetBandId <= 0) throw const ChatException(ChatFailure.bandMissing);
    if (bandId <= 0) throw const ChatException(ChatFailure.forbidden);
    if (bandId == targetBandId) throw const ChatException(ChatFailure.ownBand);
    // 동시에 열린 화면은 조회만 공유하고, 각각의 선택과 취소 여부는 따로 확인한다.
    final bands = await (_checkingInquiryBands ??= fetchInquiryBands()
        .whenComplete(() => _checkingInquiryBands = null));
    if (canSubmit?.call() == false) return null;
    if (bands.any((band) => band.bandId == targetBandId)) {
      throw const ChatException(ChatFailure.ownBand);
    }
    final leaders = bands.where((band) => band.isLeader);
    if (requireSingleLeader && leaders.length > 1) {
      throw BandInquirySelectionRequired(bands);
    }
    if (!leaders.any((band) => band.bandId == bandId)) {
      throw const ChatException(ChatFailure.forbidden);
    }
    final pair = (targetBandId, bandId);
    return _bandInquiries[pair] ??=
        _sendBandInquiry(targetBandId, bandId, canSubmit).whenComplete(() {
          _bandInquiries.remove(pair);
        });
  }

  Future<String?> _sendBandInquiry(
    int targetBandId,
    int bandId,
    bool Function()? canSubmit,
  ) async {
    try {
      return await _openInquiry(() {
        // 충돌 응답 뒤의 재시도도 화면을 떠났으면 보내지 않는다.
        if (canSubmit?.call() == false) throw const _BandInquiryCancelled();
        return _service.createBandInquiry(
          targetBandId: targetBandId,
          bandId: bandId,
        );
      });
    } on _BandInquiryCancelled {
      return null;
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
    final room = _rooms[roomId];
    try {
      await _guard(() => _service.leaveRoom(serverId));
    } on ChatException catch (error) {
      if (error.reason == ChatFailure.concertNotEnded) {
        _refreshInbox();
        if (room != null && _isOpen(room)) unawaited(_loadDetail(room));
      }
      rethrow;
    }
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
                existing ??
                (_rooms[roomId] = _OpenRoom(roomId, serverId, _viewerUserId));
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
      throw const ChatException(ChatFailure.messageTooLong);
    }
    final open = _rooms[roomId];
    final detail = open?.detail;
    if (open != null &&
        (open.accessLost ||
            open.permissionsPending ||
            open.checkingSendAccess ||
            detail?.canWrite == false)) {
      throw const ChatException(ChatFailure.forbidden);
    }
    final ChatMessageDto message;
    try {
      message = await _guard(
        () => _service.sendMessage(serverId, content: content),
      );
    } on ChatException catch (error) {
      if (open != null && _isOpen(open) && !open.accessLost) {
        if (error.reason == ChatFailure.counterpartLeft) {
          // CHAT_014: 상세를 다시 받아 `counterpartLeft`로 입력창을 막는다.
          await _loadDetail(open);
        } else if (error.reason == ChatFailure.forbidden) {
          // 거절돼도 이 계정의 방 작성 권한은 남아 있을 수 있다.
          // 새 전송은 막고 상세에서 역할 변경이 확인될 때 초안을 폐기한다.
          open.checkingSendAccess = true;
          try {
            await _loadDetail(open);
          } finally {
            open.checkingSendAccess = false;
          }
        } else if (error.reason == ChatFailure.roomMissing) {
          _fail(open, error, StackTrace.current);
        }
      }
      rethrow;
    }
    _ensureActive();
    if (message.chatRoomId != serverId ||
        message.messageId <= 0 ||
        message.type != 'TEXT' ||
        (message.content?.trim().isEmpty ?? true)) {
      throw const FormatException('보낸 메시지를 확인할 수 없습니다.');
    }
    final current = _rooms[roomId];
    if (current != null && !current.accessLost) {
      if (identical(current, open)) {
        current.merge([message]);
        _emit(current);
      } else if (!current.messages.containsKey(message.messageId)) {
        // 전송 중 다시 연 방은 저장 직전의 빈 목록을 받았을 수 있다.
        // 옛 화면의 응답을 넘기지 않고 새 구독의 권한으로 저장 결과만 다시 읽는다.
        _refill(current);
      }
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
    if (room.detail?.type != 'CONCERT' && id > (room.filledThrough ?? 0)) {
      _refill(room);
    }
    _scheduleRead(room);
  }

  void _scheduleRead(_OpenRoom room) {
    if (_disposed ||
        room.accessLost ||
        room.read.cooldown != null ||
        room.read.busy ||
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
    final concert = room.detail?.type == 'CONCERT';
    try {
      // 공연방을 닫아도 마지막으로 실제 확인한 위치는 현재 세션에서 전송한다.
      while (!_disposed &&
          (concert || _isOpen(room)) &&
          !room.accessLost &&
          !room.read.blocked &&
          room.read.cooldown == null) {
        final target = concert
            ? room.read.pendingConcertTarget
            : room.read.nextTarget(room.messages);
        if (target == null) return;
        if (concert) {
          room.read.lastConcertAttempt = target;
          if (_isOpen(room)) {
            room.read.cooldown = Timer(_concertReadInterval, () {
              room.read.cooldown = null;
              _scheduleRead(room);
            });
          }
        }
        await _service.markRead(room.serverId, target);
        if (_disposed) return;
        _refreshInbox();
        room.read.confirm(target);
      }
    } on AppException catch (error, stack) {
      if (_disposed || room.accessLost) return;
      final failure = chatFailureOf(error);
      if (failure == ChatFailure.forbidden ||
          failure == ChatFailure.roomMissing) {
        room.read.blocked = true;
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
      if (concert && room.read.pendingConcertTarget != null) {
        _scheduleRead(room);
      }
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
    if (room == null || room.snapshot(_roleRevision) == null) {
      throw const ChatException(ChatFailure.roomMissing);
    }
    if (room.detail?.inquiryStatus == null ||
        decision == InquiryDecision.pending) {
      throw const ChatException(ChatFailure.decisionConflict);
    }
    if (room.permissionsPending) {
      throw const ChatException(ChatFailure.forbidden);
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
      } else if (error.reason == ChatFailure.counterpartLeft &&
          _isOpen(room) &&
          !room.accessLost) {
        unawaited(_loadDetail(room));
      } else if (error.reason == ChatFailure.forbidden &&
          _isOpen(room) &&
          !room.accessLost) {
        _withholdPermissions(room);
        unawaited(_loadDetail(room));
      }
      rethrow;
    }
    if (_isOpen(room)) {
      _emit(room);
    } else {
      _refreshInbox();
    }
    return room.snapshot(_roleRevision)!;
  }

  @override
  Future<ConcertMembershipGrant?> membershipGrant(String roomId) async {
    _ensureActive();
    return _rooms[roomId]?.snapshot(_roleRevision)?.membershipGrant;
  }

  @override
  Future<void> report(
    String roomId,
    ChatReportReason reason, {
    String? detail,
  }) async {
    _ensureActive();
    final serverId = _serverIdOf(roomId);
    final prepared = reason.prepareDetail(detail);
    if (prepared.failure case final failure?) {
      throw ChatException(failure);
    }
    await _guard(
      () => _service.report(
        serverId,
        reason: chatReportReasonCode(reason),
        detail: prepared.detail,
      ),
    );
  }

  @override
  Future<void> block(String roomId) async {
    _ensureActive();
    final serverId = _serverIdOf(roomId);
    final room = _rooms[roomId];
    if (room != null && room.blockTarget == null) {
      throw const ChatException(ChatFailure.notBlockable);
    }
    await _guard(() => _service.block(serverId));
    _refreshInbox();
  }

  @override
  Future<void> setMuted(String roomId, bool muted) async {
    _ensureActive();
    final serverId = _serverIdOf(roomId);
    await _guard(() => _service.setNotification(serverId, muted: muted));
    final room = _rooms[roomId];
    if (room != null && _isOpen(room) && !room.accessLost) {
      room.muted = muted;
      _emit(room);
    }
    _refreshInbox();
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
      room.read.cancelCooldown();
      room
        ..messages.clear()
        ..latest = null
        ..detail = null
        ..blockTarget = null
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
    room.read.cancelCooldown();
    if (room.detail?.type == 'CONCERT') _scheduleRead(room);
    room.unsubscribe?.call();
    // 방에서 주고받은 메시지·결정이 메시지함에 보이게 한다.
    _refreshInbox();
  }

  void _emit(_OpenRoom room) {
    if (!_isOpen(room) || room.accessLost) return;
    // 수신 메시지가 권한 재조회 실패와 화면의 재시도 동작을 지우면 안 된다.
    if (room.permissionsPending && room.error != null) return;
    final snapshot = room.snapshot(_roleRevision);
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
      room.read.cancelCooldown();
      room.unsubscribe?.call();
      room
        ..accessLost = true
        ..unsubscribe = null
        ..detail = null
        ..blockTarget = null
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

  Future<void> _syncConnectedRoom(
    _OpenRoom room, {
    required bool reconnecting,
  }) async {
    if (reconnecting) {
      await _loadDetail(room, notify: false);
      if (room.permissionsPending) return;
    }
    _refill(room);
  }

  // 이전 화면이나 밴드 선택 시트에서 잡아 둔 쓰기 권한을 폐기한다.
  // roleRevision은 세션 전체 값이므로 다른 열린 방도 최신 번호로 내보낸다.
  void _advanceRevision(_OpenRoom changedRoom) {
    _roleRevision++;
    for (final room in _rooms.values) {
      if (!identical(room, changedRoom) && room.error == null) _emit(room);
    }
  }

  void _withholdPermissions(_OpenRoom room, {bool notify = true}) {
    room.permissionsPending = true;
    _advanceRevision(room);
    if (notify) _emit(room);
  }

  Future<void> _loadDetail(
    _OpenRoom room, {
    bool notify = true,
    bool refreshingToken = false,
  }) async {
    final request = ++room.detailRequest;
    try {
      final detail = await _guard(() => _service.fetchRoom(room.serverId));
      if (!_isOpen(room) || room.accessLost || request != room.detailRequest) {
        return;
      }
      if (detail.chatRoomId != room.serverId) {
        throw const FormatException('요청한 채팅방의 상세가 아닙니다.');
      }
      final previous = room.detail;
      final accessChanged =
          previous != null &&
          (previous.canWrite != detail.canWrite ||
              previous.myBandIds.length != detail.myBandIds.length ||
              !detail.myBandIds.every(previous.myBandIds.contains));
      if (accessChanged && !room.permissionsPending) {
        _advanceRevision(room);
      }
      final recovered = room.permissionsPending;
      room.permissionsPending = false;
      room.setDetail(detail);
      room.unsubscribe ??= _realtime.watch(
        room.id,
        (body) => _onSocketMessage(room, body),
      );
      if (notify || accessChanged || recovered) _emit(room);
    } on Object catch (error, stack) {
      if (!_isOpen(room) || room.accessLost || request != room.detailRequest) {
        return;
      }
      if (refreshingToken && !_accessLost(error)) rethrow;
      room.permissionsPending = true;
      _fail(room, error, stack);
    }
  }

  /// 토큰이 만료됐을 때 [ChatRealtime]이 부른다. 인증이 필요한 호출이라 인터셉터가 토큰을 재발급한다.
  /// 방 상세를 다시 받으므로 그 사이 바뀐 권한·상태도 반영된다.
  Future<void> _refreshOpenRooms() async {
    final rooms = _rooms.values.where((room) => room.unsubscribe != null);
    await Future.wait(
      rooms.map((room) => _loadDetail(room, refreshingToken: true)),
    );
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
      _mergeLatest(room, incoming);
      room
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
    _mergeLatest(room, incoming);
    if (incoming.firstOrNull?.messageId case final newest?
        when filledThrough == null || newest > filledThrough) {
      room.filledThrough = newest;
    }
  }

  // REST 보충과 실시간 구독이 같은 안내를 받아도 권한은 한 번만 다시 조회한다.
  void _mergeLatest(_OpenRoom room, List<ChatMessageDto> incoming) {
    final handovers = incoming
        .where(
          (message) =>
              message.type == 'SYSTEM' &&
              message.systemType == 'LEADER_CHANGED' &&
              !room.messages.containsKey(message.messageId),
        )
        .toList();
    room.merge(incoming);
    if (handovers.isEmpty) return;
    // 상대 팀의 대표가 바뀌면 내 발신 권한은 유지해도 이전 차단 대상은 즉시 폐기한다.
    room.blockTarget = null;
    final myBands = room.detail?.myBandIds;
    if (room.latest == null) {
      room.permissionsPending = true;
    } else if (handovers.any(
      (message) =>
          message.subjectBandId == null ||
          myBands == null ||
          myBands.contains(message.subjectBandId),
    )) {
      _withholdPermissions(room, notify: false);
    }
    unawaited(_loadDetail(room));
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
    _mergeLatest(room, [message]);
    _emit(room);
  }

  @override
  void refreshOpenChats({int? roomId}) {
    if (_disposed) return;
    _refreshInbox();
    // 방 생성 알림을 먼저 열면 첫 전송이 소켓 구독보다 빨리 끝날 수 있다.
    // 푸시 본문을 메시지로 사용하지 않고, 비어 있는 방의 내역만 재확인한다.
    for (final room in _rooms.values) {
      if (roomId != null && room.serverId != roomId) continue;
      if (room.messages.isEmpty && room.error == null) _refill(room);
    }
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
  Timer? cooldown;
  int lastConcertAttempt = 0;

  int? get pendingConcertTarget {
    if (seen.isEmpty) return null;
    final highest = seen.reduce(max);
    return highest > lastConcertAttempt ? highest : null;
  }

  void cancelCooldown() {
    cooldown?.cancel();
    cooldown = null;
  }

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
  _OpenRoom(this.id, this.serverId, this.viewerUserId);

  final String id;
  final int serverId;
  final String? viewerUserId;
  final listeners = <MultiStreamController<void>>{};
  final messages = SplayTreeMap<int, ChatMessageDto>();
  final read = _RoomReadProgress();
  ChatRoomDetailDto? detail;
  ChatBlockTarget? blockTarget;
  InquiryDecision decision = InquiryDecision.pending;
  ConcertMembershipGrant? grant;
  ChatRoom? latest;
  bool accessLost = false;
  bool permissionsPending = false;
  bool checkingSendAccess = false;
  int detailRequest = 0;

  /// 방 상세의 `muted`. 알림 설정을 바꾸면 상세를 다시 받기 전에도 바로 반영한다.
  bool muted = false;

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
    blockTarget = chatRoomKindOf(value.type) == ChatRoomKind.inquiry
        ? chatBlockTargetOf(value.blockTarget)
        : null;
    muted = value.muted ?? false;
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
  ChatRoom? snapshot(int roleRevision) {
    final detail = this.detail;
    if (detail == null || !loaded) return null;
    final target = inquiryTargetOf(detail);
    final kind = chatRoomKindOf(detail.type);
    final teams = chatTeamsOf(detail);
    final history = [
      for (final message in messages.values)
        chatMessageOf(
          message,
          inquirerName: detail.inquirerBand?.name,
          concertTeams: kind == ChatRoomKind.performance ? teams : const [],
        ),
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
      kind: kind,
      teams: teams,
      messages: history,
      access: ChatRoomAccess(
        canSend: !permissionsPending && detail.canWrite,
        roleRevision: roleRevision,
        canLeave: chatCanLeave(detail.type, detail.canLeave),
        canDecide:
            !permissionsPending &&
            detail.canAnswer &&
            postDecision == InquiryDecision.pending,
      ),
      decision: postDecision,
      membershipGrant: postDecision == InquiryDecision.accepted ? grant : null,
      decisionAfterMessageId: history
          .where(
            (message) =>
                message.kind == ChatMessageKind.invitation ||
                message.kind == ChatMessageKind.rejection,
          )
          .lastOrNull
          ?.id,
      viewer: ChatViewer(
        teamIds: {for (final id in detail.myBandIds) '$id'},
        userId: viewerUserId,
      ),
      hasOlder: hasOlder,
      blockTarget: blockTarget,
      muted: muted,
      counterpartLeft:
          kind == ChatRoomKind.inquiry && (detail.counterpartLeft ?? false),
    );
  }
}
