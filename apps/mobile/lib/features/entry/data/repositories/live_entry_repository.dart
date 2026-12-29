import '../../models/live_entry.dart';
import '../services/live_entry_service.dart';

/// 세션 데이터를 보관하지 않고 서버 응답을 화면 모델로 변환한다.
class LiveEntryRepository {
  LiveEntryRepository(this._service);
  final LiveEntryService _service;

  Future<LiveEntryStatus> status(int concertId) async {
    final data = await _service.status(concertId);
    if (data
        case {
          'confirmedCount': final int confirmed,
          'enteredCount': final int entered,
          'salesLimit': final int limit,
          'overLimit': final bool overLimit,
        }
        when confirmed >= 0 && entered >= 0 && limit >= 0) {
      return LiveEntryStatus(
        confirmedCount: confirmed,
        enteredCount: entered,
        salesLimit: limit,
        overLimit: overLimit,
      );
    }
    throw const FormatException('입장 현황 형식을 확인해 주세요.');
  }

  Future<List<LiveEntryGuest>> search(int concertId, String keyword) async {
    final query = keyword.trim().toLowerCase();
    if (query.isEmpty) return const [];
    // 검색어를 서버에 보내지 않고 접근이 허용된 명단에서만 찾는다.
    final data = await _service.bookings(concertId);
    if (data case {'bookings': final List<Object?> bookings}) {
      return bookings
          .map(_guest)
          .where(
            (row) =>
                row.name.toLowerCase().contains(query) ||
                (row.depositorName?.toLowerCase().contains(query) ?? false) ||
                row.phoneLast4 == query,
          )
          .toList(growable: false);
    }
    throw const FormatException('입장 검색 결과 형식을 확인해 주세요.');
  }

  Future<LiveEntryReceipt> scan(int concertId, String token) async =>
      _receipt(await _service.scan(concertId, token));

  Future<LiveEntryReceipt> enterBooking(int concertId, int bookingId) async {
    final receipt = _receipt(await _service.enterBooking(concertId, bookingId));
    if (receipt.guest.bookingId != bookingId) {
      throw const FormatException('입장 처리한 신청을 확인해 주세요.');
    }
    return receipt;
  }

  LiveEntryReceipt _receipt(Map<String, dynamic> data) {
    if (data case {'enteredAt': final String enteredAt, 'remainingCount': int()}
        when enteredAt.isNotEmpty) {
      return LiveEntryReceipt(guest: _guest(data), enteredAt: enteredAt);
    }
    throw const FormatException('입장 결과 형식을 확인해 주세요.');
  }

  LiveEntryGuest _guest(Object? row) {
    if (row
        case {
          'bookingId': final int id,
          'name': final String name,
          'phoneLast4': final String last4,
          'quantity': final int quantity,
          'status': final String status,
        }
        when id > 0 && quantity > 0) {
      final remaining = row['remainingCount'];
      final amount = row['amount'];
      // 전체 번호·잘못된 타입이 전달되어도 화면이나 오류에 노출하지 않는다.
      if (RegExp(r'^\d{4}$').hasMatch(last4) &&
          row['invitedBandName'] is String? &&
          row['depositorName'] is String? &&
          row['cancelState'] is String? &&
          (amount == null || (amount is int && amount >= 0)) &&
          (remaining == null ||
              (remaining is int && remaining >= 0 && remaining <= quantity))) {
        return LiveEntryGuest(
          bookingId: id,
          name: name,
          depositorName: row['depositorName'] as String?,
          phoneLast4: last4,
          quantity: quantity,
          remainingCount: remaining as int?,
          status: status,
          cancelState: row['cancelState'] as String?,
          amount: amount as int?,
          invitedBandName: row['invitedBandName'] as String?,
        );
      }
    }
    throw const FormatException('관객의 입장 정보를 확인해 주세요.');
  }
}
