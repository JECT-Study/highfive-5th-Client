import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/ticketing/data/repositories/booking_management_repository.dart';
import 'package:highfive/features/ticketing/models/live_booking.dart';
import 'package:highfive/features/ticketing/presentation/providers/booking_management_providers.dart';
import 'package:highfive/features/ticketing/presentation/view_models/live_booking_view_model.dart';

LiveBooking _booking(
  int id, {
  LiveBookingStatus status = LiveBookingStatus.paymentPending,
  LiveBookingPayType payType = LiveBookingPayType.online,
  int amount = 1000,
  int? bandId,
}) => LiveBooking(
  bookingId: id,
  name: '관객$id',
  phoneLast4: '0000',
  status: status,
  quantity: 1,
  depositorName: '예시$id',
  invitedBandId: bandId ?? (id == 1 ? 11 : null),
  invitedBandName: id == 1 ? '밴드' : null,
  amount: amount,
  payType: payType,
  appliedAt: DateTime.utc(2026, 12, 7),
);

LiveBookingList _list({
  bool manage = true,
  bool viewPhone = false,
  List<LiveBooking>? bookings,
}) => LiveBookingList(
  counts: {},
  canManagePayment: manage,
  canViewPhone: viewPhone,
  bookings:
      bookings ??
      [
        _booking(1),
        _booking(2),
        _booking(
          3,
          status: LiveBookingStatus.onsite,
          payType: LiveBookingPayType.onsite,
        ),
      ],
);

class _Repository extends Fake implements BookingManagementRepository {
  LiveBookingList current = _list();
  Completer<LiveBookingList>? delayedList;
  final phoneCalled = <int>[];
  final confirmations = <List<int>>[];
  final reversals = <int>[];
  final reversalReplies = <int, Completer<void>>{};
  final phoneReply = Completer<String>();
  final writeReply = Completer<void>();
  final readStarted = Completer<void>();
  int reads = 0;
  int summaries = 0;

  @override
  Future<LiveBookingList> list(
    int concertId, {
    LiveBookingStatus? status,
    String keyword = '',
  }) {
    reads++;
    if (reads == 2) readStarted.complete();
    return delayedList?.future ?? Future.value(current);
  }

  @override
  Future<LiveBookingSummary> summary(int concertId) async {
    summaries++;
    const empty = LiveBookingAmount(
      amount: 0,
      canceledAmount: 0,
      canceledQuantity: 0,
    );
    return const LiveBookingSummary(total: empty, bands: [], none: empty);
  }

  @override
  Future<String> phone(int concertId, int bookingId) {
    phoneCalled.add(bookingId);
    return phoneReply.future;
  }

  @override
  Future<void> confirm(int concertId, List<int> bookingIds) {
    confirmations.add(bookingIds);
    return writeReply.future;
  }

  @override
  Future<void> revertPayment(int concertId, int bookingId) {
    reversals.add(bookingId);
    return reversalReplies[bookingId]?.future ?? Future.value();
  }
}

