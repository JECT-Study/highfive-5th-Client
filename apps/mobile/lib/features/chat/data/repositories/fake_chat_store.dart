import 'dart:async';

import '../../models/chat_inbox_item.dart';
import '../../models/chat_report_reason.dart';
import '../../models/chat_room.dart';
import '../../models/chat_room_summary.dart';
import '../../models/chat_read_cursor.dart';
import '../../models/inquiry_decision.dart';
import 'chat_repository.dart';

/// 네트워크·영속 저장 없이 한 로그인 동안만 쓰는 fake 저장소 (테스트·dev 데모).
/// 두 팀의 독립 핸들이 같은 메시지 스트림을 관찰한다.
/// 공연 채팅방·안 읽은 수·대표자 변경 안내는 서버 API가 없어 여기에만 있다.
class FakeChatStore {
  /// [posts]는 [ChatRepository.createInquiry]가 문의할 수 있는 공고다.
  FakeChatStore({
    required List<ChatActor> actors,
    List<InquiryTarget> posts = const [],
    DateTime Function()? clock,
  }) : _actors = {for (final actor in actors) actor.id: actor},
       _posts = {for (final post in posts) post.postId: post},
       _clock = clock ?? DateTime.now;

  final Map<String, ChatActor> _actors;
  final Map<String, InquiryTarget> _posts;
  final DateTime Function() _clock;
  final _targets = <String, InquiryTarget>{};
  final _roomIds = <(String, String, String), String>{};
  final _messages = <String, List<ChatMessage>>{};
  final _hiddenByRoom = <String, Set<String>>{};
  final _mutedByRoom = <String, Set<String>>{};
  final _readCursors = <String, ChatReadCursor>{};
  final _decisions = <String, InquiryDecision>{};
  final _decisionAnchors = <String, String?>{};
  final _grants = <(String, String), ConcertMembershipGrant>{};
  final _performanceTargets = <String, InquiryTarget>{};
  final _acceptedTeams = <(String, String), InquiryTeam>{};
  final _joins = <String, List<ConcertTeamJoin>>{};
  final _updates = StreamController<void>.broadcast(sync: true);
  final _handles = <FakeChatRepository>{};
  bool _disposed = false;
  int _messageSequence = 0;

  List<ChatActor> get actors {
    if (_disposed) throw const ChatException(ChatFailure.sessionEnded);
    return List.unmodifiable(_actors.values);
  }

  FakeChatRepository bind(String actorId) {
    if (_disposed) throw const ChatException(ChatFailure.sessionEnded);
    if (!_actors.containsKey(actorId)) {
      throw const ChatException(ChatFailure.forbidden);
    }
    final handle = FakeChatRepository._(this, actorId);
    _handles.add(handle);
    return handle;
  }

  /// 명세 없음: 인증 dev demo 또는 향후 검증된 밴드 이벤트의 수신 경계.
  /// 토큰이나 화면의 과거 역할을 신뢰하지 않고 현재 roster에서 검증한다.
  void applyLeaderHandover({
    required String previousLeaderId,
    required String nextLeaderId,
    required int expectedRevision,
  }) {
    (ChatActor, ChatActor) validate() {
      if (_disposed) throw const ChatException(ChatFailure.sessionEnded);
      final previous = _actors[previousLeaderId];
      final next = _actors[nextLeaderId];
      if (previous == null ||
          next == null ||
          previous.id == next.id ||
          previous.teamId != next.teamId ||
          previous.role != ChatRole.leader ||
          previous.roleRevision != expectedRevision ||
          next.role != ChatRole.member) {
        throw const ChatException(ChatFailure.forbidden);
      }
      return (previous, next);
    }

    validate();
    final at = _clock();
    final (previous, next) = validate();
    // await 없는 한 변경: 두 역할과 관련 방의 안내가 함께 관찰된다.
    _actors[previous.id] = ChatActor(
      id: previous.id,
      teamId: previous.teamId,
      name: previous.name,
      role: ChatRole.member,
      roleRevision: previous.roleRevision + 1,
    );
    _actors[next.id] = ChatActor(
      id: next.id,
      teamId: next.teamId,
      name: next.name,
      role: ChatRole.leader,
      roleRevision: next.roleRevision + 1,
    );
    for (final entry in {..._targets, ..._performanceTargets}.entries) {
      final target = entry.value;
      final involved =
          target.host.id == next.teamId ||
          (_performanceTargets.containsKey(entry.key)
              ? _grants.containsKey((target.concertId, next.teamId))
              : target.applicant.id == next.teamId);
      if (!involved) continue;
      _messages[entry.key]!.add(
        ChatMessage(
          id: 'fake-message-${++_messageSequence}',
          authorId: next.id,
          authorName: next.name,
          teamId: next.teamId,
          text: '대표자가 ${next.name}님으로 변경되었습니다.',
          sentAt: at,
          kind: ChatMessageKind.handover,
        ),
      );
      _hiddenByRoom.remove(entry.key);
    }
    _updates.add(null);
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final handle in _handles.toList()) {
      handle.dispose();
    }
    _actors.clear();
    _posts.clear();
    _targets.clear();
    _roomIds.clear();
    _messages.clear();
    _hiddenByRoom.clear();
    _mutedByRoom.clear();
    _readCursors.clear();
    _decisions.clear();
    _decisionAnchors.clear();
    _grants.clear();
    _performanceTargets.clear();
    _acceptedTeams.clear();
    _joins.clear();
    unawaited(_updates.close());
  }
}

