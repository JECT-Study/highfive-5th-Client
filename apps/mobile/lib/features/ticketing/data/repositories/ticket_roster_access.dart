import 'dart:async';

import '../../models/ticket_applicant.dart';
import '../../models/ticket_deposit_confirmation.dart';
import '../../models/ticket_entry_preview.dart';
import '../../models/ticket_roster_scope.dart';
import 'fixture_ticket_roster_repository.dart';
import 'ticket_deposit_repository.dart';
import 'ticket_roster_repository.dart';

/// 공연 데이터는 상위 저장소에 두고 경로·행위자의 접근 수명만 제한한다.
class TicketRosterAccess
    implements TicketRosterRepository, TicketDepositRepository {
  TicketRosterAccess(
    this._store, {
    required this.scope,
    required this.isCurrent,
  }) {
    _subscription = _store.changes.listen((concertId) {
      if (concertId == scope.concertId) ++_authorityGeneration;
      if (_active && isCurrent()) _changes.add(concertId);
    });
    _rowSubscription = _store.rowChanges.listen((concertId) {
      if (_active && isCurrent()) _rowChanges.add(concertId);
    });
  }

  final FixtureTicketRosterRepository _store;
  final TicketRosterScope scope;
  final bool Function() isCurrent;
  final _changes = StreamController<String>.broadcast(sync: true);
  final _rowChanges = StreamController<String>.broadcast(sync: true);
  late final StreamSubscription<String> _subscription;
  late final StreamSubscription<String> _rowSubscription;
  bool _active = true;
  int _authorityGeneration = 0;

  @override
  Stream<String> get changes => _changes.stream;

  @override
  Stream<String> get rowChanges => _rowChanges.stream;

  Future<void> dispose() async {
    _active = false;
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
    final authorityGeneration = _authorityGeneration;
    final rows = await _store.load(scope);
    _requireQuery(scope);
    if (_authorityGeneration != authorityGeneration) {
      throw const TicketRosterFailure(TicketRosterFailureReason.denied);
    }
    return rows;
  }

  @override
  Future<List<TicketEntryPreview>> loadEntryPreview(
    TicketRosterScope scope,
  ) async {
    _requireCommand(scope);
    final authorityGeneration = _authorityGeneration;
    final rows = await _store.loadEntryPreview(scope);
    _requireCommand(scope);
    if (_authorityGeneration != authorityGeneration) {
      throw const TicketDepositFailure(TicketDepositFailureReason.denied);
    }
    return rows;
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
    if (!_active || requested != scope || !isCurrent()) {
      throw const TicketRosterFailure(TicketRosterFailureReason.denied);
    }
  }

  void _requireCommand(TicketRosterScope requested) {
    if (!_active || requested != scope || !isCurrent()) {
      throw const TicketDepositFailure(TicketDepositFailureReason.denied);
    }
  }
}
