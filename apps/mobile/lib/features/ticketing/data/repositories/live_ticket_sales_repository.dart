import '../../../../core/error/app_exception.dart';
import '../../models/live_account_owner_candidates.dart';
import '../../models/live_ticket_page.dart';
import '../../models/ticket_sales_status.dart';
import '../dto/live_ticket_page_dto.dart';
import '../services/live_ticket_sales_service.dart';

class LiveTicketSalesRepository {
  LiveTicketSalesRepository(this._service, {this.positionLabels});

  final Future<Map<String, String>> Function()? positionLabels;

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
    var labels = const <String, String>{};
    try {
      labels = await positionLabels?.call() ?? labels;
    } on Exception {
      // 공통 코드 조회 실패가 입금 담당자 지정을 막지 않게 한다.
    }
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
                    profileImageUrl: member['profileImageUrl'] as String?,
                    isLeader: member['role'] == 'LEADER',
                    currentOwner: member['currentOwner'] as bool? ?? false,
                    positions: _positions(member, labels),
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

  List<String> _positions(
    Map<String, dynamic> member,
    Map<String, String> labels,
  ) {
    final codes = (member['positionCodes'] as List? ?? const []).cast<String>();
    final custom = (member['positionCustomName'] as String?)?.trim();
    return [
      for (final code in codes)
        if (code == 'CUSTOM' && custom != null && custom.isNotEmpty)
          custom
        else if (labels[code] case final name? when name.isNotEmpty)
          name,
    ];
  }
}
