import '../../models/ticket_role.dart';
import '../../models/ticket_sales_status.dart';
import '../../models/ticket_schedule.dart';

class TicketSalesRepository {
  TicketSalesRepository({required this.now});

  final DateTime Function() now;
  final _statuses = <String, TicketSalesStatus>{};
  bool _disposed = false;

  void dispose() {
    _disposed = true;
    _statuses.clear();
  }

  static DateTime cutoff(TicketSchedule schedule) =>
      schedule.registrationClosesAt.isBefore(schedule.performanceStartsAt)
      ? schedule.registrationClosesAt
      : schedule.performanceStartsAt;

  TicketSalesStatus read(TicketPageScope scope, TicketSchedule schedule) {
    if (_disposed) throw StateError('종료된 티켓 미리보기 세션이에요.');
    if (scope.concertId != ticketPreviewConcertId ||
        scope.actorId != ticketPreviewActorId ||
        scope.role != TicketRole.organizer) {
      throw StateError('판매 관리 권한이 없어요.');
    }
    // 화면이 멈춰 타이머가 늦어졌더라도 조회·명령 경계에서 같은 기준을 다시 확인한다.
    if (!now().isBefore(cutoff(schedule))) {
      _statuses[scope.concertId] = TicketSalesStatus.closed;
    }
    return _statuses[scope.concertId] ?? TicketSalesStatus.open;
  }

  TicketSalesStatus change(
    TicketPageScope scope,
    TicketSchedule schedule,
    TicketSalesAction action,
  ) {
    final status = read(scope, schedule);
    return _statuses[scope.concertId] = switch ((status, action)) {
      (TicketSalesStatus.open, TicketSalesAction.pause) =>
        TicketSalesStatus.paused,
      (TicketSalesStatus.paused, TicketSalesAction.resume) =>
        TicketSalesStatus.open,
      (_, TicketSalesAction.close) => TicketSalesStatus.closed,
      _ => status,
    };
  }
}
