import 'ticket_account_owner.dart';
import 'ticket_applicant.dart';
import 'ticket_role.dart';

enum TicketDepositFailureReason {
  denied,
  missing,
  notPending,
  cancellationPending,
  emptySelection,
}

class TicketDepositFailure implements Exception {
  const TicketDepositFailure(this.reason);

  final TicketDepositFailureReason reason;
}

/// 표시용 판단이며 명령 경계에서도 최신 actor와 원본 행으로 다시 적용한다.
TicketDepositFailureReason? ticketDepositRestriction(
  TicketAccountActor actor,
  TicketApplicant applicant,
) {
  if (actor.role == TicketRole.outsider ||
      actor.concertId != applicant.concertId) {
    return TicketDepositFailureReason.denied;
  }
  if (applicant.cancellation != TicketCancellationStatus.none) {
    return TicketDepositFailureReason.cancellationPending;
  }
  if (applicant.status != TicketApplicationStatus.pending) {
    return TicketDepositFailureReason.notPending;
  }
  return switch (applicant.channel) {
    TicketApplicationChannel.online =>
      actor.canConfirmOnlineDeposit ? null : TicketDepositFailureReason.denied,
    TicketApplicationChannel.onSite => null,
  };
}

String ticketDepositFailureMessage(TicketDepositFailureReason reason) =>
    switch (reason) {
      TicketDepositFailureReason.denied =>
        '온라인 입금은 현재 계좌 주인만, 현장 입금은 참여 멤버만 확인할 수 있어요.',
      TicketDepositFailureReason.missing => '신청 내역이 바뀌었어요. 명단을 다시 확인해 주세요.',
      TicketDepositFailureReason.notPending => '입금 대기 중인 신청만 확인할 수 있어요.',
      TicketDepositFailureReason.cancellationPending =>
        '취소 처리 중인 신청은 입금 확인할 수 없어요.',
      TicketDepositFailureReason.emptySelection => '입금을 확인할 신청을 선택해 주세요.',
    };
