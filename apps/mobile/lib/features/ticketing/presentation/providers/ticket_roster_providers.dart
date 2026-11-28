import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/fixture_ticket_roster_repository.dart';
import '../../data/repositories/ticket_roster_repository.dart';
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
final ticketRosterRepositoryProvider = Provider<TicketRosterRepository>(
  (ref) {
    final actorScope = ref.watch(ticketRosterActorScopeProvider);
    var active = true;
    void invalidateScope() => active = false;
    actorScope?.addListener(invalidateScope);
    ref.onDispose(() {
      active = false;
      actorScope?.removeListener(invalidateScope);
    });
    return FixtureTicketRosterRepository(
      ref.watch(ticketAccountOwnerRepositoryProvider),
      isCurrent: actorScope == null
          ? null
          : (scope) =>
                active &&
                actorScope.value.concertId == scope.concertId &&
                actorScope.value.actorId == scope.actorId,
    );
  },
  dependencies: [
    ticketAccountOwnerRepositoryProvider,
    ticketRosterActorScopeProvider,
  ],
);
