import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/ticket_role.dart';
import '../view_models/ticket_preview_session.dart';
import '../view_models/ticket_sales_view_model.dart';
import 'ticket_account_owner_providers.dart';
import 'ticket_page_providers.dart';
import 'ticket_settings_providers.dart';
import 'ticket_roster_providers.dart';

/// 경로의 ProviderScope가 소유한 실제 세션으로 override한다.
TicketPreviewSession createTicketPreviewSession(Ref ref) {
  final session = TicketPreviewSession(
    ref.read(ticketPageRepositoryProvider),
    ref.read(
      ticketSettingsStoreProvider((
        concertId: ticketPreviewConcertId,
        actorId: ticketPreviewActorId,
        role: TicketRole.organizer,
      )),
    ),
    ref.read(ticketAccountOwnerRepositoryProvider),
    ref.read(ticketSalesRepositoryProvider),
    ref.read(ticketRosterStoreProvider),
    now: ref.read(ticketSettingsClockProvider),
  );
  ref.onDispose(session.dispose);
  return session;
}

final ticketPreviewSessionProvider = Provider.autoDispose<TicketPreviewSession>(
  createTicketPreviewSession,
  dependencies: [
    ticketPageRepositoryProvider,
    ticketSettingsStoreProvider,
    ticketSettingsClockProvider,
    ticketAccountOwnerRepositoryProvider,
    ticketSalesRepositoryProvider,
    ticketRosterStoreProvider,
  ],
);
