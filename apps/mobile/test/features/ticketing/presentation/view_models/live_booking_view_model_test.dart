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
}) => LiveBooking(
  bookingId: id,
  name: '관객$id',
  phoneLast4: '0000',
  status: status,
  quantity: 1,
  depositorName: '예시$id',
  invitedBandId: id == 1 ? 11 : null,
  invitedBandName: id == 1 ? '밴드' : null,
  amount: 1000,
  payType: payType,
  appliedAt: DateTime.utc(2026, 12, 7),
);

LiveBookingList _list({bool manage = true, bool viewPhone = false}) =>
    LiveBookingList(
      counts: {},
      canManagePayment: manage,
      canViewPhone: viewPhone,
      bookings: [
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
}

void main() {
  final roster = liveBookingProvider(42);
  late _Repository repository;
  late ProviderContainer container;
  late LiveBookingViewModel model;

  Future<void> start({bool manage = true, bool phone = false}) async {
    repository = _Repository()
      ..current = _list(manage: manage, viewPhone: phone);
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
