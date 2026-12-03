import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/entry/data/repositories/synthetic_entry_repository.dart';
import 'package:highfive/features/entry/models/entry_ticket.dart';
import 'package:highfive/features/entry/presentation/providers/entry_providers.dart';
import 'package:highfive/features/entry/presentation/view_models/entry_view_model.dart';

class _CallbackCountingEntryRepository extends SyntheticEntryRepository {
  _CallbackCountingEntryRepository({required super.clock});

  int callbackInvocations = 0;

  @override
  void Function() listenChanges(
    EntryScope requested,
    void Function() listener,
  ) => super.listenChanges(requested, () {
    callbackInvocations++;
    listener();
  });
}

void main() {
  late SyntheticEntryRepository repository;
  late ProviderContainer container;
  late EntryViewModel vm;
  late DateTime now;

  EntryState current() => container.read(entryViewModelProvider);

  setUp(() {
    // 세 번째 확인 티켓도 유효한 시각: 다른 신청의 정상 외부 쓰기를 검증한다.
    now = DateTime.utc(2026, 11, 28, 7);
    repository = SyntheticEntryRepository(clock: () => now);
    container = ProviderContainer(
      overrides: [entryRepositoryProvider.overrideWithValue(repository)],
    );
    final subscription = container.listen(entryViewModelProvider, (_, _) {});
    addTearDown(repository.dispose);
    addTearDown(container.dispose);
    addTearDown(subscription.close);
    vm = container.read(entryViewModelProvider.notifier);
  });

  for (final mode in ['scan', 'search']) {
    test('$mode 자체 확정은 재진입 호출에도 duplicate를 거치지 않고 최종 admitted만 알린다', () {
      if (mode == 'search') {
        vm.openSearch();
        vm.search('가상');
        vm.selectBooking('demo-booking-pair');
      } else {
        vm.scan('demo-unit-1');
      }
      final verdicts = <EntryVerdict?>[];
      final subscription = container.listen(entryViewModelProvider, (_, next) {
        verdicts.add(next.result?.verdict);
      });
      addTearDown(subscription.close);
      final stop = repository.listenChanges(repository.scope, vm.confirm);
      addTearDown(stop);

      vm.confirm(current().selection);

      expect(verdicts, [EntryVerdict.admitted]);
      expect(current().totals!.entered, 1);
      expect(current().result!.guest!.ticketId, 'demo-unit-1');
    });
  }

  test('외부가 선택 티켓을 입장시키면 즉시 duplicate를 통지하고 자체 성공으로 바꾸지 않는다', () {
    vm.scan('demo-unit-1');
    final verdicts = <EntryVerdict?>[];
    final subscription = container.listen(entryViewModelProvider, (_, next) {
      verdicts.add(next.result?.verdict);
    });
    addTearDown(subscription.close);

    repository.admit(repository.scope, 'demo-unit-1');
    vm.confirm();

    expect(verdicts, [EntryVerdict.duplicate]);
    expect(current().totals!.entered, 1);
  });

  for (final change in ['revoke', 'cancel']) {
    test('자체 확정 통지 중 $change는 중간 성공이나 중복 없이 계속 최종 상태다', () {
      vm.scan('demo-unit-1');
      final verdicts = <EntryVerdict?>[];
      final subscription = container.listen(entryViewModelProvider, (_, next) {
        verdicts.add(next.result?.verdict);
      });
      addTearDown(subscription.close);
      late void Function() stop;
      stop = repository.listenChanges(repository.scope, () {
        stop();
        if (change == 'revoke') {
          repository.revokeOperator(repository.scope);
        } else {
          repository.cancelBooking('demo-booking-pair');
        }
      });
      addTearDown(stop);

      vm.confirm(current().selection);

      final expected = change == 'revoke'
          ? EntryVerdict.denied
          : EntryVerdict.cancelled;
      expect(verdicts, [expected]);
      expect(current().result!.verdict, expected);
      expect(current().result!.guest, isNull);
      if (change == 'revoke') {
        expect(current().selection, isNull);
        expect(current().totals, isNull);
      } else {
        expect(current().totals!.entered, 0);
        expect(current().totals!.confirmed, 1);
      }
    });
  }

  for (final mode in ['scan', 'search']) {
    for (final sample in const [
      (
        ticket: 'demo-pending',
        booking: 'demo-booking-pending',
        query: '입금 대기',
        verdict: EntryVerdict.unpaid,
      ),
      (
        ticket: 'demo-expired',
        booking: 'demo-booking-confirmed',
        query: '가상',
        verdict: EntryVerdict.expired,
      ),
    ]) {
      test('$mode ${sample.verdict.name} 상세도 선택 ID로 취소를 읽고 권한 상실 때 폐기한다', () {
        now = DateTime.utc(2026, 11, 28, 9, 30);
        if (mode == 'search') {
          vm.openSearch();
          vm.search(sample.query);
          vm.selectBooking(sample.booking);
        } else {
          vm.scan(sample.ticket);
        }
        final selection = current().selection;
        expect(selection!.ticketId, sample.ticket);
        expect(current().result!.verdict, sample.verdict);
        expect(current().result!.guest, isNull);

        repository.cancelBooking(sample.booking);

        expect(current().selection, same(selection));
        expect(current().result!.verdict, EntryVerdict.cancelled);
        expect(current().result!.guest, isNull);
        vm.confirm(selection);
        expect(current().totals!.entered, 0);
        repository.revokeOperator(repository.scope);
        expect(current().selection, isNull);
        expect(current().result!.verdict, EntryVerdict.denied);
        expect(current().result!.guest, isNull);
        expect(current().query, isEmpty);
        expect(current().matches, isEmpty);
      });
    }
  }

  for (final otherTicket in ['demo-expired', 'demo-unit-2']) {
    test('$otherTicket 갱신 후에도 같은 명시적 선택의 확정은 최신 잔여로 성공한다', () {
      vm.scan('demo-unit-1');
      final selection = current().selection;

      repository.admit(repository.scope, otherTicket);
      vm.confirm(selection);

      expect(current().selection, same(selection));
      expect(current().result!.verdict, EntryVerdict.admitted);
      expect(current().result!.guest!.ticketId, 'demo-unit-1');
      expect(
        current().result!.guest!.remaining,
        otherTicket == 'demo-unit-2' ? 0 : 1,
      );
      expect(current().totals!.entered, 2);
    });
  }

  test('같은 티켓을 다시 골라도 이전 선택 콜백은 새 선택을 확정할 수 없다', () {
    vm.scan('demo-unit-1');
    final previousSelection = current().selection;
    vm.nextScan();
    vm.scan('demo-unit-1');
    final newSelection = current().selection;

    vm.confirm(previousSelection);

    expect(current().result!.verdict, EntryVerdict.ready);
    expect(current().totals!.entered, 0);
    expect(newSelection, isNot(same(previousSelection)));
    vm.confirm(newSelection);
    expect(current().result!.verdict, EntryVerdict.admitted);
    expect(current().totals!.entered, 1);
  });

  test('자체 확정 통지에서 다른 단위가 입장해도 완료 상세를 과거 잔여로 덮지 않는다', () {
    vm.scan('demo-unit-1');
    late void Function() stop;
    stop = repository.listenChanges(repository.scope, () {
      stop();
      repository.admit(repository.scope, 'demo-unit-2');
    });
    addTearDown(stop);

    vm.confirm(current().selection);

    expect(current().result!.verdict, EntryVerdict.admitted);
    expect(current().result!.guest!.ticketId, 'demo-unit-1');
    expect(current().result!.guest!.remaining, 0);
    expect(current().totals!.entered, 2);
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

  for (final command in ['admit', 'cancel', 'revoke']) {
    test('VM 폐기 뒤 $command는 등록된 VM 콜백 호출 수를 늘리지 않는다', () {
      final tracked = _CallbackCountingEntryRepository(clock: () => now);
      addTearDown(tracked.dispose);
      final closed = ProviderContainer(
        overrides: [entryRepositoryProvider.overrideWithValue(tracked)],
      );
      try {
        closed.listen(entryViewModelProvider, (_, _) {});
        // 살아 있을 때 실제 콜백을 한 번 호출해 계측이 작동함을 확인한다.
        tracked.admit(tracked.scope, 'demo-unit-1');
        expect(tracked.callbackInvocations, 1);
        expect(closed.read(entryViewModelProvider).totals!.entered, 1);
      } finally {
        closed.dispose();
      }

      switch (command) {
        case 'admit':
          tracked.admit(tracked.scope, 'demo-unit-2');
        case 'cancel':
          tracked.cancelBooking('demo-booking-confirmed');
        case 'revoke':
          tracked.revokeOperator(tracked.scope);
      }

      expect(tracked.callbackInvocations, 1);
    });
  }
}
