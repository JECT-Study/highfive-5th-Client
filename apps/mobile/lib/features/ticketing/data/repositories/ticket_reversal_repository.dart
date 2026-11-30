import '../../models/ticket_reversal.dart';
import '../../models/ticket_reversal_state.dart';
import '../../models/ticket_roster_scope.dart';

abstract interface class TicketReversalRepository {
  Future<void> reverse(
    TicketRosterScope scope,
    String applicationId,
    TicketReversalAction action,
  );

  Future<TicketReversalSnapshot> readReversalState(TicketRosterScope scope);
}
