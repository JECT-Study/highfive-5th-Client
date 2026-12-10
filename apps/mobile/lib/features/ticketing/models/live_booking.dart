enum LiveBookingStatus {
  paymentPending('PAYMENT_PENDING'),
  paid('PAID'),
  onsite('ONSITE'),
  entered('ENTERED'),
  canceled('CANCELED');

  const LiveBookingStatus(this.code);
  final String code;
}

enum LiveBookingPayType { online, onsite }

enum LiveBookingCancelState { refundNeeded, paymentCheckNeeded, cancelDone }

class LiveBooking {
  const LiveBooking({
    required this.bookingId,
    required this.name,
    required this.phoneLast4,
    required this.status,
    required this.quantity,
    required this.depositorName,
    this.invitedBandId,
    this.invitedBandName,
    required this.amount,
    required this.payType,
    this.cancelState,
    required this.appliedAt,
    this.paidAt,
    this.canceledAt,
  });

  final int bookingId;
  final String name;
  final String phoneLast4;
  final LiveBookingStatus status;
  final int quantity;
  final String depositorName;
  final int? invitedBandId;
  final String? invitedBandName;
  final int amount;
  final LiveBookingPayType payType;
  final LiveBookingCancelState? cancelState;
  final DateTime appliedAt;
  final DateTime? paidAt;
  final DateTime? canceledAt;

  bool matchesName(String normalizedKeyword) =>
      name.toLowerCase().contains(normalizedKeyword) ||
      depositorName.toLowerCase().contains(normalizedKeyword);

  bool get canConfirm =>
      status == LiveBookingStatus.paymentPending &&
      payType == LiveBookingPayType.online;
  bool get canRevert =>
      status == LiveBookingStatus.paid &&
      payType == LiveBookingPayType.online &&
      amount > 0;
  bool get canCompleteCancellation =>
      status == LiveBookingStatus.canceled &&
      (cancelState == LiveBookingCancelState.refundNeeded ||
          cancelState == LiveBookingCancelState.paymentCheckNeeded);
}

class LiveBookingList {
  const LiveBookingList({
    required this.counts,
    required this.canManagePayment,
    required this.canViewPhone,
    required this.bookings,
  });
  final Map<LiveBookingStatus, int> counts;
  final bool canManagePayment;
  final bool canViewPhone;
  final List<LiveBooking> bookings;
}

class LiveBookingAmount {
  const LiveBookingAmount({
    required this.amount,
    required this.canceledAmount,
    required this.canceledQuantity,
  });
  final int amount;
  final int canceledAmount;
  final int canceledQuantity;
}

class LiveBandAmount {
  const LiveBandAmount({
    required this.bandId,
    required this.bandName,
    required this.amount,
  });
  final int bandId;
  final String bandName;
  final LiveBookingAmount amount;
}

class LiveBookingSummary {
  const LiveBookingSummary({
    required this.total,
    required this.bands,
    required this.none,
  });
  final LiveBookingAmount total;
  final List<LiveBandAmount> bands;
  final LiveBookingAmount none;
}
