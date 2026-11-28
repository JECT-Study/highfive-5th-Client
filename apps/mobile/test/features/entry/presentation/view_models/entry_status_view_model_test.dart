import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/entry/data/repositories/synthetic_entry_repository.dart';
import 'package:highfive/features/entry/models/entry_ticket.dart';
import 'package:highfive/features/entry/presentation/providers/entry_providers.dart';
import 'package:highfive/features/entry/presentation/view_models/entry_view_model.dart';

void main() {
  late SyntheticEntryRepository repository;
  late ProviderContainer container;
  late EntryViewModel vm;

  EntryState current() => container.read(entryViewModelProvider);

  setUp(() {
    // 세 번째 확인 티켓도 유효한 시각: 다른 신청의 정상 외부 쓰기를 검증한다.
    repository = SyntheticEntryRepository(
      clock: () => DateTime.utc(2026, 11, 28, 7),
    );
    container = ProviderContainer(
      overrides: [entryRepositoryProvider.overrideWithValue(repository)],
    );
    final subscription = container.listen(entryViewModelProvider, (_, _) {});
    addTearDown(repository.dispose);
    addTearDown(container.dispose);
    addTearDown(subscription.close);
    vm = container.read(entryViewModelProvider.notifier);
  });

  test('같은 원장의 외부 입장을 즉시 읽고 조회·재시도는 추가 갱신하지 않는다', () {
    final updates = <(int, int)>[];
    final subscription = container.listen(entryViewModelProvider, (_, next) {
      updates.add((next.totals!.entered, next.totals!.confirmed));
    });
    addTearDown(subscription.close);
    expect(current().totals!.entered, 0);
    expect(current().totals!.confirmed, 3);

    repository.admit(repository.scope, 'demo-unit-1');
    repository.inspect(repository.scope, 'demo-unit-1');
    repository.search(repository.scope, '가상');
    repository.admit(repository.scope, 'demo-unit-1');
    expect(updates, [(1, 3)]);
    expect(current().totals!.progress, closeTo(1 / 3, 0.0001));
  });

  test('다른 신청 쓰기는 현황과 검색 잔여만 갱신하고 선택한 티켓을 유지한다', () {
    vm.openSearch();
    vm.search('가상');
    vm.selectBooking('demo-booking-pair');

    repository.admit(repository.scope, 'demo-expired');

    expect(current().totals!.entered, 1);
    expect(current().result!.guest!.ticketId, 'demo-unit-1');
    expect(current().result!.verdict, EntryVerdict.ready);
    expect(current().matches.last.remaining, 0);
    vm.confirm();
    expect(current().totals!.entered, 2);
    expect(current().result!.guest!.ticketId, 'demo-unit-1');
  });

  test('선택 티켓의 외부 입장은 중복으로 바뀌며 다음 잔여 단위로 승격하지 않는다', () {
    vm.openSearch();
    vm.search('가상');
    vm.selectBooking('demo-booking-pair');

    repository.admit(repository.scope, 'demo-unit-1');

    expect(current().result!.verdict, EntryVerdict.duplicate);
    expect(current().result!.guest!.ticketId, 'demo-unit-1');
    expect(current().matches.first.result.guest!.ticketId, 'demo-unit-2');
    vm.confirm();
    expect(current().totals!.entered, 1);
    expect(
      repository.inspect(repository.scope, 'demo-unit-2').verdict,
      EntryVerdict.ready,
    );
  });

  test('다른 원장과 다른 공연 취소는 현재 프리뷰 상태를 변경하지 않는다', () {
    final other = SyntheticEntryRepository(
      clock: () => DateTime.utc(2026, 11, 28, 7),
    );
    addTearDown(other.dispose);
    final before = current();

    other.admit(other.scope, 'demo-unit-1');
    repository.cancelBooking('demo-booking-other');

    expect(current(), same(before));
    expect(current().totals!.entered, 0);
    expect(current().totals!.confirmed, 3);
  });

  test('입금 대기는 분모에 없고 확인 신청 취소는 선택과 분자·분모를 즉시 갱신한다', () {
    repository.admit(repository.scope, 'demo-unit-1');
    vm.scan('demo-unit-2');
    repository.admit(repository.scope, 'demo-pending');
    repository.cancelBooking('demo-booking-pending');
    expect(current().totals!.entered, 1);
    expect(current().totals!.confirmed, 3);
    expect(current().result!.guest!.ticketId, 'demo-unit-2');

    repository.cancelBooking('demo-booking-pair');

    expect(current().totals!.entered, 0);
    expect(current().totals!.confirmed, 1);
    expect(current().result!.verdict, EntryVerdict.cancelled);
    expect(current().result!.guest, isNull);
    vm.confirm();
    repository.cancelBooking('demo-booking-confirmed');
    expect(current().totals!.confirmed, 0);
    expect(current().totals!.progress, 0);
  });

  for (final change in ['scope', 'revoke', 'dispose']) {
    test('$change 직후 구독 콜백이 확정해도 과거 선택은 사용할 수 없다', () {
      vm.openSearch();
      vm.search('가상');
      vm.selectBooking('demo-booking-pair');
      final original = current().scope;
      final subscription = container.listen(entryViewModelProvider, (_, next) {
        if (next.totals == null) vm.confirm();
      });
      addTearDown(subscription.close);

      switch (change) {
        case 'scope':
          repository.activate('demo-concert', 'demo-operator');
        case 'revoke':
          repository.revokeOperator(original);
        case 'dispose':
          repository.dispose();
      }

      expect(current().scope, same(original));
      expect(current().result!.verdict, EntryVerdict.denied);
      expect(current().result!.guest, isNull);
      expect(current().query, isEmpty);
      expect(current().matches, isEmpty);
      expect(current().totals, isNull);
      if (change == 'scope') {
        repository.admit(repository.scope, 'demo-unit-2');
        expect(current().totals, isNull);
        expect(current().result!.verdict, EntryVerdict.denied);
      }
    });
  }

  for (final change in ['scope', 'revoke', 'cancel']) {
    test('입장 통지 중 $change 콜백이 과거 성공 결과를 복구하지 못한다', () {
      vm.scan('demo-unit-1');
      final stop = repository.listenChanges(repository.scope, () {
        switch (change) {
          case 'scope':
            // 중첩 권한 통지를 반복하지 않도록 현재 범위가 바뀌었으면 종료한다.
            if (identical(repository.scope, current().scope)) {
              repository.activate('demo-concert', 'demo-operator');
            }
          case 'revoke':
            repository.revokeOperator(repository.scope);
          case 'cancel':
            repository.cancelBooking('demo-booking-pair');
        }
      });
      addTearDown(stop);

      vm.confirm();

      expect(
        current().result!.verdict,
        change == 'cancel' ? EntryVerdict.cancelled : EntryVerdict.denied,
      );
      expect(current().result!.guest, isNull);
      if (change == 'cancel') {
        expect(current().totals!.entered, 0);
        expect(current().totals!.confirmed, 1);
      } else {
        expect(current().totals, isNull);
      }
    });
  }

  test('VM 폐기 뒤 원장의 입장·취소·권한 통지는 폐기된 구독을 호출하지 않는다', () {
    final closed = ProviderContainer(
      overrides: [entryRepositoryProvider.overrideWithValue(repository)],
    );
    closed.listen(entryViewModelProvider, (_, _) {});
    closed.dispose();

    expect(() {
      repository.admit(repository.scope, 'demo-unit-1');
      repository.cancelBooking('demo-booking-confirmed');
      repository.revokeOperator(repository.scope);
    }, returnsNormally);
  });
}
