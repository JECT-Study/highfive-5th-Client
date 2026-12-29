import 'package:flutter/widgets.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/widgets/app_tag.dart';
import '../../../../shared/widgets/qr/qr_list_card.dart';
import '../../models/live_entry.dart';

List<QrListCardRow> liveEntryGuestRows(LiveEntryGuest guest) => [
  (label: '신청 매수', value: '${guest.quantity}매'),
  (
    label: '남은 인원',
    value: guest.remainingCount == null ? '미제공' : '${guest.remainingCount}명',
  ),
  (label: '초대 밴드', value: guest.invitedBandName ?? '선택 안 함'),
  (label: '신청 상태', value: _bookingStatus(guest)),
];

/// 명단 응답에서 잔여 매수를 생략한 경우 신청 매수를 대신 쓰지 않는다.
class LiveEntryGuestBadge extends StatelessWidget {
  const LiveEntryGuestBadge({super.key, required this.guest});

  final LiveEntryGuest guest;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final remaining = guest.remainingCount;
    if (guest.canEnter && remaining == null) {
      return AppTag(label: _bookingStatus(guest), size: AppTagSize.medium);
    }
    if (guest.canEnter) {
      return AppTag(
        label: '남은 $remaining명',
        size: AppTagSize.medium,
        backgroundColor: AppColors.concertDark.primaryTintSurface,
        foregroundColor: AppColors.concertDark.accentText,
      );
    }
    final complete =
        remaining == 0 && (guest.status == 'ENTERED' || guest.status == 'PAID');
    return AppTag(
      label: complete ? '입장 완료' : _bookingStatus(guest),
      size: AppTagSize.medium,
      style: complete ? AppTagStyle.neutral : AppTagStyle.outlined,
      foregroundColor: complete ? null : colors.statusDestructive,
      borderColor: complete ? null : colors.statusDestructive,
    );
  }
}

String _bookingStatus(LiveEntryGuest guest) => switch (guest.status) {
  'PAYMENT_PENDING' => '입금 대기',
  'PAID' => '입금 확인',
  'ONSITE' => '현장 신청',
  'ENTERED' => '입장 처리됨',
  'CANCELED' => switch (guest.cancelState) {
    'REFUND_NEEDED' => '환불 필요',
    'PAYMENT_CHECK_NEEDED' => '입금 확인 필요',
    'CANCEL_DONE' => '취소 완료',
    _ => '신청 취소',
  },
  _ => '상태 확인 필요',
};
