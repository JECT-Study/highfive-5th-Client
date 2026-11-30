import 'dart:async';

import '../../models/ticket_account_owner.dart';
import '../../models/ticket_applicant.dart';
import '../../models/ticket_deposit_confirmation.dart';
import '../../models/ticket_entry_preview.dart';
import '../../models/ticket_role.dart';
import '../../models/ticket_roster_scope.dart';
import 'local_ticket_account_owner_repository.dart';
import 'ticket_deposit_repository.dart';
import 'ticket_roster_repository.dart';

/// 고정 합성 공연/행위자만 받는다. 실제 계정·연락처·입금 데이터는 주입받지 않는다.
/// 명세 없음: 로컬 역할 정책이며 서버의 권한 검증을 대신하지 않는다.
class FixtureTicketRosterRepository
    implements TicketRosterRepository, TicketDepositRepository {
  /// 실제 프리뷰는 이 공연 저장소를 세대별 TicketRosterAccess로 감싼다.
  FixtureTicketRosterRepository(
    this.authority, {
    bool Function(TicketRosterScope)? isCurrent,
  }) : _currentScope = isCurrent;

  final LocalTicketAccountOwnerRepository authority;
  final bool Function(TicketRosterScope)? _currentScope;
  final _rowChanges = StreamController<String>.broadcast(sync: true);

  bool _isCurrent(TicketRosterScope scope) =>
      _currentScope?.call(scope) ?? true;

  @override
  Stream<String> get changes => authority.changes;

  @override
  Stream<String> get rowChanges => _rowChanges.stream;

  Future<void> dispose() async {
    await _rowChanges.close();
  }

  @override
  Future<List<TicketApplicant>> load(TicketRosterScope scope) async {
    if (!_isCurrent(scope) || scope.concertId != ticketPreviewConcertId) {
      throw const TicketRosterFailure(TicketRosterFailureReason.denied);
    }
    final actor = authority.resolveActor(scope.concertId, scope.actorId);
    if (actor.role == TicketRole.outsider) {
      throw const TicketRosterFailure(TicketRosterFailureReason.denied);
    }
    return List.unmodifiable([
      for (final applicant in _visibleRows(scope, actor))
        actor.isAccountOwner ? applicant : applicant.withoutDepositor(),
    ]);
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
    final subscription = authority.changes.listen((concertId) {
      if (concertId == scope.concertId) authorityChanged = true;
    });
    late final List<TicketApplicant> rows;
    try {
      rows = await load(scope);
    } finally {
      // 취소는 즉시 시작하고 반환 전 권한 검사는 await 없이 끝낸다.
      unawaited(subscription.cancel());
    }
    if (authorityChanged || !_isCurrent(scope)) {
      throw const TicketDepositFailure(TicketDepositFailureReason.denied);
    }
    return List.unmodifiable(rows.map(TicketEntryPreview.fromApplicant));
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
    maskedLabel: '관객 $suffix**',
    phoneSuffix: '90$suffix',
    depositorLabel: '입금 $suffix**',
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
