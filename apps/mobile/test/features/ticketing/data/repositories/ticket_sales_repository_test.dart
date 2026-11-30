import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/data/repositories/ticket_sales_repository.dart';
import 'package:highfive/features/ticketing/models/ticket_role.dart';
import 'package:highfive/features/ticketing/models/ticket_sales_status.dart';
import 'package:highfive/features/ticketing/models/ticket_schedule.dart';

void main() {
  const host = (
    concertId: ticketPreviewConcertId,
    actorId: ticketPreviewActorId,
    role: TicketRole.organizer,
  );
  final start = DateTime.utc(2030, 10, 20, 18);
  final schedule = TicketSchedule(
    performanceStartsAt: start,
    performanceEndsAt: start.add(const Duration(hours: 2)),
    registrationClosesAt: start.subtract(const Duration(minutes: 10)),
    refundClosesAt: start.subtract(const Duration(days: 1)),
  );

  test('멈춘 신청만 재개하고 마감한 페이지는 다시 열지 않는다', () {
    final repo = TicketSalesRepository(now: () => DateTime.utc(2030));
    TicketSalesStatus change(TicketSalesAction a) =>
        repo.change(host, schedule, a);
    expect(change(TicketSalesAction.pause), TicketSalesStatus.paused);
    expect(change(TicketSalesAction.resume), TicketSalesStatus.open);
    expect(change(TicketSalesAction.close), TicketSalesStatus.closed);
    expect(change(TicketSalesAction.resume), TicketSalesStatus.closed);
  });

  test('확인창을 띄운 뒤 마감 시각에 도달하면 재개가 거부된다', () {
    var now = schedule.registrationClosesAt.subtract(
      const Duration(microseconds: 1),
    );
    final repo = TicketSalesRepository(now: () => now);
    expect(
      repo.change(host, schedule, TicketSalesAction.pause),
      TicketSalesStatus.paused,
    );
    now = schedule.registrationClosesAt;
    expect(
      repo.change(host, schedule, TicketSalesAction.resume),
      TicketSalesStatus.closed,
    );
    now = now.subtract(const Duration(days: 1));
    expect(repo.read(host, schedule), TicketSalesStatus.closed);
  });

  test('다른 공연·멤버·위조 역할로는 대표자 상태를 바꾸지 못한다', () {
    final repo = TicketSalesRepository(now: () => DateTime.utc(2030));
    for (final scope in [
      (concertId: 'other', actorId: host.actorId, role: host.role),
      (concertId: host.concertId, actorId: 'demo-member-a', role: host.role),
      (
        concertId: host.concertId,
        actorId: host.actorId,
        role: TicketRole.member,
      ),
    ]) {
      expect(
        () => repo.change(scope, schedule, TicketSalesAction.close),
        throwsStateError,
      );
    }
    expect(repo.read(host, schedule), TicketSalesStatus.open);
  });
}
