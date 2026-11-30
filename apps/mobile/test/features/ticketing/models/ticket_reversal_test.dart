import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/data/repositories/fixture_ticket_roster_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/local_ticket_account_owner_repository.dart';
import 'package:highfive/features/ticketing/models/ticket_applicant.dart';
import 'package:highfive/features/ticketing/models/ticket_reversal.dart';

const _host = (concertId: 'demo-concert', actorId: 'demo-host');

void main() {
  late LocalTicketAccountOwnerRepository authority;
  late List<TicketApplicant> rows;

  setUp(() async {
    authority = LocalTicketAccountOwnerRepository();
    rows = await FixtureTicketRosterRepository(authority).load(_host);
  });
  tearDown(() => authority.dispose());

  for (final scenario in [
    (id: 'demo-application-03', action: TicketReversalAction.returnToPending),
    (
      id: 'demo-application-11',
      action: TicketReversalAction.acceptCancellation,
    ),
    (id: 'demo-application-06', action: TicketReversalAction.recordRefund),
  ]) {
    test('허용 상태의 ${scenario.action.name}도 입장 수가 있으면 거절한다', () {
      authority.assign(_host, _host.actorId);
      final actor = authority.resolveActor(_host.concertId, _host.actorId);
      final row = rows.singleWhere((row) => row.id == scenario.id);
      TicketApplicant withEntryCount(int count) => TicketApplicant(
        id: row.id,
        concertId: row.concertId,
        maskedLabel: row.maskedLabel,
        phoneSuffix: row.phoneSuffix,
        depositorLabel: row.depositorLabel,
        quantity: row.quantity,
        requestedAmount: row.requestedAmount,
        depositedAmount: row.depositedAmount,
        enteredCount: count,
        bandId: row.bandId,
        bandLabel: row.bandLabel,
        requestedAt: row.requestedAt,
        channel: row.channel,
        status: row.status,
        cancellation: row.cancellation,
      );
      expect(
        ticketReversalFor(actor, withEntryCount(0), scenario.action),
        isNotNull,
      );
      expect(
        ticketReversalFor(actor, withEntryCount(1), scenario.action),
        isNull,
      );
    });
  }

  test('온라인 입금 복원은 현재 계좌 주인만 실행할 수 있다', () {
    final row = rows.singleWhere((row) => row.id == 'demo-application-03');
    final before = authority.resolveActor(_host.concertId, _host.actorId);
    expect(
      ticketReversalFor(before, row, TicketReversalAction.returnToPending),
      isNull,
    );

    authority.assign(_host, _host.actorId);
    final after = authority.resolveActor(_host.concertId, _host.actorId);
    expect(
      ticketReversalFor(after, row, TicketReversalAction.returnToPending),
      (
        status: TicketApplicationStatus.pending,
        cancellation: TicketCancellationStatus.none,
        depositedAmount: 0,
      ),
    );
  });

  test('주최자는 요청된 미입금 신청을 취소할 수 있다', () {
    final row = rows.singleWhere((row) => row.id == 'demo-application-01');
    final actor = authority.resolveActor(_host.concertId, _host.actorId);

    expect(
      ticketReversalFor(actor, row, TicketReversalAction.acceptCancellation),
      (
        status: TicketApplicationStatus.cancelled,
        cancellation: TicketCancellationStatus.completed,
        depositedAmount: 0,
      ),
    );
  });

  test('일부 입장한 신청은 모든 취소·복원·환불 전이를 거절한다', () {
    authority.assign(_host, _host.actorId);
    final actor = authority.resolveActor(_host.concertId, _host.actorId);
    final row = rows.singleWhere((row) => row.id == 'demo-application-05');

    for (final action in TicketReversalAction.values) {
      expect(ticketReversalFor(actor, row, action), isNull);
    }
  });

  test('입금 여부 미확인 건을 환불 완료로 기록하지 않는다', () {
    authority.assign(_host, _host.actorId);
    final actor = authority.resolveActor(_host.concertId, _host.actorId);
    final row = rows.singleWhere((row) => row.id == 'demo-application-07');

    expect(
      ticketReversalFor(actor, row, TicketReversalAction.recordRefund),
      isNull,
    );
  });

  test('환불 필요 건은 현재 계좌 주인만 외부 환불 완료를 기록한다', () {
    final row = rows.singleWhere((row) => row.id == 'demo-application-06');
    authority.assign(_host, 'demo-member-a');
    final host = authority.resolveActor(_host.concertId, _host.actorId);
    final owner = authority.resolveActor(_host.concertId, 'demo-member-a');

    expect(
      ticketReversalFor(host, row, TicketReversalAction.recordRefund),
      isNull,
    );
    expect(ticketReversalFor(owner, row, TicketReversalAction.recordRefund), (
      status: TicketApplicationStatus.cancelled,
      cancellation: TicketCancellationStatus.completed,
      depositedAmount: 30000,
    ));
  });
}
