import '../../../../shared/widgets/qr/qr_list_card.dart';
import '../../models/live_entry.dart';

List<QrListCardRow> liveEntryGuestRows(LiveEntryGuest guest) => [
  (label: '연락처 끝 4자리', value: guest.phoneLast4),
  (label: '신청 매수', value: '${guest.quantity}매'),
  (
    label: '남은 인원',
    value: guest.remainingCount == null ? '미제공' : '${guest.remainingCount}명',
  ),
  (label: '신청 상태', value: liveEntryBookingStatus(guest.status)),
  (label: '초대 밴드', value: guest.invitedBandName ?? '선택 안 함'),
];

String liveEntryBookingStatus(String status) => switch (status) {
  'PAYMENT_PENDING' => '입금 대기',
  'PAID' => '입금 확인',
  'ONSITE' => '현장 신청',
  'ENTERED' => '입장 처리됨',
  'CANCELED' => '신청 취소',
  _ => '상태 확인 필요',
};
