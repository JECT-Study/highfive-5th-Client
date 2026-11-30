import 'ticket_account_owner.dart';
import 'ticket_team_totals.dart';

/// 호출자의 역할을 신뢰하지 않고 저장소에서 현재 권한을 확인한다.
typedef TicketRosterScope = TicketOwnerScope;

enum TicketRosterFailureReason { denied, unavailable, expired }

class TicketRosterFailure implements Exception {
  const TicketRosterFailure(this.reason, {this.readTotals});
  final TicketRosterFailureReason reason;
  final TicketTeamTotals? Function()? readTotals;
  TicketTeamTotals? get totals => readTotals?.call();
}
