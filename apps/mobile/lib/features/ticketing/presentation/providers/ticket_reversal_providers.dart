import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/ticket_reversal_repository.dart';
import 'ticket_roster_providers.dart';

final ticketReversalRepositoryProvider = Provider<TicketReversalRepository>(
  (ref) =>
      ref.watch(ticketRosterAccessProvider) ??
      ref.watch(ticketRosterStoreProvider),
  dependencies: [ticketRosterAccessProvider, ticketRosterStoreProvider],
);
