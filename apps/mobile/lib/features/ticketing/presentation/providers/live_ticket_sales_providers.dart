import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../data/repositories/live_ticket_sales_repository.dart';
import 'live_ticket_page_providers.dart';

final liveTicketSalesRepositoryProvider = Provider<LiveTicketSalesRepository>((
  ref,
) {
  ref.watch(liveTicketSessionProvider);
  return getIt<LiveTicketSalesRepository>();
}, dependencies: [liveTicketSessionProvider]);
