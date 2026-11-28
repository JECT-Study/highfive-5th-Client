import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/entry_ticket.dart';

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
          (_allowed(requested) && requested.concertId == concertId)) {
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
    if (!_allowed(requested)) return;
    if (_operators.remove((requested.concertId, requested.actorId))) {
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

  bool _allowed(EntryScope requested) =>
      !_disposed &&
      identical(requested, _scope) &&
      _operators.contains((requested.concertId, requested.actorId));

  EntryResult inspect(EntryScope requested, String ticketId) =>
      _inspect(requested, ticketId, clock());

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
    }
  }
}
