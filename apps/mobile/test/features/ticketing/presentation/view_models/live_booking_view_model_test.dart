import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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
  name: '관객',
  phoneLast4: '0000',
  status: status,
  quantity: 1,
  depositorName: '예시',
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
  final searches = <String, Completer<LiveBookingList>>{};
  final phoneCalled = <int>[];
  final confirmations = <List<int>>[];
  final phoneReply = Completer<String>();
  final writeReply = Completer<void>();
  int reads = 0;
  int summaries = 0;

  @override
  Future<LiveBookingList> list(
    int concertId, {
    LiveBookingStatus? status,
    String keyword = '',
  }) {
    reads++;
    return searches[keyword]?.future ?? Future.value(current);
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
    expect(container.read(roster).asData, isNull);
    await refresh;
    expect(container.read(roster).requireValue.phoneNumber, isNull);
    expect(await model.revealPhone(2), isFalse);
    expect(repository.phoneCalled, [1]);
  });

  test('조회 중 전화번호를 닫으면 늦은 응답으로 다시 노출되지 않는다', () async {
    await start(phone: true);
    final reveal = model.revealPhone(1);
    model.hidePhone();
    repository.phoneReply.complete('01000000000');
    expect(await reveal, isFalse);
    expect(container.read(roster).requireValue.phoneNumber, isNull);
  });

  test('가장 최근 검색만 표시하고 이전 응답은 버린다', () async {
    await start();
    final first = Completer<LiveBookingList>();
    final second = Completer<LiveBookingList>();
    repository.searches['첫'] = first;
    repository.searches['둘'] = second;
    final previousQuery = model.search('첫');
    final latestQuery = model.search(' 둘 ');
    second.complete(_list(manage: false));
    await latestQuery;
    first.complete(_list(manage: true));
    await previousQuery;
    final latest = container.read(roster).requireValue;
    expect(latest.keyword, '둘');
    expect(latest.list.canManagePayment, isFalse);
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
