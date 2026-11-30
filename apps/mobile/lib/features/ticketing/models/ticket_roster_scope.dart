import 'ticket_account_owner.dart';

/// 호출자의 역할을 신뢰하지 않고 저장소에서 현재 권한을 확인한다.
typedef TicketRosterScope = TicketOwnerScope;

enum TicketRosterFailureReason { denied, unavailable }

class TicketRosterFailure implements Exception {
  const TicketRosterFailure(this.reason);

  final TicketRosterFailureReason reason;
}
