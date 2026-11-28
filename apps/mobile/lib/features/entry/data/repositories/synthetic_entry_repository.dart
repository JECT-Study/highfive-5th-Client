import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/entry_ticket.dart';
import '../../models/onsite_application.dart';

/// JECT-171 dev 전용 메모리 원장. 네트워크·카메라·실제 QR·영속 저장소와 연결하지 않는다.
/// 동기식 검사와 기록 사이에는 await가 없어 같은 단위의 연속 확정도 한 번만 소비한다.
class SyntheticEntryRepository {
  SyntheticEntryRepository({required this.clock}) {
    final expiry = DateTime.utc(2026, 11, 29);
    _bookings.addAll({
      for (final booking in [
        const EntryBooking(
          id: 'demo-booking-pair',
          concertId: 'demo-concert',
          name: '가상 관객',
          phoneSuffix: '0001',
          band: '합성 밴드',
          status: EntryBookingStatus.confirmed,
        ),
        for (final status in EntryBookingStatus.values)
          EntryBooking(
            id: 'demo-booking-${status.name}',
            concertId: 'demo-concert',
            name: switch (status) {
              EntryBookingStatus.confirmed => '가상 관객',
              EntryBookingStatus.pending => '입금 대기 가명',
              EntryBookingStatus.cancelled => '취소 가명',
            },
            phoneSuffix: '000${status.index + 2}',
            band: '합성 밴드',
            status: status,
          ),
        const EntryBooking(
          id: 'demo-booking-other',
          concertId: 'demo-other-concert',
          name: '다른 공연 가명',
          phoneSuffix: '0003',
          band: '예시 밴드',
          status: EntryBookingStatus.confirmed,
        ),
      ])
        booking.id: booking,
    });
    _tickets.addAll({
      for (final ticket in [
        EntryTicket(
          id: 'demo-unit-1',
          bookingId: 'demo-booking-pair',
          expiresAt: expiry,
        ),
        EntryTicket(
          id: 'demo-unit-2',
          bookingId: 'demo-booking-pair',
          expiresAt: expiry,
        ),
        EntryTicket(
          id: 'demo-expired',
          bookingId: 'demo-booking-confirmed',
          expiresAt: DateTime.utc(2026, 11, 28, 8),
        ),
        for (final status in [
          EntryBookingStatus.pending,
          EntryBookingStatus.cancelled,
        ])
          EntryTicket(
            id: 'demo-${status.name}',
            bookingId: 'demo-booking-${status.name}',
            expiresAt: expiry,
          ),
        EntryTicket(
          id: 'demo-other',
          bookingId: 'demo-booking-other',
          expiresAt: expiry,
        ),
      ])
        ticket.id: ticket,
    });
  }

  final DateTime Function() clock;
  final _bookings = <String, EntryBooking>{};
  final _tickets = <String, EntryTicket>{};
  final _entries = <String, DateTime>{};
  final _operators = <(String, String)>{('demo-concert', 'demo-operator')};
  // 합성 역할 계약: 현장 입금 담당은 자기 밴드만 확인한다.
  // 입금 담당이라는 이유로 _operators에 입장 권한을 추가하지 않는다.
  final _onsiteOperators = <(String, String), String>{
    ('demo-concert', 'demo-operator'): 'demo-band',
    ('demo-concert', 'demo-deposit-only'): 'demo-band',
    ('demo-concert', 'demo-other-band'): 'demo-other-band',
  };
  final _onsiteRequests = <OnsiteApplicationRequest, String?>{};
  final _transferReviews = <SyntheticTransferReview>{};
  final _closedOnsiteSales = <String>{};
  int _onsiteSequence = 0;
  final _listeners = <Object, ({EntryScope scope, void Function() callback})>{};
  EntryScope _scope = EntryScope('demo-concert', 'demo-operator', 0);
  bool _disposed = false;

  EntryScope get scope => _scope;

  /// 같은 원장의 범위별 로컬 변경 통지다. 네트워크 실시간 구독이 아니다.
  /// 권한 변경은 과거 범위에도 알리고, 데이터 변경은 현재 공연 범위에만 알린다.
  void Function() listenChanges(
    EntryScope requested,
    void Function() listener,
  ) {
    if (_disposed) return () {};
    final token = Object();
    _listeners[token] = (scope: requested, callback: listener);
    return () {
      _listeners.remove(token);
    };
  }