/// 한 actor에 묶인 fake 핸들. [actor]·[openInquiry]·[rooms]는 서버 계약에 없는 fake 전용이다.
class FakeChatRepository implements ChatRepository {
  FakeChatRepository._(this._store, this._actorId);
  final FakeChatStore _store;
  final String _actorId;
  final _subscriptions = <void Function()>{};
  bool _disposed = false;

  /// 인증과 독립적인 fake 신원.
  ChatActor get actor {
    if (_disposed || _store._disposed) {
      throw const ChatException(ChatFailure.sessionEnded);
    }
    return _store._actors[_actorId]!;
  }

  @override
  int get roleRevision => actor.roleRevision;

  ChatRoom _room(String id) {
    final current = actor;
    final performance = _store._performanceTargets[id];
    final target = performance ?? _store._targets[id];
    if (target == null) throw const ChatException(ChatFailure.roomMissing);
    final teams = performance == null
        ? [target.host, target.applicant]
        : [
            target.host,
            for (final grant in _store._grants.values)
              if (grant.concertId == target.concertId &&
                  grant.hostTeamId == target.host.id)
                _store._acceptedTeams[(
                  grant.concertId,
                  grant.applicantTeamId,
                )]!,
          ];
    if (!teams.any((team) => team.id == current.teamId)) {
      throw const ChatException(ChatFailure.forbidden);
    }
    return ChatRoom(
      id: id,
      target: target,
      kind: performance == null
          ? ChatRoomKind.inquiry
          : ChatRoomKind.performance,
      teams: teams,
      participants: [
        if (performance != null)
          for (final member in _store._actors.values)
            if (teams.any((team) => team.id == member.teamId)) member,
      ],
      joins: performance == null ? const [] : _store._joins[id] ?? const [],
      messages: _store._messages[id]!,
      viewer: ChatViewer(userId: current.id, teamIds: {current.teamId}),
      unreadCount: (_store._readCursors[current.id] ?? ChatReadCursor())
          .unreadCount(id, [
            for (final message in _store._messages[id]!)
              (id: message.id, authorId: message.authorId),
          ], current.id),
      decision: _store._decisions[id] ?? InquiryDecision.pending,
      muted: _store._mutedByRoom[id]?.contains(current.id) ?? false,
      decisionAfterMessageId: _store._decisionAnchors[id],
      membershipGrant:
          performance == null &&
              _store._decisions[id] == InquiryDecision.accepted
          ? _store._grants[(target.concertId, target.applicant.id)]
          : null,
      access: ChatRoomAccess(
        roleRevision: current.roleRevision,
        canSend: current.role == ChatRole.leader,
        canDecide:
            performance == null &&
            current.role == ChatRole.leader &&
            current.teamId == target.host.id &&
            (_store._decisions[id] ?? InquiryDecision.pending) ==
                InquiryDecision.pending,
      ),
    );
  }

