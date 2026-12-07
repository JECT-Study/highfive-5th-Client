import '../../models/live_booking.dart';
import '../services/booking_management_service.dart';

class BookingManagementRepository {
  BookingManagementRepository(this._service);

  final BookingManagementService _service;

  Future<LiveBookingList> list(
    int concertId, {
    LiveBookingStatus? status,
    String keyword = '',
  }) async {
    final data = await _service.list(concertId, status: status?.code);
    // 명단 전체를 조회할 수 있으므로 입금자명을 요청 URL에 보내지 않는다.
    final search = keyword.trim().toLowerCase();
    return _decode(() {
      final counts = data['counts'] as Map<String, dynamic>;
      final bookings = (data['bookings'] as List)
          .cast<Map<String, dynamic>>()
          .map(_booking)
          .toList();
      if ({for (final item in bookings) item.bookingId}.length !=
          bookings.length) {
        throw const FormatException('관객 신청 ID가 중복됐습니다.');
      }
      return LiveBookingList(
        bookings: List.unmodifiable(
          bookings.where(
            (booking) => booking.depositorName.toLowerCase().contains(search),
          ),
        ),
        canManagePayment: data['canManagePayment'] as bool,
        canViewPhone: data['canViewPhone'] as bool,
        counts: Map.unmodifiable({
          for (final count in counts.entries)
            _status(count.key): count.value as int,
        }),
      );
    });
  }

  Future<LiveBookingSummary> summary(int concertId) async {
    final data = await _service.summary(concertId);
    return _decode(
      () => LiveBookingSummary(
        total: _amount(data['total'] as Map<String, dynamic>),
        none: _amount(data['none'] as Map<String, dynamic>),
        bands: List.unmodifiable(
          (data['bands'] as List).cast<Map<String, dynamic>>().map(
            (band) => LiveBandAmount(
              bandId: band['bandId'] as int,
              bandName: band['bandName'] as String,
              amount: _amount(band['amount'] as Map<String, dynamic>),
            ),
          ),
        ),
      ),
    );
  }

  /// 전체 전화번호는 요청한 신청 건과 일치할 때만 호출자에게 한 번 전달한다.
  Future<String> phone(int concertId, int bookingId) async {
    final data = await _service.phone(concertId, bookingId);
    if (data['bookingId'] == bookingId && data['phone'] is String) {
      final phone = data['phone'] as String;
      if (RegExp(r'^01[0-9]{8,9}$').hasMatch(phone)) return phone;
    }
    throw const FormatException('전화번호 응답을 확인할 수 없습니다.');
  }

  Future<void> confirm(int concertId, List<int> bookingIds) async {
    final ids = List<int>.unmodifiable(bookingIds);
    if (ids.isEmpty ||
        ids.any((id) => id <= 0) ||
        ids.toSet().length != ids.length) {
      throw const FormatException('입금 확인할 신청을 다시 선택해 주세요.');
    }
    final data = await _service.confirm(concertId, ids);
    if (data['confirmedCount'] != ids.length) {
      throw const FormatException('입금 확인 결과를 확인할 수 없습니다.');
    }
  }

  Future<void> revertPayment(int concertId, int bookingId) async {
    await _service.revertPayment(concertId, bookingId);
  }

  Future<void> completeCancellation(int concertId, int bookingId) async {
    await _service.completeCancellation(concertId, bookingId);
  }

  static LiveBookingStatus _status(String code) =>
      LiveBookingStatus.values.firstWhere((status) => status.code == code);

  static LiveBooking _booking(Map<String, dynamic> item) {
    final last4 = item['phoneLast4'] as String;
    final id = item['bookingId'] as int;
    if (id <= 0 || !RegExp(r'^[0-9]{4}$').hasMatch(last4)) {
      throw const FormatException('신청 정보가 올바르지 않습니다.');
    }
    return LiveBooking(
      bookingId: id,
      name: item['name'] as String,
      quantity: item['quantity'] as int,
      status: _status(item['status'] as String),
      payType: switch (item['payType']) {
        'ONLINE' => LiveBookingPayType.online,
        'ONSITE' => LiveBookingPayType.onsite,
        _ => throw const FormatException('알 수 없는 신청 방식입니다.'),
      },
      cancelState: switch (item['cancelState']) {
        null => null,
        'CANCEL_DONE' => LiveBookingCancelState.cancelDone,
        'REFUND_NEEDED' => LiveBookingCancelState.refundNeeded,
        'PAYMENT_CHECK_NEEDED' => LiveBookingCancelState.paymentCheckNeeded,
        _ => throw const FormatException('알 수 없는 취소 처리 상태입니다.'),
      },
      phoneLast4: last4,
      depositorName: item['depositorName'] as String,
      invitedBandName: item['invitedBandName'] as String?,
      amount: item['amount'] as int,
      appliedAt: _instant(item['appliedAt'] as String),
      paidAt: switch (item['paidAt'] as String?) {
        final value? => _instant(value),
        null => null,
      },
      canceledAt: switch (item['canceledAt'] as String?) {
        final value? => _instant(value),
        null => null,
      },
    );
  }

  static LiveBookingAmount _amount(Map<String, dynamic> value) =>
      LiveBookingAmount(
        amount: value['amount'] as int,
        canceledAmount: value['canceledAmount'] as int,
        canceledQuantity: value['canceledQuantity'] as int,
      );

  // 서버 LocalDateTime은 한국 시각이다. 기기 시간대로 해석하지 않는다.
  static DateTime _instant(String value) {
    final hasOffset = RegExp(
      r'(?:Z|[+-][0-9]{2}:?[0-9]{2})$',
      caseSensitive: false,
    ).hasMatch(value);
    return DateTime.parse(hasOffset ? value : '$value+09:00').toUtc();
  }

  // 디코딩 실패에 관객 이름·연락처를 포함한 원본 JSON을 노출하지 않는다.
  static T _decode<T>(T Function() read) {
    try {
      return read();
    } on TypeError {
      throw const FormatException('관객 관리 응답 형식이 올바르지 않습니다.');
    } on StateError {
      throw const FormatException('관객 관리 응답에 알 수 없는 값이 있습니다.');
    } on FormatException {
      throw const FormatException('관객 관리 응답 값을 확인할 수 없습니다.');
    }
  }
}