  void _notifyChanged({String? concertId}) {
    for (final subscription in _listeners.entries.toList()) {
      if (!_listeners.containsKey(subscription.key)) continue;
      final requested = subscription.value.scope;
      if (concertId == null ||
          ((_allowed(requested) || _onsiteBand(requested) != null) &&
              requested.concertId == concertId)) {
        try {
          subscription.value.callback();
        } catch (_) {
          // 원본 예외/스택은 관객 정보를 포함할 수 있어 보고하지 않는다.
          // 보고 핸들러의 실패도 이미 기록한 명령의 실패로 오인되지 않게 분리한다.
          scheduleMicrotask(() {
            FlutterError.reportError(
              FlutterErrorDetails(
                exception: FlutterError('Entry change listener failed.'),
                library: 'entry',
                context: ErrorDescription(
                  'while notifying local entry changes',
                ),
              ),
            );
          });
        }
      }
    }
  }

  /// 합성 계정/공연 전환. 이전 세션의 결과를 확정할 수 없도록 세대를 바꾼다.
  EntryScope activate(String concertId, String actorId) {
    if (_disposed) return _scope;
    _scope = EntryScope(concertId, actorId, _scope.generation + 1);
    _notifyChanged();
    return _scope;
  }

  void revokeOperator(EntryScope requested) {
    if (!_current(requested)) return;
    final key = (requested.concertId, requested.actorId);
    final entryRemoved = _operators.remove(key);
    final onsiteRemoved = _onsiteOperators.remove(key) != null;
    if (entryRemoved || onsiteRemoved) {
      _notifyChanged();
    }
  }

  void cancelBooking(String bookingId) {
    if (_disposed) return;
    final booking = _bookings[bookingId];
    if (booking != null && booking.status != EntryBookingStatus.cancelled) {
      _bookings[bookingId] = booking.withStatus(EntryBookingStatus.cancelled);
      _notifyChanged(concertId: booking.concertId);
    }
  }

  bool _current(EntryScope requested) =>
      !_disposed && identical(requested, _scope);

  bool _allowed(EntryScope requested) =>
      _current(requested) &&
      _operators.contains((requested.concertId, requested.actorId));

  String? _onsiteBand(EntryScope requested) => _current(requested)
      ? _onsiteOperators[(requested.concertId, requested.actorId)]
      : null;

  bool? onsiteSalesOpen(EntryScope requested) => _onsiteBand(requested) == null
      ? null
      : !_closedOnsiteSales.contains(requested.concertId);

  /// DEV 판매 제어. 마감은 신규 접수만 막으며 기존 입장 판정에는 사용하지 않는다.
  void setOnsiteSalesOpen(EntryScope requested, {required bool open}) {
    if (_onsiteBand(requested) == null) return;
    if (open) {
      _closedOnsiteSales.remove(requested.concertId);
    } else {
      _closedOnsiteSales.add(requested.concertId);
    }
    _notifyChanged(concertId: requested.concertId);
  }

  OnsiteApplicationRequest? openOnsiteApplication(EntryScope requested) {
    if (onsiteSalesOpen(requested) != true) return null;
    final request = OnsiteApplicationRequest(requested);
    _onsiteRequests[request] = null;
    return request;
  }

  void closeOnsiteApplication(OnsiteApplicationRequest request) {
    _onsiteRequests.remove(request);
  }

  /// 명세 없음: 한 합성 신청은 2매다. 같은 시트의 반복 호출은 같은 신청만 만든다.
  OnsiteVerdict createOnsiteApplication(OnsiteApplicationRequest request) {
    final requested = request.scope;
    final bandId = _onsiteBand(requested);
    if (bandId == null || !_onsiteRequests.containsKey(request)) {
      return OnsiteVerdict.denied;
    }
    final existingId = _onsiteRequests[request];
    if (existingId != null) {
      return switch (_bookings[existingId]!.status) {
        EntryBookingStatus.pending => OnsiteVerdict.pending,
        EntryBookingStatus.confirmed => OnsiteVerdict.confirmed,
        EntryBookingStatus.cancelled => OnsiteVerdict.denied,
      };
    }
    if (onsiteSalesOpen(requested) != true) return OnsiteVerdict.closed;
    final id = 'demo-onsite-${++_onsiteSequence}';
    _bookings[id] = EntryBooking(
      id: id,
      concertId: requested.concertId,
      name: '현장 합성 관객',
      phoneSuffix: '0099',
      band: bandId == 'demo-band' ? '합성 밴드' : '다른 합성 밴드',
      bandId: bandId,
      channel: EntryBookingChannel.onsite,
      status: EntryBookingStatus.pending,
    );
    for (var unit = 1; unit <= 2; unit++) {
      final ticketId = '$id-unit-$unit';
      _tickets[ticketId] = EntryTicket(
        id: ticketId,
        bookingId: id,
        expiresAt: DateTime.utc(2026, 11, 29),
      );
    }
    _onsiteRequests[request] = id;
    _notifyChanged(concertId: requested.concertId);
    if (_onsiteBand(requested) == null) return OnsiteVerdict.denied;
    // 접수 통지 중 입금 확인된 신청도 성공이다. 통지 전 pending을 고정하지 않는다.
    return switch (_bookings[id]!.status) {
      EntryBookingStatus.pending => OnsiteVerdict.pending,
      EntryBookingStatus.confirmed => OnsiteVerdict.confirmed,
      EntryBookingStatus.cancelled => OnsiteVerdict.denied,
    };
  }

