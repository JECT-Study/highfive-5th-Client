/// 공연에 참여한 팀 멤버가 조회한 인원. 모두 신청 건수가 아닌 티켓 매수다.
class LiveEntryStatus {
  const LiveEntryStatus({
    required this.confirmedCount,
    required this.enteredCount,
    required this.salesLimit,
    required this.overLimit,
  });

  final int confirmedCount;
  final int enteredCount;
  final int salesLimit;
  final bool overLimit;
}

class LiveEntryGuest {
  const LiveEntryGuest({
    required this.bookingId,
    required this.name,
    this.depositorName,
    required this.phoneLast4,
    required this.quantity,
    required this.remainingCount,
    required this.status,
    this.cancelState,
    this.invitedBandName,
    this.amount,
  });

  final int bookingId;
  final String name;
  final String? depositorName;
  final String phoneLast4;
  final int quantity;
  // 관객 명단은 잔여 인원을 생략한다. 입장 영수증에는 실제 값이 온다.
  final int? remainingCount;
  final String status;
  final String? cancelState;
  final String? invitedBandName;
  // 명단의 신청 전체 금액. 입장 영수증은 이 값을 제공하지 않는다.
  final int? amount;

  // 현장 신청은 첫 입장 시 전체 입금이 기록된다. 다음 사람은 PAID로 조회된다.
  bool get requiresPaymentCheck => status == 'ONSITE';

  // 여러 장을 신청하면 첫 입장 뒤에도 남은 인원이 있을 수 있다.
  bool get canEnter =>
      (remainingCount == null || remainingCount! > 0) &&
      (status == 'PAID' || status == 'ONSITE' || status == 'ENTERED');

  LiveEntryGuest withNoRemaining() => LiveEntryGuest(
    bookingId: bookingId,
    name: name,
    depositorName: depositorName,
    phoneLast4: phoneLast4,
    quantity: quantity,
    remainingCount: 0,
    status: status,
    cancelState: cancelState,
    invitedBandName: invitedBandName,
    amount: amount,
  );
}

class LiveEntryReceipt {
  const LiveEntryReceipt({required this.guest, required this.enteredAt});
  final LiveEntryGuest guest;
  final String enteredAt;
}
