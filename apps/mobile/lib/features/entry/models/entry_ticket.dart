/// 합성 운영 세션의 임대 범위. 같은 계정으로 돌아와도 이전 화면은 재사용하지 않는다.
class EntryScope {
  const EntryScope(this.concertId, this.actorId, this.generation);

  final String concertId;
  final String actorId;
  final int generation;
}

enum EntryBookingStatus { confirmed, pending, cancelled }

class EntryBooking {
  const EntryBooking({
    required this.id,
    required this.concertId,
    required this.name,
    required this.phoneSuffix,
    required this.band,
    required this.status,
  });

  final String id;
  final String concertId;
  final String name;
  final String phoneSuffix;
  final String band;
  final EntryBookingStatus status;

  EntryBooking withStatus(EntryBookingStatus status) => EntryBooking(
    id: id,
    concertId: concertId,
    name: name,
    phoneSuffix: phoneSuffix,
    band: band,
    status: status,
  );
}

/// 명세 없음: 합성 프리뷰는 신청 하나의 각 매수를 서로 다른 티켓 단위로 취급한다.
/// 실제 QR 포맷 또는 서버의 부분 입장 정책을 뜻하지 않는다.
class EntryTicket {
  const EntryTicket({
    required this.id,
    required this.bookingId,
    required this.expiresAt,
  });

  final String id;
  final String bookingId;
  final DateTime expiresAt;
}

enum EntryVerdict {
  ready,
  admitted,
  duplicate,
  wrongConcert,
  unknown,
  expired,
  denied,
  cancelled,
  unpaid,
}

class EntryGuest {
  const EntryGuest({
    required this.ticketId,
    required this.booking,
    required this.quantity,
    required this.remaining,
  });

  final String ticketId;
  final EntryBooking booking;
  final int quantity;
  final int remaining;
}

class EntryResult {
  const EntryResult(this.verdict, {this.guest, this.enteredAt});

  final EntryVerdict verdict;
  final EntryGuest? guest;
  final DateTime? enteredAt;
}

class EntryTotals {
  const EntryTotals({required this.entered, required this.confirmed});

  final int entered;
  final int confirmed;
}
