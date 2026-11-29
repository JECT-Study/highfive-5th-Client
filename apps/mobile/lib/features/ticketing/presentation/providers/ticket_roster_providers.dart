import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/fixture_ticket_roster_repository.dart';
import '../../data/repositories/ticket_roster_repository.dart';
import '../../data/repositories/ticket_roster_access.dart';
import '../../data/repositories/ticket_refund_repository.dart';
import '../../models/ticket_role.dart';
import 'ticket_account_owner_providers.dart';
import 'ticket_settings_providers.dart';

/// 실제 프리뷰가 현재 행위자 listenable을 넘긴다. 분리된 합성 조회에는 없다.
/// 역할의 권한 출처가 아니라 이전 조회 상태를 즉시 폐기하는 수명 경계다.
final ticketRosterActorScopeProvider =
    Provider<ValueListenable<TicketPageScope>?>(
      (ref) => null,
      dependencies: const [],
    );

/// 명세 없음: 원격 연결 없이 J163의 단일 현재 계좌 담당자를 공유한다.
final ticketRosterStoreProvider = Provider<FixtureTicketRosterRepository>(
  (ref) {
    final store = FixtureTicketRosterRepository(
      ref.watch(ticketAccountOwnerRepositoryProvider),
      now: ref.watch(ticketSettingsClockProvider),
    );
    ref.onDispose(store.dispose);
    return store;
  },
  dependencies: [
    ticketAccountOwnerRepositoryProvider,
    ticketSettingsClockProvider,
  ],
);

/// 조회와 명령이 같은 세대별 접근 핸들을 공유한다. 분리된 fixture에는 없다.
final ticketRosterAccessProvider = Provider<TicketRosterAccess?>((ref) {
  final store = ref.watch(ticketRosterStoreProvider);
  final actorScope = ref.watch(ticketRosterActorScopeProvider);
  if (actorScope == null) return null;
  var active = true;
  late final TicketRosterAccess access;
  void invalidateScope() {
    active = false;
    access.closeRefund();
  }

  actorScope.addListener(invalidateScope);
  ref.onDispose(() {
    active = false;
    actorScope.removeListener(invalidateScope);
  });
  final current = actorScope.value;
  access = TicketRosterAccess(
    store,
    scope: (concertId: current.concertId, actorId: current.actorId),
    isCurrent: () =>
        active &&
        current.role != TicketRole.outsider &&
        actorScope.value == current,
  );
  ref.onDispose(access.dispose);
  return access;
}, dependencies: [ticketRosterStoreProvider, ticketRosterActorScopeProvider]);

/// 현재 scope의 접근만 내보낸다. 부모 컨테이너는 원본 대신 거부 핸들을 받는다.
final ticketRosterRuntimeAccessProvider = Provider<TicketRosterAccess>((ref) {
  final current = ref.watch(ticketRosterAccessProvider);
  if (current != null) return current;
  final denied = TicketRosterAccess(
    ref.watch(ticketRosterStoreProvider),
    scope: (concertId: ticketPreviewConcertId, actorId: ticketPreviewActorId),
    isCurrent: () => false,
    isVisitCurrent: () => false,
  );
  ref.onDispose(denied.dispose);
  return denied;
}, dependencies: [ticketRosterAccessProvider, ticketRosterStoreProvider]);

final ticketRosterRepositoryProvider = Provider<TicketRosterRepository>(
  (ref) => ref.watch(ticketRosterRuntimeAccessProvider),
  dependencies: [ticketRosterRuntimeAccessProvider],
);

final ticketRefundRepositoryProvider = Provider<TicketRefundRepository>(
  (ref) => ref.watch(ticketRosterRuntimeAccessProvider),
  dependencies: [ticketRosterRuntimeAccessProvider],
);
