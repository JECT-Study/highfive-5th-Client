import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/fixture_ticket_roster_repository.dart';
import '../../data/repositories/ticket_roster_repository.dart';
import '../../data/repositories/ticket_roster_access.dart';
import '../../models/ticket_role.dart';
import 'ticket_account_owner_providers.dart';

/// 실제 프리뷰가 현재 행위자 listenable을 넘긴다. 분리된 합성 조회에는 없다.
/// 역할의 권한 출처가 아니라 이전 조회 상태를 즉시 폐기하는 수명 경계다.
final ticketRosterActorScopeProvider =
    Provider<ValueListenable<TicketPageScope>?>(
      (ref) => null,
      dependencies: const [],
    );

/// 명세 없음: 원격 연결 없이 J163의 단일 현재 계좌 담당자를 공유한다.
final ticketRosterStoreProvider = Provider<FixtureTicketRosterRepository>((
  ref,
) {
  final store = FixtureTicketRosterRepository(
    ref.watch(ticketAccountOwnerRepositoryProvider),
  );
  ref.onDispose(store.dispose);
  return store;
}, dependencies: [ticketAccountOwnerRepositoryProvider]);

/// 조회와 명령이 같은 세대별 접근 핸들을 공유한다. 분리된 fixture에는 없다.
final ticketRosterAccessProvider = Provider<TicketRosterAccess?>((ref) {
  final store = ref.watch(ticketRosterStoreProvider);
  final actorScope = ref.watch(ticketRosterActorScopeProvider);
  if (actorScope == null) return null;
  var active = true;
  void invalidateScope() => active = false;
  actorScope.addListener(invalidateScope);
  ref.onDispose(() {
    active = false;
    actorScope.removeListener(invalidateScope);
  });
  final current = actorScope.value;
  final access = TicketRosterAccess(
    store,
    scope: (concertId: current.concertId, actorId: current.actorId),
    isCurrent: () => active && actorScope.value == current,
  );
  ref.onDispose(access.dispose);
  return access;
}, dependencies: [ticketRosterStoreProvider, ticketRosterActorScopeProvider]);

final ticketRosterRepositoryProvider = Provider<TicketRosterRepository>(
  (ref) =>
      ref.watch(ticketRosterAccessProvider) ??
      ref.watch(ticketRosterStoreProvider),
  dependencies: [ticketRosterAccessProvider, ticketRosterStoreProvider],
);
