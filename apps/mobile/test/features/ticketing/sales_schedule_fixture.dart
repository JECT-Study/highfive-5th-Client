import 'package:highfive/features/ticketing/models/ticket_schedule.dart';

class SalesScheduleFixture implements TicketScheduleSource {
  const SalesScheduleFixture(this.schedule);

  final TicketSchedule schedule;

  @override
  TicketSchedule readSchedule() => schedule;
}