  /// 입금 목록은 같은 공연·자기 밴드의 현장 신청만 노출한다.
  List<EntryBooking>? onsiteApplications(EntryScope requested) {
    final bandId = _onsiteBand(requested);
    if (bandId == null) return null;
    return [
      for (final booking in _bookings.values)
        if (booking.concertId == requested.concertId &&
            booking.bandId == bandId &&
            booking.channel == EntryBookingChannel.onsite &&
            booking.status != EntryBookingStatus.cancelled)
          booking,
    ];
  }

  SyntheticTransferReview? reviewSyntheticTransfer(
    EntryScope requested,
    String bookingId,
  ) {
    final rows = onsiteApplications(requested);
    if (rows == null ||
        !rows.any(
          (row) =>
              row.id == bookingId && row.status == EntryBookingStatus.pending,
        )) {
      return null;
    }
    final review = SyntheticTransferReview(requested, bookingId);
    _transferReviews.add(review);
    return review;
  }

  void closeSyntheticTransfer(SyntheticTransferReview review) {
    _transferReviews.remove(review);
  }

  /// VM 통지보다 먼저 재진입해도 변경 직전의 원장 권한과 상태만 사용한다.
  bool cancelReviewedApplication(SyntheticTransferReview review) {
    if (!_transferReviews.contains(review)) return false;
    final bandId = _onsiteBand(review.scope);
    final booking = _bookings[review.bookingId];
    if (bandId == null ||
        booking == null ||
        booking.concertId != review.scope.concertId ||
        booking.bandId != bandId ||
        booking.channel != EntryBookingChannel.onsite ||
        booking.status != EntryBookingStatus.pending) {
      return false;
    }
    _bookings[booking.id] = booking.withStatus(EntryBookingStatus.cancelled);
    _notifyChanged(concertId: booking.concertId);
    return true;
  }

  OnsiteVerdict confirmOnsiteDeposit(SyntheticTransferReview review) {
    final rows = onsiteApplications(review.scope);
    if (!_transferReviews.contains(review) || rows == null) {
      return OnsiteVerdict.denied;
    }
    final matches = rows.where((row) => row.id == review.bookingId);
    if (matches.isEmpty) return OnsiteVerdict.denied;
    final booking = matches.single;
    if (booking.status == EntryBookingStatus.confirmed) {
      return OnsiteVerdict.confirmed;
    }
    _bookings[booking.id] = booking.withStatus(EntryBookingStatus.confirmed);
    _notifyChanged(concertId: review.scope.concertId);
    // 통지 중 권한 상실/취소가 발생했다면 과거 상세를 성공으로 복구하지 않는다.
    final latest = onsiteApplications(review.scope);
    return latest != null &&
            latest.any(
              (row) =>
                  row.id == booking.id &&
                  row.status == EntryBookingStatus.confirmed,
            )
        ? OnsiteVerdict.confirmed
        : OnsiteVerdict.denied;
  }

  EntryResult inspect(EntryScope requested, String ticketId) =>
      _inspect(requested, ticketId, clock());

  /// 현장 확인 행의 ID를 그대로 조회한다. 이름 검색 결과의 순서로 대상을 고르지 않는다.
  EntryResult inspectBooking(EntryScope requested, String bookingId) {
    if (!_allowed(requested)) return const EntryResult(EntryVerdict.denied);
    final booking = _bookings[bookingId];
    if (booking == null) return const EntryResult(EntryVerdict.unknown);
    if (booking.concertId != requested.concertId) {
      return const EntryResult(EntryVerdict.wrongConcert);
    }
    return _searchRow(requested, booking, clock()).result;
  }

