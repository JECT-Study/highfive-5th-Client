import '../../models/ticket_account_owner.dart';
import '../../models/ticket_applicant.dart';
import '../../models/ticket_role.dart';
import '../../models/ticket_roster_scope.dart';
import 'local_ticket_account_owner_repository.dart';
import 'ticket_roster_repository.dart';

/// 고정 합성 공연/행위자만 받는다. 실제 계정·연락처·입금 데이터는 주입받지 않는다.
/// 명세 없음: 로컬 역할 정책이며 서버의 권한 검증을 대신하지 않는다.
class FixtureTicketRosterRepository implements TicketRosterRepository {
  /// [isCurrent] 생략은 분리된 합성 fixture 조회에만 허용한다.
  /// 실제 프리뷰는 J164 세션의 현재 행위자 검사를 반드시 주입한다.
  FixtureTicketRosterRepository(
    this.authority, {
    bool Function(TicketRosterScope)? isCurrent,
  }) : _currentScope = isCurrent;

  final LocalTicketAccountOwnerRepository authority;
  final bool Function(TicketRosterScope)? _currentScope;

  bool _isCurrent(TicketRosterScope scope) =>
      _currentScope?.call(scope) ?? true;

  @override
  Stream<String> get changes => authority.changes;

  @override
  Future<List<TicketApplicant>> load(TicketRosterScope scope) async {
    if (!_isCurrent(scope) || scope.concertId != ticketPreviewConcertId) {
      throw const TicketRosterFailure(TicketRosterFailureReason.denied);
    }
    final actor = authority.resolveActor(scope.concertId, scope.actorId);
    if (actor.role == TicketRole.outsider) {
      throw const TicketRosterFailure(TicketRosterFailureReason.denied);
    }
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
    return List.unmodifiable([
      for (final applicant in _applicants)
        if (permittedBands == null || permittedBands.contains(applicant.bandId))
          actor.isAccountOwner ? applicant : applicant.withoutDepositor(),
    ]);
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