  @override
  Future<String> createInquiry({
    required String recruitPostId,
    required String bandId,
  }) async {
    final current = actor;
    final post = _store._posts[recruitPostId];
    if (post == null) throw const ChatException(ChatFailure.postMissing);
    if (bandId == post.host.id) throw const ChatException(ChatFailure.ownPost);
    if (bandId != current.teamId) {
      throw const ChatException(ChatFailure.forbidden);
    }
    final applicant = [
      for (final known in _store._posts.values) ...[
        known.applicant,
        known.host,
      ],
    ].where((team) => team.id == bandId).firstOrNull;
    if (applicant == null) throw const ChatException(ChatFailure.forbidden);
    final room = await openInquiry(
      InquiryTarget(
        postId: post.postId,
        concertId: post.concertId,
        title: post.title,
        details: post.details,
        host: post.host,
        applicant: applicant,
      ),
    );
    return room.id;
  }

  /// 공고·주최팀·참여희망팀 조합으로 문의방을 연다. 같은 조합이면 기존 방을 돌려준다.
  Future<ChatRoom> openInquiry(InquiryTarget target) async {
    final current = actor;
    if (current.role != ChatRole.leader ||
        current.teamId != target.applicant.id ||
        target.host.id == target.applicant.id ||
        // 명세 없음: 수락된 합류가 있는 공연만 주최팀을 고정한다.
        // 거절·대기 중인 문의는 다른 주최팀 문의를 막지 않는다.
        _store._grants.values.any(
          (grant) =>
              grant.concertId == target.concertId &&
              grant.hostTeamId != target.host.id,
        ) ||
        !_store._actors.values.any(
          (a) => a.teamId == target.host.id && a.role == ChatRole.leader,
        )) {
      throw const ChatException(ChatFailure.forbidden);
    }
    final existing = _store._roomIds[target.key];
    if (existing != null) {
      final room = _room(existing);
      if (_store._hiddenByRoom[existing]?.remove(current.id) == true) {
        _store._updates.add(null);
      }
      return room;
    }
    final id = 'fake-room-${_store._targets.length + 1}';
    _store._roomIds[target.key] = id;
    _store._targets[id] = InquiryTarget(
      postId: target.postId,
      concertId: target.concertId,
      title: target.title,
      details: List.unmodifiable(target.details),
      host: target.host,
      applicant: target.applicant,
    );
    _store._messages[id] = [];
    _store._updates.add(null);
    return _room(id);
  }

  Stream<T> _watch<T>(T Function() snapshot) => Stream<void>.multi((sink) {
    if (_disposed || _store._disposed) {
      sink.addError(const ChatException(ChatFailure.sessionEnded));
      sink.close();
      return;
    }
    // 대기열에는 데이터 대신 갱신 신호만 둔다. pause 뒤 resume 시에도
    // 아래 map에서 핸들 유효성을 다시 확인하여 이전 세션 데이터를 내보내지 않는다.
    final subscription = _store._updates.stream.listen((_) => sink.add(null));
    void invalidate() {
      sink.addError(const ChatException(ChatFailure.sessionEnded));
      sink.close();
      unawaited(subscription.cancel());
    }

    _subscriptions.add(invalidate);
    sink.onCancel = () {
      _subscriptions.remove(invalidate);
      return subscription.cancel();
    };
    sink.add(null);
  }).where((_) => !_disposed && !_store._disposed).map((_) => snapshot());

  @override
  Stream<List<ChatRoomSummary>> inbox({ChatInboxTab tab = ChatInboxTab.all}) =>
      _watch(() {
        return List.unmodifiable([
          for (final room in _visibleRooms())
            if (!(_store._hiddenByRoom[room.id]?.contains(_actorId) ?? false) &&
                (tab == ChatInboxTab.all || _tabOf(room) == tab))
              ChatRoomSummary(
                id: room.id,
                kind: room.kind,
                name: room.kind == ChatRoomKind.performance
                    ? room.target.title
                    : room.isHostSide
                    ? room.target.applicant.name
                    : room.target.host.name,
                subtitle: room.target.title,
                direction: room.kind == ChatRoomKind.performance
                    ? null
                    : room.isHostSide
                    ? ChatInquiryDirection.received
                    : ChatInquiryDirection.sent,
                lastMessage: room.messages.lastOrNull?.text,
                // 메시지 없는 방은 생성 시각을 추정하지 않는다.
                lastActivityAt: room.messages.lastOrNull?.sentAt,
                decision: room.decision,
                unreadCount: room.unreadCount,
                muted: room.muted,
              ),
        ]);
      });

