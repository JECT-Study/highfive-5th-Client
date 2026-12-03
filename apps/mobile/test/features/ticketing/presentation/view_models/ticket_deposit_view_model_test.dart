import '../../roster_fixture.dart';

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/data/repositories/ticket_deposit_repository.dart';
import 'package:highfive/features/ticketing/models/ticket_applicant.dart';
import 'package:highfive/features/ticketing/models/ticket_entry_preview.dart';
import 'package:highfive/features/ticketing/models/ticket_roster_scope.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_account_owner_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_deposit_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_roster_providers.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_deposit_view_model.dart';

const _host = (concertId: 'demo-concert', actorId: 'demo-host');

class _HeldDeposit implements TicketDepositRepository {
  @override
  Stream<String> get rowChanges => const Stream.empty();

  final completion = Completer<void>();
  var writes = 0;

  @override
  Future<void> confirmDeposits(TicketRosterScope scope, Set<String> ids) async {
    await completion.future;
    writes++;
  }

  @override
  Future<void> confirmDeposit(TicketRosterScope scope, String id) =>
      confirmDeposits(scope, {id});

  @override
  Future<List<TicketEntryPreview>> loadEntryPreview(TicketRosterScope scope) =>
      throw UnimplementedError();
}

void main() {
  test('처리 중 두 번째 명령은 추가 쓰기를 만들지 않는다', () async {
    final repository = _HeldDeposit();
    final container = ProviderContainer(
      overrides: [
        ...rosterFixtureOverrides(deposit: false),
        ticketDepositRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);
    final provider = ticketDepositViewModelProvider(_host);
    container.listen(provider, (_, _) {});
    await container.read(provider.future);
    final vm = container.read(provider.notifier);

    final first = vm.confirm({'demo-application-02'});
    await vm.confirm({'demo-application-12'});
    expect(container.read(provider).isLoading, isTrue);
    repository.completion.complete();
    await first;

    expect(repository.writes, 1);
    expect(container.read(provider).hasError, isFalse);
    expect(container.read(provider).isLoading, isFalse);
  });

  test('권한 거부는 오류로 남고 권한을 얻은 뒤 재시도하면 실제 행이 바뀐다', () async {
    final container = ProviderContainer(
      overrides: [...rosterFixtureOverrides()],
    );
    addTearDown(container.dispose);
    final provider = ticketDepositViewModelProvider(_host);
    container.listen(provider, (_, _) {});
    await container.read(provider.future);
    final vm = container.read(provider.notifier);
    await vm.confirm({'demo-application-02'});
    expect(container.read(provider).hasError, isTrue);

    container
        .read(ticketAccountOwnerRepositoryProvider)
        .assign(_host, _host.actorId);
    await vm.confirm({'demo-application-02'});

    expect(container.read(provider).hasError, isFalse);
    final row =
        (await container.read(ticketRosterRepositoryProvider).load(_host))
            .singleWhere((row) => row.id == 'demo-application-02');
    expect(row.status, TicketApplicationStatus.confirmed);
  });
}
