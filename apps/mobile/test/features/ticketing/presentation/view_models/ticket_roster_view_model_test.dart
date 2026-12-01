import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../roster_fixture.dart';

import 'package:highfive/features/ticketing/data/repositories/local_ticket_account_owner_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/ticket_roster_repository.dart';
import 'package:highfive/features/ticketing/models/ticket_applicant.dart';
import 'package:highfive/features/ticketing/models/ticket_roster_filter.dart';
import 'package:highfive/features/ticketing/models/ticket_roster_scope.dart';
import 'package:highfive/features/ticketing/models/ticket_role.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_account_owner_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_roster_providers.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_roster_view_model.dart';

const _host = (concertId: 'demo-concert', actorId: 'demo-host');
const _member = (concertId: 'demo-concert', actorId: 'demo-member-a');

class _HeldRosterRepository implements TicketRosterRepository {
  final response = Completer<List<TicketApplicant>>();

  @override
  Stream<String> get changes => const Stream.empty();

  @override
  Future<List<TicketApplicant>> load(TicketRosterScope scope) =>
      response.future;
}

class _QueuedRosterRepository implements TicketRosterRepository {
  final responses = <Completer<List<TicketApplicant>>>[];

  @override
  Stream<String> get changes => const Stream.empty();

  @override
  Future<List<TicketApplicant>> load(TicketRosterScope scope) {
    final response = Completer<List<TicketApplicant>>();
    responses.add(response);
    return response.future;
  }
}

Future<TicketRosterState> _ready(
  ProviderContainer container,
  TicketRosterScope scope,
) {
  final result = Completer<TicketRosterState>();
  final subscription = container.listen(ticketRosterViewModelProvider(scope), (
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
  test('A에서 B를 거쳐 A로 돌아와도 이전 A의 늦은 응답이 새 명단을 덮지 않는다', () async {
    final authority = LocalTicketAccountOwnerRepository();
    addTearDown(authority.dispose);
    authority.assign(_host, _host.actorId);
    final fixture = rosterFixture(authority);
    addTearDown(fixture.dispose);
    final oldRows = await fixture.load(_host);
    final actors = ValueNotifier<TicketPageScope>((
      concertId: _host.concertId,
      actorId: _host.actorId,
      role: TicketRole.organizer,
    ));
    addTearDown(actors.dispose);
    final repository = _QueuedRosterRepository();
    final container = ProviderContainer(
      overrides: [
        ...rosterFixtureOverrides(
          roster: false,
          deposit: false,
          reversal: false,
        ),
        ticketRosterActorScopeProvider.overrideWithValue(actors),
        ticketRosterRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);
    final provider = ticketRosterViewModelProvider(_host);
    container.listen(provider, (_, _) {});
    expect(repository.responses, hasLength(1));
    actors.value = (
      concertId: _member.concertId,
      actorId: _member.actorId,
      role: TicketRole.member,
    );
    expect(container.read(provider).value, isNull);
    actors.value = (
      concertId: _host.concertId,
      actorId: _host.actorId,
      role: TicketRole.organizer,
    );
    expect(repository.responses, hasLength(2));
    final latest = _ready(container, _host);
    repository.responses.last.complete([]);
    expect((await latest).applicants, isEmpty);

    repository.responses.first.complete(oldRows);
    await container.pump();

    expect(container.read(provider).requireValue.applicants, isEmpty);
  });

  test('대기 중인 조회는 빈 명단으로 취급하지 않고 실패는 오류로 남는다', () async {
    final repository = _HeldRosterRepository();
    final container = ProviderContainer(
      overrides: [
        ...rosterFixtureOverrides(roster: false),
        ticketRosterRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);
    final provider = ticketRosterViewModelProvider(_host);
    container.listen(provider, (_, _) {});
    expect(container.read(provider).isLoading, isTrue);
    expect(container.read(provider).value, isNull);
    final response = _ready(container, _host);

    repository.response.completeError(
      const TicketRosterFailure(TicketRosterFailureReason.unavailable),
    );

    await expectLater(response, throwsA(isA<TicketRosterFailure>()));
    expect(container.read(provider).hasError, isTrue);
    expect(container.read(provider).value, isNull);
  });

  test('검색·상태·밴드 선택을 함께 적용하고 계정별 상태는 섞지 않는다', () async {
    final container = ProviderContainer(
      overrides: [...rosterFixtureOverrides()],
    );
    addTearDown(container.dispose);
    final hostProvider = ticketRosterViewModelProvider(_host);
    final memberProvider = ticketRosterViewModelProvider(_member);
    container.listen(hostProvider, (_, _) {});
    container.listen(memberProvider, (_, _) {});
    await _ready(container, _host);
    await _ready(container, _member);
    final vm = container.read(hostProvider.notifier);

    vm.setBand('demo-band-b');
    vm.setFilter(TicketRosterFilter.cancelled);
    vm.setSearch('관객 08');

    expect(container.read(hostProvider).value?.visible.map((row) => row.id), [
      'demo-application-08',
    ]);
    expect(container.read(memberProvider).value?.query.text, isEmpty);
    expect(
      container.read(memberProvider).requireValue.visible.map((row) => row.id),
      [
        'demo-application-01',
        'demo-application-02',
        'demo-application-03',
        'demo-application-04',
        'demo-application-05',
        'demo-application-06',
        'demo-application-07',
        'demo-application-08',
        'demo-application-09',
        'demo-application-12',
        'demo-application-11',
      ],
    );
    expect(
      container
          .read(memberProvider)
          .requireValue
          .visible
          .every((row) => row.depositorLabel == null),
      isTrue,
    );
  });

  test('계좌 주인 변경 이벤트는 검색과 이전 입금자 데이터를 폐기하고 재조회한다', () async {
    final authority = LocalTicketAccountOwnerRepository();
    addTearDown(authority.dispose);
    authority.assign(_host, _member.actorId);
    final container = ProviderContainer(
      overrides: [
        ...rosterFixtureOverrides(),
        ticketAccountOwnerRepositoryProvider.overrideWithValue(authority),
      ],
    );
    addTearDown(container.dispose);
    final provider = ticketRosterViewModelProvider(_member);
    container.listen(provider, (_, _) {});
    await _ready(container, _member);
    container.read(provider.notifier).setSearch('입금 03');
    expect(container.read(provider).value?.visible, hasLength(1));

    authority.revoke(_host);

    expect(container.read(provider).isLoading, isTrue);
    expect(container.read(provider).value, isNull);
    final refreshed = await _ready(container, _member);
    expect(refreshed.query.text, isEmpty);
    expect(
      refreshed.applicants.every((row) => row.depositorLabel == null),
      isTrue,
    );
  });
}
