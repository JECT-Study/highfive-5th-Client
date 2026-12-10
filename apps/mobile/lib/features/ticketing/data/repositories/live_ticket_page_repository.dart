import '../../../../core/error/app_exception.dart';
import '../../models/live_ticket_page.dart';
import '../dto/live_ticket_page_dto.dart';
import '../services/live_ticket_page_service.dart';

abstract interface class LiveTicketPageRepository {
  Future<LiveTicketPage?> fetch(int concertId);
  Future<void> create(int concertId, LiveTicketPageDraft draft);
}

class RemoteLiveTicketPageRepository implements LiveTicketPageRepository {
  RemoteLiveTicketPageRepository(this._service);

  final LiveTicketPageService _service;
  final _pendingCreates = <int, Future<void>>{};

  @override
  Future<LiveTicketPage?> fetch(int concertId) async {
    try {
      return ticketPageFromJson(await _service.fetch(concertId));
    } on ApiException catch (error) {
      if (error.statusCode == 404 && error.code == 'TICKET_001') return null;
      rethrow;
    }
  }

  @override
  Future<void> create(int concertId, LiveTicketPageDraft draft) =>
      _pendingCreates.putIfAbsent(
        concertId,
        () => _service.create(concertId, ticketPageRequest(draft)).whenComplete(
          () {
            _pendingCreates.remove(concertId);
          },
        ),
      );
}
