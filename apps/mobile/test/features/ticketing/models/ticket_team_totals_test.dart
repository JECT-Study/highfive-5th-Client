import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/models/ticket_applicant.dart';
import 'package:highfive/features/ticketing/models/ticket_team_totals.dart';

void main() {
  TicketApplicant row(
    String id,
    String band,
    TicketApplicationStatus status, {
    int paid = 0,
    int entered = 0,
  }) => TicketApplicant(
    id: id,
    concertId: 'demo-concert',
    maskedLabel: '가상 관객',
    phoneSuffix: '0000',
    depositorLabel: null,
    quantity: 3,
    requestedAmount: 45000,
    depositedAmount: paid,
    enteredCount: entered,
    bandId: band,
    bandLabel: band,
    requestedAt: DateTime.utc(2030),
    channel: TicketApplicationChannel.online,
    status: status,
    cancellation: TicketCancellationStatus.none,
  );

  test('부분 입장은 입장 인원만, 모집 금액은 취소를 뺀 실제 입금액만 센다', () {
    final totals = TicketTeamTotals.fromRows([
      row('1', 'b', TicketApplicationStatus.entered, paid: 45000, entered: 1),
      row('2', 'a', TicketApplicationStatus.confirmed, paid: 30000),
      row('3', 'b', TicketApplicationStatus.pending, paid: 15000),
      row('4', 'a', TicketApplicationStatus.cancelled, paid: 45000),
      row('5', 'a', TicketApplicationStatus.entered, paid: 45000, entered: 3),
    ]);
    expect(totals.amount, 120000);
    expect(totals.entered, 4);
    expect(totals.teams, [
      (bandId: 'a', label: 'a', amount: 75000, entered: 3),
      (bandId: 'b', label: 'b', amount: 45000, entered: 1),
    ]);
  });

  test('허용된 행이 없으면 다른 팀의 존재나 금액을 드러내지 않는다', () {
    final totals = TicketTeamTotals.fromRows([]);
    expect(totals.teams, isEmpty);
    expect((totals.amount, totals.entered), (0, 0));
  });
}
