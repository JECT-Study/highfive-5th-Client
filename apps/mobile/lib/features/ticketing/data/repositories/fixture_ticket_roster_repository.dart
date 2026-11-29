import 'dart:async';

import '../../models/ticket_account_owner.dart';
import '../../models/ticket_applicant.dart';
import '../../models/ticket_deposit_confirmation.dart';
import '../../models/ticket_entry_preview.dart';
import '../../models/ticket_role.dart';
import '../../models/ticket_reversal.dart';
import '../../models/ticket_reversal_state.dart';
import '../../models/ticket_roster_scope.dart';
import '../../models/ticket_refund_detail.dart';
import '../../models/ticket_schedule.dart';
import '../../models/ticket_settings.dart';
import '../../models/ticket_team_totals.dart';
import 'local_ticket_account_owner_repository.dart';
import 'ticket_deposit_repository.dart';
import 'ticket_roster_repository.dart';
import 'ticket_reversal_repository.dart';
import 'ticket_refund_repository.dart';
import 'ticket_settings_repository.dart';

/// 고정 합성 공연/행위자만 받는다. 실제 계정·연락처·입금 데이터는 주입받지 않는다.
/// 명세 없음: 로컬 역할 정책이며 서버의 권한 검증을 대신하지 않는다.
class FixtureTicketRosterRepository
    implements
        TicketRosterRepository,
        TicketDepositRepository,
        TicketReversalRepository,
        TicketRefundRepository {
  /// 실제 프리뷰는 방문을 useVisit으로 연결하고 세대별 Access로 감싼다.
  /// isCurrent는 경로 없는 순수 테스트가 명시하는 합성 방문 조건이다.
  /// 운영 기본값은 방문 없음이며 공유 원본 자체도 그때는 읽기·명령을 거부한다.
  FixtureTicketRosterRepository(
    this.authority, {
    bool Function(TicketRosterScope)? isCurrent,
    TicketScheduleSource? schedule,
    DateTime Function()? now,
  }) : _currentScope = isCurrent,
       _now = now ?? DateTime.now {
    for (final row in _applicants) {
      final suffix = row.id.split('-').last;
      _identities[row.id] = (
        label: '관객 $suffix**',
        phone: '90$suffix',
        depositor: '입금 $suffix**',
      );
    }
    _authoritySubscription = authority.changes.listen((concertId) {
      ++_authorityGeneration;
      closeRefund();
      _emitChange(concertId);
    });
    if (schedule != null) useSchedule(schedule);
  }

  final LocalTicketAccountOwnerRepository authority;
  final bool Function(TicketRosterScope)? _currentScope;
  final _rowChanges = StreamController<String>.broadcast(sync: true);
  final _changes = StreamController<String>.broadcast(sync: true);
  late final StreamSubscription<String> _authoritySubscription;
  final DateTime Function() _now;
  TicketScheduleSource? _schedule;
  StreamSubscription<void>? _scheduleSubscription;
  bool _notifying = false;
  final _identities =
      <String, ({String label, String phone, String depositor})>{};
  Timer? _deadline;
  DateTime? _deadlineAt;
  TicketRefundDetail? _refund;
  bool _expired = false;
  bool _closed = false;
  int _authorityGeneration = 0;
  int _visitGeneration = 0;
  int get visitGeneration => _visitGeneration;
  Object? _visitToken;
  TicketRosterScope? _visitScope;
  bool Function()? _visitCurrent;

  /// 실제 방문의 소유자 TicketPreviewSession만 연결한다. 원본 데이터는 유지한다.
  void useVisit(
    Object token,
    TicketRosterScope scope,
    bool Function() current,
  ) {
    if (_closed) {
      throw const TicketRosterFailure(TicketRosterFailureReason.denied);
    }
    if (!identical(token, _visitToken) || scope != _visitScope) {
      ++_visitGeneration;
      closeRefund();
    }
    _visitToken = token;
    _visitScope = scope;
    _visitCurrent = current;
  }

  void endVisit(Object token) {
    if (!identical(token, _visitToken)) {
      return;
    }
    ++_visitGeneration;
    _visitToken = null;
    _visitScope = null;
    _visitCurrent = null;
    closeRefund();
  }

  bool _hasCurrentVisit(TicketRosterScope scope) =>
      _currentScope?.call(scope) ??
      (_visitToken != null &&
          _visitScope == scope &&
          (_visitCurrent?.call() ?? false));
  final _expiredTotals = <String, TicketTeamTotals>{};

  /// J160 경로가 소유한 실제 저장 일정의 읽기 핸들만 연결한다.
  void useSchedule(TicketScheduleSource source) {
    if (!identical(_schedule, source)) {
      unawaited(_scheduleSubscription?.cancel());
      _schedule = source;
      _scheduleSubscription = source is TicketSettingsStore
          ? source.changes.listen((_) => refreshLifetime())
          : null;
    }
    refreshLifetime();
  }

  bool refreshLifetime() {
    if (_closed || _expired) return false;
    final TicketSchedule? schedule;
    try {
      schedule = _schedule?.readSchedule();
    } on TicketSettingsFailure {
      closeRefund();
      return false;
    }
    if (schedule == null) return false;
    final end = schedule.performanceEndsAt;
    if (!_now().isBefore(end)) {
      _expire();
      return false;
    }
    if (_deadlineAt != end) {
      _deadlineAt = end;
      _armDeadline(end);
    }
    return true;
  }

  void _armDeadline(DateTime end) {
    _deadline?.cancel();
    if (!_now().isBefore(end)) {
      _expire();
    } else {
      _deadline = Timer(end.difference(_now()), () => _armDeadline(end));
    }
  }

  void _expire() {
    if (_expired || _closed) return;
    _expired = true;
    _deadline?.cancel();
    closeRefund();
    for (final member in LocalTicketAccountOwnerRepository.members) {
      final scope = (concertId: ticketPreviewConcertId, actorId: member.id);
      _expiredTotals[member.id] = TicketTeamTotals.fromRows(
        _visibleRows(
          scope,
          TicketAccountActor(
            concertId: scope.concertId,
            actorId: scope.actorId,
            role: authority.resolveActor(scope.concertId, scope.actorId).role,
            isAccountOwner: false,
          ),
        ),
      );
    }
    _identities.clear();
    _applicants.clear();
    _cancellationOutbox.clear();
    _emitChange(ticketPreviewConcertId);
  }

  bool get isExpired {
    refreshLifetime();
    return _expired;
  }

  @override
  TicketRefundDetail openRefund(
    TicketRosterScope scope,
    String applicationId, {
    bool Function()? isCurrentVisit,
  }) {
    bool eligible() {
      if (!(isCurrentVisit?.call() ?? false) ||
          !_isCurrent(scope) ||
          scope.concertId != ticketPreviewConcertId) {
        return false;
      }
      final actor = authority.resolveActor(scope.concertId, scope.actorId);
      return _applicants.any(
        (row) =>
            row.id == applicationId &&
            ticketReversalFor(actor, row, TicketReversalAction.recordRefund) !=
                null,
      );
    }

    if (!eligible()) {
      throw const TicketRosterFailure(TicketRosterFailureReason.denied);
    }
    closeRefund();
    return _refund = TicketRefundDetail(eligible);
  }

  @override
  void closeRefund([TicketRefundDetail? detail]) {
    if (detail != null && !identical(detail, _refund)) return;
    _refund?.forget();
    _refund = null;
  }

  bool _isCurrent(TicketRosterScope scope) =>
      refreshLifetime() && _hasCurrentVisit(scope);

  @override
  Stream<String> get changes => _changes.stream;

  @override
  Stream<String> get rowChanges => _rowChanges.stream;

  Future<void> dispose() async {
    if (_closed) return;
    _closed = true;
    ++_visitGeneration;
    _visitToken = null;
    _visitCurrent = null;
    _visitScope = null;
    _deadline?.cancel();
    closeRefund();
    _identities.clear();
    _applicants.clear();
    _cancellationOutbox.clear();
    await _scheduleSubscription?.cancel();
    await _authoritySubscription.cancel();
    await _changes.close();
    await _rowChanges.close();
  }

  @override
  Future<List<TicketApplicant>> load(TicketRosterScope scope) async {
    requireAccess(scope);
    final actor = authority.resolveActor(scope.concertId, scope.actorId);
    if (actor.role == TicketRole.outsider) {
      throw const TicketRosterFailure(TicketRosterFailureReason.denied);
    }
    final generation = _authorityGeneration;
    final visitGeneration = _visitGeneration;
    final rows = List<TicketApplicant>.unmodifiable([
      for (final applicant in _visibleRows(scope, actor))
        applicant.project(
          canRead: () =>
              generation == _authorityGeneration &&
              visitGeneration == _visitGeneration &&
              _isCurrent(scope) &&
              _visibleRows(
                scope,
                authority.resolveActor(scope.concertId, scope.actorId),
              ).any((row) => row.id == applicant.id),
          readMaskedLabel: () => _identities[applicant.id]?.label ?? '',
          readPhoneSuffix: () => _identities[applicant.id]?.phone ?? '',
          readDepositorLabel: () => _identities[applicant.id]?.depositor,
          canReadDepositor: () =>
              _isCurrent(scope) &&
              authority
                  .resolveActor(scope.concertId, scope.actorId)
                  .isAccountOwner,
        ),
    ]);
    await Future<void>.value();
    requireAccess(scope);
    if (generation != _authorityGeneration ||
        visitGeneration != _visitGeneration) {
      throw const TicketRosterFailure(TicketRosterFailureReason.denied);
    }
    return rows;
  }

  /// await를 통과한 접근도 실제 저장 일정과 최신 권한으로 다시 판단한다.
  void requireAccess(TicketRosterScope scope) {
    if (!_isCurrent(scope) || scope.concertId != ticketPreviewConcertId) {
      final visitGeneration = _visitGeneration;
      final expired = _expired;
      throw TicketRosterFailure(
        _expired
            ? TicketRosterFailureReason.expired
            : TicketRosterFailureReason.denied,
        readTotals: () =>
            expired &&
                visitGeneration == _visitGeneration &&
                _expired &&
                !_closed &&
                _hasCurrentVisit(scope) &&
                scope.concertId == ticketPreviewConcertId &&
                authority.resolveActor(scope.concertId, scope.actorId).role !=
                    TicketRole.outsider
            ? _expiredTotals[authority
                      .resolveActor(scope.concertId, scope.actorId)
                      .isAccountOwner
                  ? ticketPreviewActorId
                  : scope.actorId]
            : null,
      );
    }
    if (authority.resolveActor(scope.concertId, scope.actorId).role ==
        TicketRole.outsider) {
      throw const TicketRosterFailure(TicketRosterFailureReason.denied);
    }
  }

  void _emitChange(String concertId) {
    if (_closed) return;
    if (_notifying) {
      scheduleMicrotask(() => _emitChange(concertId));
      return;
    }
    _notifying = true;
    try {
      _changes.add(concertId);
    } finally {
      _notifying = false;
    }
  }

  Iterable<TicketApplicant> _visibleRows(
    TicketRosterScope scope,
    TicketAccountActor actor,
  ) {
    // 명세 없음: 주최자/현재 계좌 주인은 전체, 그 외 멤버는 초대 밴드 범위.
    final permittedBands = switch ((actor.role, actor.isAccountOwner)) {
      (TicketRole.organizer, _) || (_, true) => null,
      _ => {
        for (final member in authority.read(scope).members)
          if (member.id == actor.actorId)
            for (final team in member.teams)
              switch (team) {
                TicketOwnerTeam.a => 'demo-band-a',
                TicketOwnerTeam.b => 'demo-band-b',
              },
      },
    };
    return _applicants.where(
      (row) => permittedBands == null || permittedBands.contains(row.bandId),
    );
  }

  @override
  Future<void> confirmDeposit(TicketRosterScope scope, String applicationId) =>
      confirmDeposits(scope, {applicationId});

  @override
  Future<void> confirmDeposits(
    TicketRosterScope scope,
    Set<String> applicationIds,
  ) async {
    if (!_isCurrent(scope) || scope.concertId != ticketPreviewConcertId) {
      throw const TicketDepositFailure(TicketDepositFailureReason.denied);
    }
    final actor = authority.resolveActor(scope.concertId, scope.actorId);
    if (actor.role == TicketRole.outsider) {
      throw const TicketDepositFailure(TicketDepositFailureReason.denied);
    }
    if (applicationIds.isEmpty) {
      throw const TicketDepositFailure(
        TicketDepositFailureReason.emptySelection,
      );
    }
    final visibleIds = {for (final row in _visibleRows(scope, actor)) row.id};
    final indices = <int>[];
    for (final id in applicationIds) {
      final index = _applicants.indexWhere((row) => row.id == id);
      if (index < 0) {
        throw const TicketDepositFailure(TicketDepositFailureReason.missing);
      }
      final row = _applicants[index];
      if (row.concertId != scope.concertId || !visibleIds.contains(row.id)) {
        throw const TicketDepositFailure(TicketDepositFailureReason.denied);
      }
      final restriction = ticketDepositRestriction(actor, row);
      if (restriction != null) throw TicketDepositFailure(restriction);
      indices.add(index);
    }
    // await·이벤트 발행 없이 모두 검사한 뒤 단일 목록에 원자적으로 반영한다.
    for (final index in indices) {
      _applicants[index] = _applicants[index].withConfirmedDeposit();
    }
    _rowChanges.add(scope.concertId);
  }

  @override
  Future<List<TicketEntryPreview>> loadEntryPreview(
    TicketRosterScope scope,
  ) async {
    var authorityChanged = false;
    final visitGeneration = _visitGeneration;
    final subscription = authority.changes.listen((concertId) {
      if (concertId == scope.concertId) authorityChanged = true;
    });
    late final List<TicketApplicant> rows;
    try {
      rows = await load(scope);
    } on TicketRosterFailure {
      throw const TicketDepositFailure(TicketDepositFailureReason.denied);
    } finally {
      // 취소는 즉시 시작하고 반환 전 권한 검사는 await 없이 끝낸다.
      unawaited(subscription.cancel());
    }
    if (authorityChanged ||
        visitGeneration != _visitGeneration ||
        !_isCurrent(scope)) {
      throw const TicketDepositFailure(TicketDepositFailureReason.denied);
    }
    return List.unmodifiable(rows.map(TicketEntryPreview.fromApplicant));
  }

  final _cancellationOutbox = <TicketCancellationNotice>[];

  @override
  Future<void> reverse(
    TicketRosterScope scope,
    String applicationId,
    TicketReversalAction action,
  ) async {
    if (!_isCurrent(scope) || scope.concertId != ticketPreviewConcertId) {
      throw const TicketReversalFailure(TicketReversalFailureReason.denied);
    }
    final actor = authority.resolveActor(scope.concertId, scope.actorId);
    if (actor.role == TicketRole.outsider) {
      throw const TicketReversalFailure(TicketReversalFailureReason.denied);
    }
    final index = _applicants.indexWhere((row) => row.id == applicationId);
    if (index < 0) {
      throw const TicketReversalFailure(TicketReversalFailureReason.missing);
    }
    final row = _applicants[index];
    if (row.concertId != scope.concertId ||
        !_visibleRows(scope, actor).any((visible) => visible.id == row.id)) {
      throw const TicketReversalFailure(TicketReversalFailureReason.denied);
    }
    final transition = ticketReversalFor(actor, row, action);
    if (transition == null) {
      throw const TicketReversalFailure(
        TicketReversalFailureReason.invalidTransition,
      );
    }
    // 현재 권한·원본 검사부터 행/알림 반영까지 await 없이 하나의 전이다.
    _applicants[index] = row.withApplicationState(
      status: transition.status,
      cancellation: transition.cancellation,
      depositedAmount: transition.depositedAmount,
    );
    if (action == TicketReversalAction.acceptCancellation) {
      final owner = authority.read(scope).owner;
      _cancellationOutbox.add(
        TicketCancellationNotice(
          applicationId: row.id,
          recipientIds: {
            for (final member in authority.read(scope).members)
              if (authority
                  .resolveActor(scope.concertId, member.id)
                  .canManageAccountOwner)
                member.id,
            if (owner != null) owner.id,
          },
        ),
      );
    }
    _rowChanges.add(scope.concertId);
  }

  @override
  Future<TicketReversalSnapshot> readReversalState(
    TicketRosterScope scope,
  ) async {
    var authorityChanged = false;
    final visitGeneration = _visitGeneration;
    final subscription = authority.changes.listen((concertId) {
      if (concertId == scope.concertId) authorityChanged = true;
    });
    late final List<TicketApplicant> visible;
    late final List<TicketCancellationNotice> notices;
    try {
      // load는 await 전에 행을 복사한다. 알림도 같은 동기 구간에서 고정한다.
      final rows = load(scope);
      notices = List.of(_cancellationOutbox);
      visible = await rows;
    } on TicketRosterFailure {
      throw const TicketReversalFailure(TicketReversalFailureReason.denied);
    } finally {
      unawaited(subscription.cancel());
    }
    if (authorityChanged ||
        visitGeneration != _visitGeneration ||
        !_isCurrent(scope)) {
      throw const TicketReversalFailure(TicketReversalFailureReason.denied);
    }
    final ids = visible.map((row) => row.id).toSet();
    return TicketReversalSnapshot(
      consumedQuantity: visible
          .where(
            (row) =>
                row.status == TicketApplicationStatus.confirmed ||
                row.status == TicketApplicationStatus.entered,
          )
          .fold(0, (quantity, row) => quantity + row.quantity),
      outbox: [
        for (final notice in notices)
          if (ids.contains(notice.applicationId) &&
              notice.recipientIds.contains(scope.actorId))
            notice,
      ],
    );
  }

  // 명세 없음: 아래 모든 값은 고정 합성 예시다. 사람 이름과 전화 원문은 없다.
  final _applicants = <TicketApplicant>[
    _applicant(
      '01',
      TicketApplicationStatus.pending,
      requestedAmount: 30000,
      cancellation: TicketCancellationStatus.requested,
    ),
    _applicant('02', TicketApplicationStatus.pending),
    _applicant('03', TicketApplicationStatus.confirmed, depositedAmount: 30000),
    _applicant(
      '04',
      TicketApplicationStatus.confirmed,
      channel: TicketApplicationChannel.onSite,
      depositedAmount: 15000,
      quantity: 1,
    ),
    _applicant(
      '05',
      TicketApplicationStatus.entered,
      depositedAmount: 30000,
      enteredCount: 1,
    ),
    _applicant(
      '06',
      TicketApplicationStatus.cancelled,
      depositedAmount: 30000,
      cancellation: TicketCancellationStatus.refundRequired,
    ),
    _applicant(
      '07',
      TicketApplicationStatus.cancelled,
      cancellation: TicketCancellationStatus.paymentReview,
    ),
    _applicant(
      '08',
      TicketApplicationStatus.cancelled,
      channel: TicketApplicationChannel.onSite,
      cancellation: TicketCancellationStatus.completed,
    ),
    _applicant(
      '09',
      TicketApplicationStatus.pending,
      channel: TicketApplicationChannel.onSite,
    ),
    _applicant('12', TicketApplicationStatus.pending),
    _applicant(
      '11',
      TicketApplicationStatus.confirmed,
      depositedAmount: 30000,
      cancellation: TicketCancellationStatus.requested,
    ),
  ];

  static TicketApplicant _applicant(
    String suffix,
    TicketApplicationStatus status, {
    TicketApplicationChannel channel = TicketApplicationChannel.online,
    TicketCancellationStatus cancellation = TicketCancellationStatus.none,
    int quantity = 2,
    int? requestedAmount,
    int depositedAmount = 0,
    int enteredCount = 0,
  }) => TicketApplicant(
    id: 'demo-application-$suffix',
    concertId: ticketPreviewConcertId,
    maskedLabel: '',
    phoneSuffix: '',
    depositorLabel: null,
    quantity: quantity,
    requestedAmount: requestedAmount ?? quantity * 15000,
    depositedAmount: depositedAmount,
    enteredCount: enteredCount,
    bandId: int.parse(suffix).isEven ? 'demo-band-b' : 'demo-band-a',
    bandLabel: int.parse(suffix).isEven ? '예시 밴드 B' : '예시 밴드 A',
    requestedAt: DateTime(2026, 11, 5, 11, int.parse(suffix)),
    channel: channel,
    status: status,
    cancellation: cancellation,
  );
}
