import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/ticket_deposit_repository.dart';
import 'ticket_roster_providers.dart';

/// J166 명단과 같은 private 행 저장소를 사용한다. 두 번째 fixture는 만들지 않는다.
final ticketDepositRepositoryProvider = Provider<TicketDepositRepository>(
  (ref) =>
      ref.watch(ticketRosterAccessProvider) ??
      ref.watch(ticketRosterStoreProvider),
  dependencies: [ticketRosterAccessProvider, ticketRosterStoreProvider],
);