void main() {
  final roster = liveBookingProvider(42);
  late _Repository repository;
  late ProviderContainer container;
  late LiveBookingViewModel model;

  Future<void> start({
    bool manage = true,
    bool phone = false,
    List<LiveBooking>? bookings,
  }) async {
    repository = _Repository()
      ..current = _list(manage: manage, viewPhone: phone, bookings: bookings);
    container = ProviderContainer(
      overrides: [
        bookingManagementRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);
    final ready = Completer<void>();
    container.listen(roster, (_, next) {
      if (next.hasValue && !ready.isCompleted) ready.complete();
    }, fireImmediately: true);
    model = container.read(roster.notifier);
    await ready.future;
  }

  test('방식별로 확인할 신청을 먼저 보이고 팀과 검색에 맞는 건수만 센다', () async {
    const onsite = LiveBookingPayType.onsite;
    await start(
      bookings: [
        _booking(11, status: LiveBookingStatus.paid, bandId: 11),
        _booking(
          12,
          status: LiveBookingStatus.paid,
          payType: onsite,
          bandId: 11,
        ),
        _booking(
          13,
          status: LiveBookingStatus.onsite,
          payType: onsite,
          bandId: 11,
        ),
        _booking(14, bandId: 11),
        _booking(15, status: LiveBookingStatus.canceled, bandId: 11),
        _booking(
          16,
          status: LiveBookingStatus.entered,
          payType: onsite,
          bandId: 11,
        ),
        _booking(17, bandId: 11),
        _booking(18, bandId: 12),
        _booking(20, bandId: 11),
      ],
    );
    model.filterBand((id: 11, label: '밴드'));
    model.search(' 예시1 ');
    final expected = {
      LiveBookingFilter.online: [14, 17, 11],
      LiveBookingFilter.onsite: [13, 12],
      LiveBookingFilter.canceled: [15],
      LiveBookingFilter.entered: [16],
      LiveBookingFilter.all: [11, 12, 13, 14, 15, 16, 17],
    };
    for (final entry in expected.entries) {
      model.filter(entry.key);
      final filtered = container.read(roster).requireValue;
      expect(filtered.visibleBookings.map((b) => b.bookingId), entry.value);
      expect(filtered.counts[entry.key], entry.value.length);
    }
    expect(repository.reads, 1);
  });

  test('입금과 전화번호 권한을 독립적으로 검사하고 화면에 없는 관객의 번호를 요청하지 않는다', () async {
    await start(manage: false, phone: true);
    expect(await model.confirm({1}), isFalse);
    expect(repository.confirmations, isEmpty);
    expect(await model.revealPhone(9), isFalse);
    final reveal = model.revealPhone(1);
    repository.phoneReply.complete('01000000000');
    expect(await reveal, isTrue);
    expect(repository.phoneCalled, [1]);
    expect(container.read(roster).requireValue.phoneNumber, '01000000000');
    repository.current = _list(manage: true, viewPhone: false);
    final refresh = model.reload();
    final updating = container.read(roster).requireValue;
    expect(updating.refreshing, isTrue);
    expect(updating.phoneNumber, isNull);
    expect(await model.revealPhone(2), isFalse);
    await refresh;
    expect(container.read(roster).requireValue.phoneNumber, isNull);
    expect(await model.revealPhone(2), isFalse);
    expect(repository.phoneCalled, [1]);
  });

  for (final phone in [true, false]) {
    test(
      '${phone ? '전화번호 조회' : '입금 처리'} 권한 거절 후 재조회 대기 중에도 이전 명단을 비운다',
      () async {
        await start(phone: true);
        model.search('관객1');
        final pending = repository.delayedList = Completer();
        final command = phone ? model.revealPhone(1) : model.confirm({1});
        final fails = expectLater(command, throwsA(isA<ApiException>()));
        const denied = ApiException(statusCode: 403, code: 'AUTH_005');
        if (phone) {
          repository.phoneReply.completeError(denied);
        } else {
          repository.writeReply.completeError(denied);
        }
        await repository.readStarted.future;
        final waiting = container.read(roster);
        pending.complete(_list(manage: false));
        await fails;
        expect(waiting.hasValue, isFalse);
        final fresh = container.read(roster).requireValue;
        expect(fresh.showPaymentDetails, isFalse);
        expect(fresh.keyword, isEmpty);
      },
    );
  }

  test('조회 중 전화번호를 닫으면 늦은 응답으로 다시 노출되지 않는다', () async {
    await start(phone: true);
    final reveal = model.revealPhone(1);
    model.hidePhone();
    repository.phoneReply.complete('01000000000');
    expect(await reveal, isFalse);
    expect(container.read(roster).requireValue.phoneNumber, isNull);
  });

  test('가장 최근 새로고침의 권한만 적용하고 검색 조건을 유지한다', () async {
    await start();
    model.search(' 관객2 ');
    final first = repository.delayedList = Completer();
    final previous = model.reload();
    final second = repository.delayedList = Completer();
    final latest = model.reload();
    second.complete(_list(manage: false));
    await latest;
    first.complete(_list(manage: true));
    await previous;
    final visible = container.read(roster).requireValue;
    expect(visible.keyword, '관객2');
    expect(visible.visibleBookings.single.bookingId, 2);
    expect(visible.list.canManagePayment, isFalse);
  });

  test('필터로 숨긴 신청의 입금 처리·번호 조회와 이전 조회 응답을 차단한다', () async {
    await start(phone: true);
    final reveal = model.revealPhone(2);
    model.filterBand((id: 11, label: '밴드'));
    repository.phoneReply.complete('01000000000');
    expect(await reveal, isFalse);
    expect(container.read(roster).requireValue.phoneNumber, isNull);
    expect(await model.confirm({1, 2}), isFalse);
    expect(await model.revealPhone(2), isFalse);
    expect(repository.confirmations, isEmpty);
    expect(repository.phoneCalled, [2]);
    expect(repository.reads, 1);
  });

  test('입금 대기 중인 온라인 신청만 일괄 처리하고 연속 클릭은 한 번만 전송한다', () async {
    await start();
    expect(await model.confirm({1, 3}), isFalse);
    expect(await model.confirm({}), isFalse);
    expect(await model.revert(3), isFalse);
    expect(await model.completeCancellation(1), isFalse);
    final first = model.confirm({1, 2});
    expect(await model.confirm({1}), isFalse);
    repository.writeReply.complete();
    expect(await first, isTrue);
    expect(repository.confirmations, [
      [1, 2],
    ]);
    expect(repository.reads, 2);
  });

  LiveBooking paid(int id) => _booking(id, status: LiveBookingStatus.paid);

  test('권한이 없거나 한 건이라도 숨김·무료·취소·입장이면 확인 취소를 시작하지 않는다', () async {
    final rows = [
      paid(1),
      paid(2),
      _booking(3, status: LiveBookingStatus.paid, amount: 0),
      _booking(4, status: LiveBookingStatus.entered),
      _booking(5, status: LiveBookingStatus.canceled),
      _booking(6),
    ];
    await start(manage: false, phone: true, bookings: rows);
    expect(await model.revertSelected({1, 2}), isFalse);
    repository.current = _list(bookings: rows);
    await model.reload();
    for (final other in [3, 4, 5, 6, 99]) {
      expect(await model.revertSelected({1, other}), isFalse);
    }
    model.filterBand((id: 11, label: '밴드'));
    expect(await model.revertSelected({1, 2}), isFalse);
    expect(repository.reversals, isEmpty);
  });

  test('확인 취소는 선택한 순서로 한 건씩 보내고 재조회가 끝날 때까지 잠근다', () async {
    await start(bookings: [paid(1), paid(2), paid(3)]);
    final first = repository.reversalReplies[2] = Completer();
    final read = repository.delayedList = Completer();
    final selection = {2, 1};
    final command = model.revertSelected(selection);
    selection.add(3);
    await model.reload();
    expect(repository.reads, 1);
    expect(repository.reversals, [2]);
    expect(await model.revert(1), isFalse);
    first.complete();
    await repository.readStarted.future;
    expect(repository.reversals, [2, 1]);
    final concurrent = model.reload();
    expect(repository.reads, 2);
    expect(await model.revert(3), isFalse);
    read.complete(_list(bookings: [_booking(1), _booking(2), paid(3)]));
    await concurrent;
    expect(await command, isTrue);
    expect(await model.revert(2), isFalse);
    expect(repository.reversals, [2, 1]);
  });

  test('일부 입장 거절에서 멈추고 성공·거절 건을 빼고 미시도 건만 다시 처리한다', () async {
    await start(bookings: [paid(1), paid(2), paid(3)]);
    final second = repository.reversalReplies[2] = Completer();
    final command = model.revertSelected({1, 2, 3});
    final failure = expectLater(
      command,
      throwsA(
        isA<LiveBookingRevertFailure>()
            .having((e) => e.completed, '성공', 1)
            .having((e) => e.reason, '거절', LiveBookingRevertReason.entered)
            .having((e) => e.unattempted, '미시도', 1),
      ),
    );
    // 일부 입장과 반영이 늦은 첫 성공 모두 조회 시 PAID일 수 있다.
    await container.pump();
    second.completeError(
      const ApiException(statusCode: 409, code: 'BOOKING_012'),
    );
    await failure;
    expect(repository.reads, 2);
    expect(repository.reversals, [1, 2]);
    expect(await model.revert(1), isFalse);
    expect(await model.revert(2), isFalse);
    repository.current = _list(bookings: [_booking(1), paid(2), _booking(3)]);
    expect(await model.revert(3), isTrue);
    expect(repository.reversals, [1, 2, 3]);
    expect(repository.phoneCalled, isEmpty);
  });

  test('응답 유실은 거절로 단정하지 않고 재조회 실패 시 쓰기를 닫는다', () async {
    await start(bookings: [paid(1), paid(2)]);
    final first = repository.reversalReplies[1] = Completer();
    final read = repository.delayedList = Completer();
    final failure = expectLater(
      model.revertSelected({1, 2}),
      throwsA(
        isA<LiveBookingRevertFailure>()
            .having((e) => e.reason, '응답 유실', LiveBookingRevertReason.unknown)
            .having((e) => e.unattempted, '미시도', 1),
      ),
    );
    first.completeError(TimeoutException('응답 유실'));
    await repository.readStarted.future;
    read.completeError(StateError('조회 실패'));
    await failure;
    expect(container.read(roster).hasError, isTrue);
    expect(await model.revert(1), isFalse);
    expect(repository.reversals, [1]);
  });

  test('첫 확인 취소 응답 전에 팀을 바꾸면 다음 건은 보내지 않고 새 팀을 유지한다', () async {
    await start(bookings: [paid(1), paid(2)]);
    final first = repository.reversalReplies[1] = Completer();
    final failure = expectLater(
      model.revertSelected({1, 2}),
      throwsA(
        isA<LiveBookingRevertFailure>()
            .having(
              (e) => e.reason,
              '조건 변경',
              LiveBookingRevertReason.filterChanged,
            )
            .having((e) => e.completed, '성공', 1)
            .having((e) => e.unattempted, '미시도', 1),
      ),
    );
    model.filterBand((id: 11, label: '밴드'));
    repository.current = _list(bookings: [_booking(1), paid(2)]);
    first.complete();
    await failure;
    expect(repository.reversals, [1]);
    expect(repository.reads, 2);
    final visible = container.read(roster).requireValue.visibleBookings.single;
    expect(visible.bookingId, 1);
    expect(visible.status, LiveBookingStatus.paymentPending);
  });

  test('확인 취소 중 계정이 바뀌면 다음 건을 어느 계정으로도 보내지 않는다', () async {
    await start(bookings: [paid(1), paid(2)]);
    final first = repository.reversalReplies[1] = Completer();
    final command = model.revertSelected({1, 2});
    final next = _Repository()..current = _list(bookings: [paid(2)]);
    container.updateOverrides([
      bookingManagementRepositoryProvider.overrideWithValue(next),
    ]);
    await container.pump();
    first.complete();
    expect(await command, isFalse);
    expect(repository.reversals, [1]);
    expect(next.reversals, isEmpty);
    expect(
      container.read(roster).requireValue.visibleBookings.single.bookingId,
      2,
    );
  });

  test('쓰기 응답을 받지 못해도 재전송하지 않고 권한과 집계를 다시 조회한다', () async {
    await start();
    final summary = liveBookingSummaryProvider(42);
    container.listen(summary, (_, _) {});
    await container.read(summary.future);
    final write = model.confirm({1});
    repository.current = _list(manage: false);
    repository.writeReply.completeError(TimeoutException('응답 시간 초과'));
    await expectLater(write, throwsA(isA<TimeoutException>()));
    await container.read(summary.future);
    expect(repository.confirmations, [
      [1],
    ]);
    expect(repository.reads, 2);
    expect(repository.summaries, 2);
    expect(await model.confirm({2}), isFalse);
  });

  test('이전 세션의 전체 번호 응답이 새 권한 상태에 유입되지 않는다', () async {
    await start(phone: true);
    final reveal = model.revealPhone(1);
    final updated = _Repository()
      ..current = _list(manage: false, viewPhone: false);
    container.updateOverrides([
      bookingManagementRepositoryProvider.overrideWithValue(updated),
    ]);
    await container.pump();
    repository.phoneReply.complete('01000000000');
    expect(await reveal, isFalse);
    expect(container.read(roster).requireValue.list.canViewPhone, isFalse);
    expect(container.read(roster).requireValue.phoneNumber, isNull);
  });
}