  /// null은 권한/범위 거절, 빈 목록은 미검색 또는 일치 없음이다.
  /// 이름만 검색하며 가짜 뒷자리는 동명이인 행을 식별하는 표시값이다.
  List<EntrySearchRow>? search(EntryScope requested, String query) {
    if (!_allowed(requested)) return null;
    final name = query.trim();
    if (name.isEmpty) return const [];
    final now = clock();
    return [
      for (final booking in _bookings.values)
        if (booking.concertId == requested.concertId &&
            booking.name.contains(name))
          _searchRow(requested, booking, now),
    ];
  }

  EntrySearchRow _searchRow(
    EntryScope requested,
    EntryBooking booking,
    DateTime now,
  ) {
    final units = _tickets.values
        .where((unit) => unit.bookingId == booking.id)
        .toList();
    final unused = units.where((unit) => !_entries.containsKey(unit.id));
    // 선택 시에만 다음 미사용 단위를 고른다. 확정/재시도는 이 ID를 그대로 쓴다.
    final selected = unused.isEmpty ? units.first : unused.first;
    return EntrySearchRow(
      booking: booking,
      ticketId: selected.id,
      quantity: units.length,
      remaining: unused.length,
      result: _inspect(requested, selected.id, now),
    );
  }

  EntryResult _inspect(EntryScope requested, String ticketId, DateTime now) {
    if (!_allowed(requested)) return const EntryResult(EntryVerdict.denied);
    final ticket = _tickets[ticketId];
    if (ticket == null) return const EntryResult(EntryVerdict.unknown);
    final booking = _bookings[ticket.bookingId]!;
    if (booking.concertId != requested.concertId) {
      return const EntryResult(EntryVerdict.wrongConcert);
    }
    switch (booking.status) {
      case EntryBookingStatus.pending:
        return const EntryResult(EntryVerdict.unpaid);
      case EntryBookingStatus.cancelled:
        return const EntryResult(EntryVerdict.cancelled);
      case EntryBookingStatus.confirmed:
        break;
    }
    final units = _tickets.values.where((unit) => unit.bookingId == booking.id);
    final guest = EntryGuest(
      ticketId: ticketId,
      booking: booking,
      quantity: units.length,
      remaining: units.where((unit) => !_entries.containsKey(unit.id)).length,
    );
    final enteredAt = _entries[ticketId];
    if (enteredAt != null) {
      return EntryResult(
        EntryVerdict.duplicate,
        guest: guest,
        enteredAt: enteredAt,
      );
    }
    if (!now.isBefore(ticket.expiresAt)) {
      return const EntryResult(EntryVerdict.expired);
    }
    return EntryResult(EntryVerdict.ready, guest: guest);
  }

  /// 화면의 ready 스냅샷을 신뢰하지 않고 최신 범위·권한·취소·만료·사용 이력을 읽는다.
  EntryResult admit(EntryScope requested, String ticketId) {
    final enteredAt = clock();
    final latest = _inspect(requested, ticketId, enteredAt);
    if (latest.verdict != EntryVerdict.ready) return latest;
    _entries[ticketId] = enteredAt;
    _notifyChanged(concertId: requested.concertId);
    // 통지 콜백이 같은 신청의 다른 티켓을 쓰거나 권한/취소 상태를 바꿀 수 있다.
    final current = inspect(requested, ticketId);
    if (current.verdict != EntryVerdict.duplicate) return current;
    return EntryResult(
      EntryVerdict.admitted,
      enteredAt: current.enteredAt,
      guest: current.guest,
    );
  }

  EntryTotals? totals(EntryScope requested) {
    if (!_allowed(requested)) return null;
    final confirmed = _tickets.values.where((ticket) {
      final booking = _bookings[ticket.bookingId]!;
      return booking.concertId == requested.concertId &&
          booking.status == EntryBookingStatus.confirmed;
    });
    return EntryTotals(
      entered: confirmed
          .where((ticket) => _entries.containsKey(ticket.id))
          .length,
      confirmed: confirmed.length,
    );
  }

  EntryApplicationTotals? applicationTotals(EntryScope requested) {
    if (!_allowed(requested)) return null;
    final rows = _bookings.values.where(
      (booking) =>
          booking.concertId == requested.concertId &&
          booking.status != EntryBookingStatus.cancelled,
    );
    return EntryApplicationTotals(
      applications: rows.length,
      pending: rows
          .where((booking) => booking.status == EntryBookingStatus.pending)
          .length,
    );
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    try {
      _notifyChanged();
    } finally {
      _listeners.clear();
      _entries.clear();
      _tickets.clear();
      _bookings.clear();
      _operators.clear();
      _onsiteOperators.clear();
      _onsiteRequests.clear();
      _transferReviews.clear();
      _closedOnsiteSales.clear();
    }
  }
}
