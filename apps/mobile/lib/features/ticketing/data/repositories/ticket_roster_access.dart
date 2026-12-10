import 'dart:async';

import '../../models/ticket_applicant.dart';
import '../../models/ticket_deposit_confirmation.dart';
import '../../models/ticket_entry_preview.dart';
import '../../models/ticket_roster_scope.dart';
import '../../models/ticket_reversal.dart';
import '../../models/ticket_reversal_state.dart';
import '../../models/ticket_refund_detail.dart';
import 'fixture_ticket_roster_repository.dart';
import 'ticket_deposit_repository.dart';
import 'ticket_roster_repository.dart';
import 'ticket_reversal_repository.dart';
import 'ticket_refund_repository.dart';

/// 공연 데이터는 상위 저장소에 두고 경로·행위자의 접근 수명만 제한한다.
class TicketRosterAccess
    implements
        TicketRosterRepository,
        TicketDepositRepository,
        TicketReversalRepository,
        TicketRefundRepository {
  TicketRosterAccess(
    this._store, {
    required this.scope,
    required this.isCurrent,
    this.isVisitCurrent,
  }) : _boundVisitGeneration = _store.visitGeneration {
    _subscription = _store.changes.listen((concertId) {
      if (concertId == scope.concertId) ++_authorityGeneration;
      if (isValid) _changes.add(concertId);
    });
    _rowSubscription = _store.rowChanges.listen((concertId) {
      if (isValid) _rowChanges.add(concertId);
    });
  }

  final FixtureTicketRosterRepository _store;
  final TicketRosterScope scope;
  final bool Function() isCurrent;
  final bool Function()? isVisitCurrent;
  final int _boundVisitGeneration;
  bool get isValid =>
      _active && isCurrent() && _boundVisitGeneration == _store.visitGeneration;
  final _changes = StreamController<String>.broadcast(sync: true);
  final _rowChanges = StreamController<String>.broadcast(sync: true);
  late final StreamSubscription<String> _subscription;
  late final StreamSubscription<String> _rowSubscription;
  bool _active = true;
  TicketRefundDetail? _openedRefund;
  TicketRefundDetail? _exposedRefund;
  int _authorityGeneration = 0;

  @override
  Stream<String> get changes => _changes.stream;

  @override
  Stream<String> get rowChanges => _rowChanges.stream;

  Future<void> dispose() async {
    _active = false;
    closeRefund();
    await Future.wait<void>([
      _subscription.cancel(),
      _rowSubscription.cancel(),
      _changes.close(),
      _rowChanges.close(),
    ]);
  }

  @override
  Future<List<TicketApplicant>> load(TicketRosterScope scope) async {
    _requireQuery(scope);
    final generation = _authorityGeneration;
    TicketRosterFailure bound(TicketRosterFailure error) => TicketRosterFailure(
      error.reason,
      readTotals: () =>
          isValid && _authorityGeneration == generation ? error.totals : null,
    );
    void recheck() {
      _requireQuery(scope);
      if (_authorityGeneration != generation) {
        throw const TicketRosterFailure(TicketRosterFailureReason.denied);
      }
      _store.requireAccess(scope);
    }

    final List<TicketApplicant> rows;
    try {
      rows = await _store.load(scope);
    } on TicketRosterFailure catch (error) {
      recheck();
      throw bound(error);
    }
    recheck();
    return List.unmodifiable(
      rows.map(
        (row) => row.project(
          canRead: () => isValid && scope == this.scope,
          canReadDepositor: () => true,
        ),
      ),
    );
  }

  @override
  Future<List<TicketEntryPreview>> loadEntryPreview(
    TicketRosterScope scope,
  ) async {
    _requireCommand(scope);
    final authorityGeneration = _authorityGeneration;
    final List<TicketApplicant> rows;
    try {
      rows = await load(scope);
    } on TicketRosterFailure {
      throw const TicketDepositFailure(TicketDepositFailureReason.denied);
    }
    _requireCommand(scope);
    try {
      _store.requireAccess(scope);
    } on TicketRosterFailure {
      throw const TicketDepositFailure(TicketDepositFailureReason.denied);
    }
    if (_authorityGeneration != authorityGeneration) {
      throw const TicketDepositFailure(TicketDepositFailureReason.denied);
    }
    return List.unmodifiable(rows.map(TicketEntryPreview.fromApplicant));
  }

  @override
  TicketRefundDetail openRefund(TicketRosterScope scope, String applicationId) {
    _requireQuery(scope);
    final detail = _store.openRefund(
      scope,
      applicationId,
      isCurrentVisit: () => isValid && (isVisitCurrent?.call() ?? false),
    );
    _openedRefund = detail;
    return _exposedRefund = TicketRefundDetail(
      () => isValid && scope == this.scope && detail.placeholder != null,
    );
  }

  @override
  void closeRefund([TicketRefundDetail? detail]) {
    if (detail != null && !identical(detail, _exposedRefund)) return;
    final opened = _openedRefund;
    _openedRefund = null;
    _exposedRefund = null;
    if (opened != null) _store.closeRefund(opened);
  }

  @override
  Future<void> confirmDeposit(TicketRosterScope scope, String applicationId) =>
      confirmDeposits(scope, {applicationId});

  @override
  Future<void> confirmDeposits(
    TicketRosterScope scope,
    Set<String> applicationIds,
  ) async {
    _requireCommand(scope);
    await _store.confirmDeposits(scope, applicationIds);
    _requireCommand(scope);
  }

  void _requireQuery(TicketRosterScope requested) {
    if (!isValid || requested != scope) {
      throw const TicketRosterFailure(TicketRosterFailureReason.denied);
    }
  }

  void _requireReversal(TicketRosterScope requested) {
    if (!isValid || requested != scope) {
      throw const TicketReversalFailure(TicketReversalFailureReason.denied);
    }
  }

  @override
  Future<void> reverse(
    TicketRosterScope scope,
    String applicationId,
    TicketReversalAction action,
  ) async {
    _requireReversal(scope);
    // 반영된 명령의 성공은 이후 화면 세대 변경으로 실패가 되지 않는다.
    return _store.reverse(scope, applicationId, action);
  }

  @override
  Future<TicketReversalSnapshot> readReversalState(
    TicketRosterScope scope,
  ) async {
    _requireReversal(scope);
    final authorityGeneration = _authorityGeneration;
    final snapshot = await _store.readReversalState(scope);
    _requireReversal(scope);
    try {
      _store.requireAccess(scope);
    } on TicketRosterFailure {
      throw const TicketReversalFailure(TicketReversalFailureReason.denied);
    }
    if (_authorityGeneration != authorityGeneration) {
      throw const TicketReversalFailure(TicketReversalFailureReason.denied);
    }
    return snapshot;
  }

  void _requireCommand(TicketRosterScope requested) {
    if (!isValid || requested != scope) {
      throw const TicketDepositFailure(TicketDepositFailureReason.denied);
    }
  }
}
