import 'package:highfive/features/ticketing/data/repositories/live_ticket_page_repository.dart';
import 'package:highfive/features/ticketing/models/live_ticket_page.dart';
import 'package:highfive/features/ticketing/models/ticket_sales_status.dart';

/// 공연 상세의 판매 카드만 읽는 라우터 테스트. 실제 세션이나 입금 권한은 만들지 않는다.
class FakePublicTicketPageRepository implements LiveTicketPageRepository {
  const FakePublicTicketPageRepository();

  @override
  Future<LiveTicketPage> fetch(int concertId) async => LiveTicketPage(
    ticketPageId: concertId,
    slug: 'show-$concertId',
    status: TicketSalesStatus.open,
    price: null,
    salesLimit: 10,
    appliedCount: 0,
    paidCount: 0,
    remainingCount: 10,
    canManage: false,
    autoClosesAt: DateTime.utc(2032, 12, 21),
    cancelDeadline: DateTime.utc(2032, 12, 20),
  );

  @override
  Future<void> create(int concertId, LiveTicketPageDraft draft) =>
      throw UnsupportedError('판매 카드 조회 전용');
}
