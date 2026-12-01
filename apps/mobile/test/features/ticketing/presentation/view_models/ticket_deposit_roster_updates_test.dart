import '../../roster_fixture.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/models/ticket_applicant.dart';
import 'package:highfive/features/ticketing/models/ticket_deposit_confirmation.dart';
import 'package:highfive/features/ticketing/models/ticket_role.dart';
import 'package:highfive/features/ticketing/models/ticket_roster_filter.dart';
import 'package:highfive/features/ticketing/models/ticket_roster_scope.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_account_owner_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_deposit_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_roster_providers.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_roster_view_model.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_deposit_view_model.dart';

const _host = (concertId: 'demo-concert', actorId: 'demo-host');

Future<TicketRosterState> _ready(ProviderContainer container) {
  final result = Completer<TicketRosterState>();
  final subscription = container.listen(ticketRosterViewModelProvider(_host), (
    _,
    next,
  ) {
    if (result.isCompleted) return;
    switch (next) {
      case AsyncData(:final value):
        result.complete(value);
      case AsyncError(:final error, :final stackTrace):
        result.completeError(error, stackTrace);
      case AsyncLoading():
        break;
    }
  }, fireImmediately: true);
  addTearDown(subscription.close);
  return result.future;
}

void main() {
  for (final restore in [false, true]) {
    test('actor scope 없는 기본 입장 조회도 담당 변경 응답을 폐기한다: 복원=$restore', () async {
      final container = ProviderContainer(
        overrides: [...rosterFixtureOverrides()],
      );
      addTearDown(container.dispose);
      final authority = container.read(ticketAccountOwnerRepositoryProvider);
      authority.assign(_host, 'demo-member-b');
      const member = (concertId: 'demo-concert', actorId: 'demo-member-b');
      final repository = container.read(ticketDepositRepositoryProvider);
      final pending = repository.loadEntryPreview(member);
      authority.revoke(_host);
      if (restore) authority.assign(_host, 'demo-member-b');
      await expectLater(
        pending,
        throwsA(
          isA<TicketDepositFailure>().having(
            (failure) => failure.reason,
            'reason',
            TicketDepositFailureReason.denied,
          ),
        ),
      );
      final current = await repository.loadEntryPreview(member);
      expect(current, hasLength(restore ? 11 : 5));
      if (!restore) {
        expect(current.every((row) => row.bandId == 'demo-band-b'), isTrue);
      }
    });
  }

  test('저장소를 아직 읽지 않은 기본 VM 콜백도 행위자 왕복 후 쓰지 않는다', () async {
    final actors = ValueNotifier<TicketPageScope>((
      concertId: _host.concertId,
      actorId: _host.actorId,
      role: TicketRole.organizer,
    ));
    addTearDown(actors.dispose);
    final container = ProviderContainer(
      overrides: [
        ...rosterFixtureOverrides(
          roster: false,
          deposit: false,
          reversal: false,
        ),
        ticketRosterActorScopeProvider.overrideWithValue(actors),
      ],
    );
    addTearDown(container.dispose);
    container
        .read(ticketAccountOwnerRepositoryProvider)
        .assign(_host, _host.actorId);
    final provider = ticketDepositViewModelProvider(_host);
    await container.read(provider.future);
    final retained = container.read(provider.notifier).confirm;
    actors.value = (
      concertId: _host.concertId,
      actorId: 'demo-member-b',
      role: TicketRole.member,
    );
    actors.value = (
      concertId: _host.concertId,
      actorId: _host.actorId,
      role: TicketRole.organizer,
    );
    await retained({'demo-application-02'});
    expect(
      (await container.read(ticketRosterStoreProvider).load(_host))
          .singleWhere((row) => row.id == 'demo-application-02')
          .status,
      TicketApplicationStatus.pending,
    );
    expect(container.read(provider).hasError, isTrue);
  });

  test('기본 명령과 조회는 행위자 변경·왕복 후 같은 폐기된 접근을 거부한다', () async {
    final actors = ValueNotifier<TicketPageScope>((
      concertId: _host.concertId,
      actorId: _host.actorId,
      role: TicketRole.organizer,
    ));
    addTearDown(actors.dispose);
    final container = ProviderContainer(
      overrides: [
        ...rosterFixtureOverrides(
          roster: false,
          deposit: false,
          reversal: false,
        ),
        ticketRosterActorScopeProvider.overrideWithValue(actors),
      ],
    );
    addTearDown(container.dispose);
    container
        .read(ticketAccountOwnerRepositoryProvider)
        .assign(_host, _host.actorId);
    final query = container.read(ticketRosterRepositoryProvider);
    final command = container.read(ticketDepositRepositoryProvider);
    for (final actor in ['demo-member-b', 'demo-host']) {
      actors.value = (
        concertId: _host.concertId,
        actorId: actor,
        role: actor == 'demo-host' ? TicketRole.organizer : TicketRole.member,
      );
      await expectLater(query.load(_host), throwsA(isA<TicketRosterFailure>()));
      await expectLater(
        command.confirmDeposit(_host, 'demo-application-02'),
        throwsA(
          isA<TicketDepositFailure>().having(
            (failure) => failure.reason,
            'reason',
            TicketDepositFailureReason.denied,
          ),
        ),
      );
    }
    expect(command, same(query));
    expect(
      (await container.read(ticketRosterStoreProvider).load(_host))
          .singleWhere((row) => row.id == 'demo-application-02')
          .status,
      TicketApplicationStatus.pending,
    );
  });

  for (final revokeDuringReload in [false, true]) {
    test('입금 재조회는 조건을 유지하고 담당 해제는 초기화한다: '
        '재조회 중 해제=$revokeDuringReload', () async {
      final container = ProviderContainer(
        overrides: [...rosterFixtureOverrides()],
      );
      addTearDown(container.dispose);
      final authority = container.read(ticketAccountOwnerRepositoryProvider);
      authority.assign(_host, _host.actorId);
      await _ready(container);
      final provider = ticketRosterViewModelProvider(_host);
      final vm = container.read(provider.notifier);
      vm.setBand('demo-band-b');
      vm.setFilter(TicketRosterFilter.pending);
      vm.setSearch('관객 02');
      final confirmation = container
          .read(ticketDepositRepositoryProvider)
          .confirmDeposit(_host, 'demo-application-02');
      if (revokeDuringReload) {
        authority.revoke(_host);
      } else {
        await confirmation;
        final refreshed = await _ready(container);
        expect(refreshed.query.bandId, 'demo-band-b');
        expect(refreshed.query.filter, TicketRosterFilter.pending);
        expect(refreshed.query.text, '관객 02');
        expect(refreshed.visible, isEmpty);
        expect(
          refreshed.applicants
              .singleWhere((row) => row.id == 'demo-application-02')
              .status,
          TicketApplicationStatus.confirmed,
        );
        authority.revoke(_host);
      }
      expect(container.read(provider).isLoading, isTrue);
      expect(container.read(provider).value, isNull);
      await confirmation;
      final revoked = await _ready(container);
      expect(revoked.query.bandId, isNull);
      expect(revoked.query.filter, TicketRosterFilter.all);
      expect(revoked.query.text, isEmpty);
      expect(
        revoked.applicants.every((row) => row.depositorLabel == null),
        isTrue,
      );
    });
  }
}
