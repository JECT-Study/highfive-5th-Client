import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/models/ticket_refund_detail.dart';

void main() {
  test('revoked detail cannot become readable when permission returns', () {
    var allowed = true;
    final detail = TicketRefundDetail(() => allowed);
    expect(detail.placeholder, TicketRefundPlaceholder.opaque);

    allowed = false;
    expect(detail.placeholder, isNull);
    allowed = true;

    expect(detail.placeholder, isNull);
  });

  test('closing detail releases access even while permission remains', () {
    final detail = TicketRefundDetail(() => true);
    expect(detail.placeholder, TicketRefundPlaceholder.opaque);

    detail.forget();

    expect(detail.placeholder, isNull);
  });
}
