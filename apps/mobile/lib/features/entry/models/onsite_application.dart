import 'entry_ticket.dart';

/// DEV 원장이 발급·보관하는 동일 객체만 명령에 사용할 수 있다.
/// QR payload, 결제 증빙, 서버 권한을 의미하지 않는다.
class OnsiteApplicationRequest {
  OnsiteApplicationRequest(this.scope);

  final EntryScope scope;
}

class SyntheticTransferReview {
  SyntheticTransferReview(this.scope, this.bookingId);

  final EntryScope scope;
  final String bookingId;
}

enum OnsiteVerdict { pending, confirmed, cancelled, denied, closed }
