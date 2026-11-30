import 'ticket_applicant.dart';

/// 명세 없음: 입장 담당자에게 전달하는 합성 조회 전용 값. QR 자격 증명이 아니다.
/// 연락처·입금자·계좌·금액·실제 QR payload를 포함하지 않는다.
/// snapshot은 권한 증명이 아니다. 입금 취소·환불 뒤에는 저장소에서 다시 읽어야 한다.
class TicketEntryPreview {
  TicketEntryPreview.fromApplicant(TicketApplicant applicant)
    : _applicant = applicant,
      applicationId = applicant.id,
      bandId = applicant.bandId,
      status = applicant.status,
      quantity = applicant.quantity,
      enteredCount = applicant.enteredCount,
      _eligible =
          (applicant.status == TicketApplicationStatus.confirmed ||
              applicant.status == TicketApplicationStatus.entered) &&
          applicant.cancellation == TicketCancellationStatus.none &&
          applicant.enteredCount < applicant.quantity;

  final String applicationId;
  final String bandId;
  final TicketApplicationStatus status;
  final int quantity;
  final int enteredCount;
  final TicketApplicant _applicant;
  final bool _eligible;
  bool get qrEligible => _applicant.isReadable && _eligible;

  int get remainingCount => _applicant.isReadable ? quantity - enteredCount : 0;
}