  ChatInboxTab _tabOf(ChatRoom room) {
    if (room.kind == ChatRoomKind.performance) return ChatInboxTab.concert;
    return room.isHostSide ? ChatInboxTab.received : ChatInboxTab.sent;
  }

  @override
  Future<void> leaveRoom(String roomId) async {
    _room(roomId);
    if ((_store._hiddenByRoom[roomId] ??= {}).add(_actorId)) {
      _store._updates.add(null);
    }
  }

  /// actor 소속 팀이 참여한 방 전체 스냅샷.
  Stream<List<ChatRoom>> rooms() => _watch(_visibleRooms);

  List<ChatRoom> _visibleRooms() {
    final current = actor;
    return List.unmodifiable([
      for (final entry in _store._targets.entries)
        if (entry.value.host.id == current.teamId ||
            entry.value.applicant.id == current.teamId)
          _room(entry.key),
      for (final entry in _store._performanceTargets.entries)
        if (entry.value.host.id == current.teamId ||
            _store._grants.containsKey((entry.value.concertId, current.teamId)))
          _room(entry.key),
    ]);
  }

  @override
  Stream<ChatRoom> watchRoom(String roomId) => _watch(() => _room(roomId));

  /// fake는 방의 메시지를 한 번에 다 주므로 더 불러올 것이 없다.
  @override
  Future<void> loadOlder(String roomId) async {
    _room(roomId);
  }

  @override
  void markRead(String roomId, String throughMessageId) {
    final room = _room(roomId);
    final index = room.messages.indexWhere(
      (message) => message.id == throughMessageId,
    );
    if (index < 0) throw const ChatException(ChatFailure.forbidden);
    final current = actor;
    final previous = _store._readCursors[current.id] ?? ChatReadCursor();
    final next = previous.markVisible(roomId, [
      for (final message in room.messages.take(index + 1)) message.id,
    ]);
    if (identical(previous, next)) return;
    _store._readCursors[current.id] = next;
    _store._updates.add(null);
  }

  @override
  Future<void> send(String roomId, String text, {String? bandId}) async {
    final revision = actor.roleRevision;
    final room = _room(roomId);
    if (!room.access.canSend || (bandId != null && bandId != actor.teamId)) {
      throw const ChatException(ChatFailure.forbidden);
    }
    final trimmed = text.trim();
    if (trimmed.isEmpty) throw const ChatException(ChatFailure.emptyMessage);
    final sentAt = _store._clock();
    if (!_room(roomId).access.canSend || actor.roleRevision != revision) {
      throw const ChatException(ChatFailure.forbidden);
    }
    final current = actor;
    _store._messages[roomId]!.add(
      ChatMessage(
        id: 'fake-message-${++_store._messageSequence}',
        authorId: current.id,
        authorName: current.name,
        teamId: current.teamId,
        text: trimmed,
        sentAt: sentAt,
      ),
    );
    _store._hiddenByRoom.remove(roomId);
    _store._updates.add(null);
  }

