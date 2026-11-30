/// 원장이 발급한 현재 객체만 허용하는 임대 범위. 필드가 같아도 다른 객체는 사용할 수 없다.
/// 같은 계정으로 돌아와도 이전 화면이나 다른 원장의 범위를 재사용하지 않는다.
class EntryScope {
  const EntryScope(this.concertId, this.actorId, this.generation);

  final String concertId;
  final String actorId;
  final int generation;
}

enum EntryBookingStatus { confirmed, pending, cancelled }

enum EntryBookingChannel { online, onsite }

class EntryBooking {
  const EntryBooking({
    required this.id,
    required this.concertId,
    required this.name,
    required this.phoneSuffix,
    required this.band,
    required this.status,
    this.bandId = 'demo-band',
    this.channel = EntryBookingChannel.online,
  });

  final String id;
  final String concertId;
  final String name;
  final String phoneSuffix;
  final String band;
  final EntryBookingStatus status;
  final String bandId;
  final EntryBookingChannel channel;

  EntryBooking withStatus(EntryBookingStatus status) => EntryBooking(
    id: id,
    concertId: concertId,
    name: name,
    phoneSuffix: phoneSuffix,
    band: band,
    status: status,
    bandId: bandId,
    channel: channel,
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

  /// 확인된 티켓 단위 중 입장한 비율. 분모가 없는 정상 상태는 0으로 표시한다.
  double get progress => confirmed == 0 ? 0 : entered / confirmed;
}

/// 신청 건수는 티켓 매수와 별개다. 공연 전체를 읽을 수 있을 때만 제공한다.
class EntryApplicationTotals {
  const EntryApplicationTotals({
    required this.applications,
    required this.pending,
  });

  final int applications;
  final int pending;
}

/// 허용된 공연의 신청별 표시. [result]는 선택할 한 티켓의 현재 조회 결과다.
/// 검색 결과 자체는 입장 승인이나 별도의 쓰기 원장이 아니다.
class EntrySearchRow {
  const EntrySearchRow({
    required this.booking,
    required this.ticketId,
    required this.quantity,
    required this.remaining,
    required this.result,
  });

  final EntryBooking booking;
  final String ticketId;
  final int quantity;
  final int remaining;
  final EntryResult result;
}
