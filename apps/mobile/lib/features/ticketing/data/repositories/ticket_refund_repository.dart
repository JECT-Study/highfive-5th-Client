import '../../models/ticket_refund_detail.dart';
import '../../models/ticket_roster_scope.dart';

/// 명세 없음: 원격 계좌 API가 아닌 합성 상세의 열람 수명 경계다.
abstract interface class TicketRefundRepository {
  TicketRefundDetail openRefund(TicketRosterScope scope, String applicationId);
  void closeRefund([TicketRefundDetail? detail]);
  Stream<String> get changes;
}
