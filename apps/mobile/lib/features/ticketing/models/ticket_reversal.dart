import 'ticket_account_owner.dart';
import 'ticket_applicant.dart';
import 'ticket_role.dart';

/// 명세 없음: 실제 환불·푸시 요청이 아니라 합성 명단에 적용하는 전이다.
enum TicketReversalAction { returnToPending, acceptCancellation, recordRefund }

typedef TicketReversal = ({
  TicketApplicationStatus status,
  TicketCancellationStatus cancellation,
  int depositedAmount,
});

/// 표시와 실제 명령이 같은 전이 규칙을 쓴다. 명령은 현재 actor와 원본 행으로 재평가한다.
TicketReversal? ticketReversalFor(
  TicketAccountActor actor,
  TicketApplicant row,
  TicketReversalAction action,
) {
  if (actor.concertId != row.concertId ||
      actor.role == TicketRole.outsider ||
      row.enteredCount != 0 ||
      row.status == TicketApplicationStatus.entered) {
    return null;
  }
  final canVerify = row.channel == TicketApplicationChannel.online
      ? actor.isAccountOwner
      : actor.role == TicketRole.member || actor.role == TicketRole.organizer;
  switch (action) {
    case TicketReversalAction.returnToPending:
      if (!canVerify ||
          row.status != TicketApplicationStatus.confirmed ||
          row.cancellation != TicketCancellationStatus.none) {
        return null;
      }
      return (
        status: TicketApplicationStatus.pending,
        cancellation: TicketCancellationStatus.none,
        depositedAmount: 0,
      );
    case TicketReversalAction.acceptCancellation:
      if ((!actor.canManageAccountOwner && !actor.isAccountOwner) ||
          row.cancellation != TicketCancellationStatus.requested ||
          row.status == TicketApplicationStatus.cancelled) {
        return null;
      }
      return (
        status: TicketApplicationStatus.cancelled,
        cancellation: row.depositedAmount > 0
            ? TicketCancellationStatus.refundRequired
            : TicketCancellationStatus.completed,
        depositedAmount: row.depositedAmount,
      );
    case TicketReversalAction.recordRefund:
      if (!actor.isAccountOwner ||
          row.status != TicketApplicationStatus.cancelled ||
          row.cancellation != TicketCancellationStatus.refundRequired) {
        return null;
      }
      return (
        status: row.status,
        cancellation: TicketCancellationStatus.completed,
        depositedAmount: row.depositedAmount,
      );
  }
}
