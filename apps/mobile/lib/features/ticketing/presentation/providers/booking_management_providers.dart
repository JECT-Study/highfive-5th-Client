import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../data/repositories/booking_management_repository.dart';
import 'live_ticket_page_providers.dart';

final bookingManagementRepositoryProvider =
    Provider<BookingManagementRepository>((ref) {
      ref.watch(liveTicketSessionProvider);
      return getIt<BookingManagementRepository>();
    }, dependencies: [liveTicketSessionProvider]);
