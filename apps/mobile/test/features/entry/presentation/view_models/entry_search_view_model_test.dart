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
  late DateTime now;

  setUp(() {
    now = DateTime.utc(2026, 11, 28, 9, 30);
    repository = SyntheticEntryRepository(clock: () => now);
    container = ProviderContainer(
      overrides: [entryRepositoryProvider.overrideWithValue(repository)],
    );
    final subscription = container.listen(entryViewModelProvider, (_, _) {});
    addTearDown(subscription.close);
    addTearDown(container.dispose);
    addTearDown(repository.dispose);
    vm = container.read(entryViewModelProvider.notifier);
    vm.openSearch();
    vm.search('가상');
  });

  test('동명이인 선택은 소비하지 않고 확정은 선택한 신청의 한 단위만 소비한다', () {
    vm.selectBooking('demo-booking-pair');
    vm.selectBooking('demo-booking-confirmed');
    expect(container.read(entryViewModelProvider).totals!.entered, 0);

    vm.confirm();
    vm.confirm();

    final state = container.read(entryViewModelProvider);
    expect(state.result!.guest!.booking.id, 'demo-booking-pair');
    expect(state.result!.guest!.ticketId, 'demo-unit-1');
    expect(state.totals!.entered, 1);
    expect(
      repository.inspect(repository.scope, 'demo-unit-2').verdict,
      EntryVerdict.ready,
    );
    expect(
      repository.inspect(repository.scope, 'demo-expired').verdict,
      EntryVerdict.expired,
    );
  });

  test('이름으로 확정한 단위의 스캔은 최초 시각을 유지하고 중복 처리한다', () {
    vm.selectBooking('demo-booking-pair');
    vm.confirm();
    final enteredAt = container.read(entryViewModelProvider).result!.enteredAt;

    now = now.add(const Duration(minutes: 5));
    vm.closeSearch();
    vm.scan('demo-unit-1');
    vm.confirm();

    final state = container.read(entryViewModelProvider);
    expect(state.result!.verdict, EntryVerdict.duplicate);
    expect(state.result!.enteredAt, enteredAt);
    expect(state.result!.enteredAt, isNot(now));
    expect(state.result!.guest!.remaining, 1);
    expect(state.totals!.entered, 1);
  });

  test('이름 선택 뒤 같은 단위를 스캔으로 소비해도 오래된 이름 확정은 두 번째 매수를 쓰지 않는다', () {
    vm.selectBooking('demo-booking-pair');
    final scanned = repository.admit(repository.scope, 'demo-unit-1');

    vm.confirm();
    vm.confirm();

    final state = container.read(entryViewModelProvider);
    expect(state.result!.verdict, EntryVerdict.duplicate);
    expect(state.result!.guest!.ticketId, 'demo-unit-1');
    expect(state.result!.enteredAt, scanned.enteredAt);
    expect(state.totals!.entered, 1);
    expect(
      repository.inspect(repository.scope, 'demo-unit-2').verdict,
      EntryVerdict.ready,
    );
  });

  test('다음 단위는 결과로 복귀해 명시적으로 다시 고른 뒤에만 소비하며 완료 상태를 갱신한다', () {
    vm.selectBooking('demo-booking-pair');
    vm.confirm();
    vm.nextScan();
    var row = container.read(entryViewModelProvider).matches.first;
    expect(row.quantity, 2);
    expect(row.remaining, 1);
    expect(row.result.guest!.ticketId, 'demo-unit-2');
    vm.confirm();
    expect(container.read(entryViewModelProvider).totals!.entered, 1);

    vm.selectBooking('demo-booking-pair');
    vm.confirm();
    vm.nextScan();

    row = container.read(entryViewModelProvider).matches.first;
    expect(row.remaining, 0);
    expect(row.result.verdict, EntryVerdict.duplicate);
    expect(container.read(entryViewModelProvider).totals!.entered, 2);
  });

  for (final change in ['actor', 'concert', 'role']) {
    test('$change 외부 변경만으로 과거 선택과 검색어·현황을 폐기하고 범위를 유지한다', () {
      final originalScope = container.read(entryViewModelProvider).scope;
      vm.selectBooking('demo-booking-pair');
      switch (change) {
        case 'actor':
          repository.activate('demo-concert', 'another-operator');
        case 'concert':
          repository.activate('another-concert', 'demo-operator');
        case 'role':
          repository.revokeOperator(repository.scope);
      }

      final state = container.read(entryViewModelProvider);
      expect(state.scope, same(originalScope));
      expect(state.result!.verdict, EntryVerdict.denied);
      expect(state.result!.guest, isNull);
      expect(state.query, isEmpty);
      expect(state.matches, isEmpty);
      expect(state.totals, isNull);
    });
  }

  test('폐기된 VM의 구독은 살아 있는 원장의 후속 권한 변경에서 호출되지 않는다', () {
    final closedContainer = ProviderContainer(
      overrides: [entryRepositoryProvider.overrideWithValue(repository)],
    );
    closedContainer.listen(entryViewModelProvider, (_, _) {});
    closedContainer.dispose();

    expect(() => repository.revokeOperator(repository.scope), returnsNormally);

    expect(
      container.read(entryViewModelProvider).result!.verdict,
      EntryVerdict.denied,
    );
  });

  test('검색 이후 취소된 신청은 선택 시 최신 상태로 거절한다', () {
    repository.cancelBooking('demo-booking-pair');

    vm.selectBooking('demo-booking-pair');
    vm.confirm();

    final state = container.read(entryViewModelProvider);
    expect(state.result!.verdict, EntryVerdict.cancelled);
    expect(state.result!.guest, isNull);
    expect(state.totals!.entered, 0);
  });

  test('과거 행을 눌러도 현재 권한을 다시 읽어 명단과 검색어를 버린다', () {
    repository.revokeOperator(repository.scope);

    vm.selectBooking('demo-booking-pair');

    final state = container.read(entryViewModelProvider);
    expect(state.result!.verdict, EntryVerdict.denied);
    expect(state.query, isEmpty);
    expect(state.matches, isEmpty);
    expect(state.result!.guest, isNull);
  });

  test('검색에서 선택한 뒤 만료된 단위는 확정과 재시도로 소비하지 않는다', () {
    vm.selectBooking('demo-booking-pair');
    now = DateTime.utc(2026, 11, 29);

    vm.confirm();
    vm.confirm();

    final state = container.read(entryViewModelProvider);
    expect(state.result!.verdict, EntryVerdict.expired);
    expect(state.totals!.entered, 0);
    expect(state.matches.first.remaining, 2);
  });

  test('과거 VM의 권한 회수는 새 현재 범위의 권한과 입장을 막지 않는다', () {
    final originalScope = container.read(entryViewModelProvider).scope;
    final fresh = repository.activate('demo-concert', 'demo-operator');

    vm.revokePermission();

    final state = container.read(entryViewModelProvider);
    expect(state.scope, same(originalScope));
    expect(state.result!.verdict, EntryVerdict.denied);
    expect(repository.totals(fresh)!.confirmed, 3);
    expect(
      repository.admit(fresh, 'demo-unit-1').verdict,
      EntryVerdict.admitted,
    );
  });

  test('이미 회수된 권한의 DEV 시나리오도 다시 거절 결과를 표시한다', () {
    vm.revokePermission();
    vm.closeSearch();
    expect(container.read(entryViewModelProvider).result, isNull);

    vm.revokePermission();

    final state = container.read(entryViewModelProvider);
    expect(state.result!.verdict, EntryVerdict.denied);
    expect(state.result!.guest, isNull);
    expect(state.totals, isNull);
  });

  test('검색 닫기는 입력과 선택을 지우고 같은 원장의 입장 이력만 보존한다', () {
    vm.selectBooking('demo-booking-pair');
    vm.confirm();

    vm.closeSearch();
    vm.openSearch();

    final state = container.read(entryViewModelProvider);
    expect(state.searching, isTrue);
    expect(state.query, isEmpty);
    expect(state.matches, isEmpty);
    expect(state.result, isNull);
    expect(state.totals!.entered, 1);
  });

  test('검색어 변경 뒤 과거 선택과 과거 행 콜백으로는 다른 결과를 입장시킬 수 없다', () {
    vm.selectBooking('demo-booking-pair');

    vm.search('취소');
    vm.confirm();
    vm.selectBooking('demo-booking-pair');
    vm.confirm();

    final state = container.read(entryViewModelProvider);
    expect(state.result, isNull);
    expect(state.matches.single.booking.id, 'demo-booking-cancelled');
    expect(state.totals!.entered, 0);
  });
}
