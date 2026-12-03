import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/entry/data/repositories/synthetic_entry_repository.dart';
import 'package:highfive/features/entry/models/entry_ticket.dart';
import 'package:highfive/features/entry/presentation/providers/entry_providers.dart';
import 'package:highfive/features/entry/presentation/view_models/entry_view_model.dart';

void main() {
  test('빠른 확정과 다른 사례 선택은 선택 중인 한 단위만 소비한다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final subscription = container.listen(entryViewModelProvider, (_, _) {});
    addTearDown(subscription.close);
    final vm = container.read(entryViewModelProvider.notifier);

    vm.scan('demo-unit-1');
    vm.scan('demo-unit-2');
    vm.confirm();
    vm.confirm();

    final state = container.read(entryViewModelProvider);
    expect(state.result!.verdict, EntryVerdict.admitted);
    expect(state.result!.guest!.ticketId, 'demo-unit-1');
    expect(state.totals!.entered, 1);
  });

  test('확정 중 최신 취소로 거절되면 과거 관객 정보를 버린다', () {
    final repository = SyntheticEntryRepository(
      clock: () => DateTime.utc(2026, 11, 28, 9, 30),
    );
    addTearDown(repository.dispose);
    final container = ProviderContainer(
      overrides: [entryRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(entryViewModelProvider, (_, _) {});
    addTearDown(subscription.close);
    final vm = container.read(entryViewModelProvider.notifier);
    vm.scan('demo-unit-1');
    repository.cancelBooking('demo-booking-pair');

    vm.confirm();

    final state = container.read(entryViewModelProvider);
    expect(state.result!.verdict, EntryVerdict.cancelled);
    expect(state.result!.guest, isNull);
    expect(state.totals!.entered, 0);
  });

  test('구독 종료 뒤 새 프리뷰에는 이전 입장 이력이 남지 않는다', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final first = container.listen(entryViewModelProvider, (_, _) {});
    final vm = container.read(entryViewModelProvider.notifier);
    vm.scan('demo-unit-1');
    vm.confirm();
    first.close();
    await container.pump();

    final second = container.listen(entryViewModelProvider, (_, _) {});
    addTearDown(second.close);

    final state = container.read(entryViewModelProvider);
    expect(state.result, isNull);
    expect(state.totals!.entered, 0);
  });
}