  @override
  Future<ChatRoom> decideInquiry(
    String roomId,
    InquiryDecision decision,
  ) async {
    final revision = actor.roleRevision;
    ChatRoom validate() {
      final room = _room(roomId);
      final current = actor;
      // 확정 뒤 동일 결정도 현재 대표자만 재요청할 수 있다.
      if (room.kind != ChatRoomKind.inquiry ||
          current.role != ChatRole.leader ||
          current.roleRevision != revision ||
          current.teamId != room.target.host.id) {
        throw const ChatException(ChatFailure.forbidden);
      }
      if (decision == InquiryDecision.pending ||
          (room.decision != InquiryDecision.pending &&
              room.decision != decision)) {
        throw const ChatException(ChatFailure.decisionConflict);
      }
      // 명세 없음: 공연당 주최팀은 하나다. 다른 주최팀의 수락은
      // 참가 권한·합류 이력을 기록하기 전에 거부한다.
      if (decision == InquiryDecision.accepted &&
          _store._grants.values.any(
            (grant) =>
                grant.concertId == room.target.concertId &&
                grant.hostTeamId != room.target.host.id,
          )) {
        throw const ChatException(ChatFailure.forbidden);
      }
      return room;
    }

    final initial = validate();
    if (initial.decision == decision) return initial;
    final sentAt = decision == InquiryDecision.accepted
        ? _store._clock()
        : null;
    final room = validate();
    if (room.decision == decision) return room;
    final current = actor;

    // await 없이 한 번에 commit하고 알린다. 구독자는 결정/권한/메시지를 함께 본다.
    // 시간 공급자가 실패해도 일부 상태를 남기지 않도록 메시지를 먼저 구성한다.
    final invitation = sentAt != null
        ? ChatMessage(
            id: 'fake-message-${_store._messageSequence + 1}',
            authorId: current.id,
            authorName: current.name,
            teamId: current.teamId,
            text: '${room.target.applicant.name} 밴드가 합동 공연에 합류했어요.',
            sentAt: sentAt,
            kind: ChatMessageKind.invitation,
          )
        : null;
    if (invitation != null) {
      final joined = !_store._grants.containsKey((
        room.target.concertId,
        room.target.applicant.id,
      ));
      _store._grants.putIfAbsent(
        (room.target.concertId, room.target.applicant.id),
        () => ConcertMembershipGrant(
          concertId: room.target.concertId,
          hostTeamId: room.target.host.id,
          applicantTeamId: room.target.applicant.id,
        ),
      );
      _store._acceptedTeams.putIfAbsent((
        room.target.concertId,
        room.target.applicant.id,
      ), () => room.target.applicant);
      // 명세 없음: 수락된 합류 증거만 공연방을 만들거나 확장한다.
      // 문의 공고가 달라도 공연 ID당 같은 방·메시지 이력을 사용한다.
      final performanceId =
          'fake-performance-${Uri.encodeComponent(room.target.concertId)}';
      _store._performanceTargets.putIfAbsent(performanceId, () => room.target);
      final history = _store._messages.putIfAbsent(performanceId, () => []);
      if (joined) {
        // 최초 수락 때 한 번만 기록하여 늦은 합류도 대화 순서를 유지한다.
        (_store._joins[performanceId] ??= []).add(
          ConcertTeamJoin(
            team: room.target.applicant,
            memberCount: _store._actors.values
                .where((member) => member.teamId == room.target.applicant.id)
                .length,
            afterMessageId: history.isEmpty ? null : history.last.id,
          ),
        );
        _store._hiddenByRoom.remove(performanceId);
      }
      _store._messageSequence++;
      _store._messages[roomId]!.add(invitation);
    }
    _store._decisions[roomId] = decision;
    _store._hiddenByRoom.remove(roomId);
    final messages = _store._messages[roomId]!;
    _store._decisionAnchors[roomId] = messages.isEmpty
        ? null
        : messages.last.id;
    final resolved = _room(roomId);
    _store._updates.add(null);
    return resolved;
  }

  @override
  Future<ConcertMembershipGrant?> membershipGrant(String roomId) async =>
      _room(roomId).membershipGrant;

  /// fake 방은 운영자에게 보낼 곳이 없어 입력만 확인한다.
  @override
  Future<void> report(
    String roomId,
    ChatReportReason reason, {
    String? detail,
  }) async {
    _room(roomId);
    if (reason == ChatReportReason.etc && (detail?.trim() ?? '').isEmpty) {
      throw const ChatException(ChatFailure.reportDetailRequired);
    }
  }

  /// fake 방에는 차단할 대상([ChatRoom.blockTarget])이 없다.
  @override
  Future<void> block(String roomId) async {
    _room(roomId);
    throw const ChatException(ChatFailure.notBlockable);
  }

  @override
  Future<void> setMuted(String roomId, bool muted) async {
    _room(roomId);
    final actors = _store._mutedByRoom[roomId] ??= {};
    final changed = muted ? actors.add(_actorId) : actors.remove(_actorId);
    if (changed) _store._updates.add(null);
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final invalidate in _subscriptions.toList()) {
      invalidate();
    }
    _subscriptions.clear();
    _store._handles.remove(this);
  }
}
