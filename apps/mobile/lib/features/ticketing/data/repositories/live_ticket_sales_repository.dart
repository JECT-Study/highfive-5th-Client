import '../../../../core/error/app_exception.dart';
import '../../models/live_account_owner_candidates.dart';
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

  Future<void> changeOwner(int concertId, int userId) =>
      _service.changeOwner(concertId, userId);

  Future<LiveAccountOwnerCandidates> candidates(int concertId) async {
    final data = await _service.candidates(concertId);
    try {
      return LiveAccountOwnerCandidates(
        currentOwnerUserId: data['currentOwnerUserId'] as int?,
        bands: [
          for (final band
              in (data['bands'] as List).cast<Map<String, dynamic>>())
            LiveAccountOwnerBand(
              id: band['bandId'] as int,
              name: band['name'] as String,
              members: [
                for (final member
                    in (band['members'] as List).cast<Map<String, dynamic>>())
                  LiveAccountOwnerMember(
                    id: member['userId'] as int,
                    nickname: member['nickname'] as String?,
                    otherBandNames: List<String>.from(
                      member['otherBandNames'] as List? ?? const [],
                    ),
                  ),
              ],
            ),
        ],
      );
    } on TypeError {
      throw const UnknownApiException('계좌 주인 후보 응답을 확인할 수 없어요.');
    }
  }
}
