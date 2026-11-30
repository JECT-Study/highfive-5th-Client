import 'package:flutter_riverpod/misc.dart';

import '../view_models/ticket_account_owner_view_model.dart';
import '../view_models/ticket_page_view_model.dart';
import '../view_models/ticket_preview_session.dart';
import '../view_models/ticket_sales_view_model.dart';
import 'ticket_account_owner_providers.dart';
import 'ticket_page_providers.dart';
import 'ticket_preview_session_provider.dart';

/// 공연 데이터는 공유하고 저장소와 VM의 명령 수명은 현재 세대에 묶는다.
/// 부모가 이미 읽은 family VM을 상속해 다른 저장소에 명령을 보내지 않는다.
List<Override> ticketPreviewActorOverrides(TicketPreviewSession session) => [
  ticketPreviewSessionProvider.overrideWithValue(session),
  ticketPageRepositoryProvider.overrideWithValue(session.pages),
  ticketAccountOwnerRepositoryProvider.overrideWithValue(session.accountOwners),
  ticketSalesRepositoryProvider.overrideWithValue(session.sales),
  ticketPageViewModelProvider.overrideWith2(TicketPageViewModel.new),
  ticketAccountOwnerProvider.overrideWith2(TicketAccountOwnerViewModel.new),
  ticketSalesProvider.overrideWith2(TicketSalesViewModel.new),
  ticketAccountActorProvider.overrideWith(
    (ref, scope) => ref.watch(ticketAccountOwnerProvider(scope)).snapshot.actor,
  ),
];
