import '../../models/live_ticket_page.dart';
import '../../models/ticket_sales_status.dart';
import '../dto/live_ticket_page_dto.dart';
import '../services/live_ticket_sales_service.dart';

class LiveTicketSalesRepository {
  LiveTicketSalesRepository(this._service);

  final LiveTicketSalesService _service;

  Future<void> changeSales(int concertId, TicketSalesAction action) =>
      switch (action) {
        TicketSalesAction.pause => _service.pause(concertId),
        TicketSalesAction.resume => _service.resume(concertId),
        TicketSalesAction.close => _service.close(concertId),
      };

  Future<void> recreate(int concertId, LiveTicketPageDraft draft) =>
      _service.recreate(concertId, ticketPageRequest(draft));
}
