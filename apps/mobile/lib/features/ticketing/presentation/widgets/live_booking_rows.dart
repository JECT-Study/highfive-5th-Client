import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_selection_controls.dart';
import '../../../../shared/widgets/app_tag.dart';
import '../../models/live_booking.dart';
import '../view_models/live_booking_view_model.dart';

extension LiveBookingStatusLabel on LiveBookingStatus {
  String get label => switch (this) {
    LiveBookingStatus.paymentPending => '입금 대기',
    LiveBookingStatus.paid => '입금 완료',
    LiveBookingStatus.onsite => '현장 신청',
    LiveBookingStatus.entered => '입장 완료',
    LiveBookingStatus.canceled => '취소',
  };
}

enum _Operation { confirm, revert, completeCancellation }

typedef _Review = ({_Operation operation, Set<int> ids});

/// 선택과 확인은 현재 조회 결과에만 유효하다. 목록 교체 시 부모가 이 상태를 폐기한다.
class LiveBookingRows extends StatefulWidget {
  const LiveBookingRows({
    super.key,
    required this.roster,
    required this.vm,
    required this.run,
  });

  final LiveBookingRoster roster;
  final LiveBookingViewModel vm;
  final Future<void> Function(Future<bool> Function(), String) run;

  @override
  State<LiveBookingRows> createState() => _LiveBookingRowsState();
}

class _LiveBookingRowsState extends State<LiveBookingRows> {
  final _selected = <int>{};
  _Review? _review;
  int? _requestingPhone;

  void _reviewAction(_Operation operation, Set<int> ids) {
    widget.vm.hidePhone();
    setState(
      () => _review = (operation: operation, ids: Set.unmodifiable(ids)),
    );
  }

  void _apply(_Review review) {
    if (!mounted || _review != review) return;
    final vm = widget.vm;
    setState(() => _review = null);
    widget.run(
      () => switch (review.operation) {
        _Operation.confirm => vm.confirm(review.ids),
        _Operation.revert => vm.revert(review.ids.single),
        _Operation.completeCancellation => vm.completeCancellation(
          review.ids.single,
        ),
      },
      '처리 상태를 다시 확인해 주세요.',
    );
  }

  Future<void> _togglePhone(int id) async {
    if (widget.roster.phoneBookingId == id) {
      widget.vm.hidePhone();
      return;
    }
    if (_requestingPhone != null) return;
    setState(() => _requestingPhone = id);
    await widget.run(
      () => widget.vm.revealPhone(id),
      '연락처를 불러오지 못했어요. 조회 권한을 확인해 주세요.',
    );
    if (mounted) setState(() => _requestingPhone = null);
  }

  Widget _confirmation(_Review review) {
    final (label, message) = switch (review.operation) {
      _Operation.confirm => (
        '입금 확인',
        '선택한 ${review.ids.length}건의 입금을 확인하면 신청 수량만큼 입장 QR이 발급돼요.',
      ),
      _Operation.revert => ('입금 대기로 변경', '발급된 입장 QR이 삭제되고 입금 대기로 돌아가요.'),
      _Operation.completeCancellation => (
        '취소 처리 완료',
        '입금 또는 환불 내역을 확인하셨나요? 완료로 바꾸면 되돌릴 수 없어요.',
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x2,
      children: [
        Text(message, style: context.textStyles.body1Medium),
        Wrap(
          spacing: AppSpacing.x2,
          runSpacing: AppSpacing.x2,
          children: [
            AppButton(
              label: '돌아가기',
              size: AppButtonSize.medium,
              variant: AppButtonVariant.weak,
              onPressed: () => setState(() => _review = null),
            ),
            AppButton(
              key: const ValueKey('live_booking_apply'),
              label: label,
              size: AppButtonSize.medium,
              onPressed: () => _apply(review),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final roster = widget.roster;
    final list = roster.list;
    final review = _review;
    final eligible = {
      for (final row in list.bookings)
        if (row.canConfirm) row.bookingId,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x3,
      children: [
        if (eligible.isNotEmpty) ...[
          Row(
            children: [
              AppCheckbox(
                semanticLabel: '입금 대기 신청 전체 선택',
                checked: _selected.length == eligible.length,
                onChanged: !list.canManagePayment
                    ? null
                    : (checked) => setState(() {
                        _review = null;
                        _selected.clear();
                        if (checked) _selected.addAll(eligible);
                      }),
              ),
              Expanded(child: Text('입금 확인 대상 전체 선택 (${eligible.length}건)')),
            ],
          ),
          AppButton(
            key: const ValueKey('live_booking_confirm'),
            label: '선택한 ${_selected.length}건 입금 확인',
            onPressed: _selected.isEmpty || !list.canManagePayment
                ? null
                : () => _reviewAction(_Operation.confirm, _selected),
          ),
          if (review != null && review.operation == _Operation.confirm)
            _confirmation(review),
        ],
        for (final row in list.bookings)
          Container(
            key: ValueKey('live_booking_row_${row.bookingId}'),
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.x3),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: context.colors.lineNeutral),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.x2,
              children: [
                Row(
                  children: [
                    if (row.canConfirm)
                      AppCheckbox(
                        key: ValueKey('live_booking_select_${row.bookingId}'),
                        checked: _selected.contains(row.bookingId),
                        semanticLabel: '${row.name} 입금 확인 선택',
                        onChanged: !list.canManagePayment
                            ? null
                            : (checked) => setState(() {
                                _review = null;
                                if (checked) {
                                  _selected.add(row.bookingId);
                                } else {
                                  _selected.remove(row.bookingId);
                                }
                              }),
                      ),
                    Expanded(
                      child: Text(
                        '${row.name} · ${row.phoneLast4}',
                        style: context.textStyles.body1SemiBold,
                      ),
                    ),
                    AppTag(label: row.status.label),
                  ],
                ),
                Text(
                  '${row.payType == LiveBookingPayType.online ? '온라인' : '현장'} · ${row.quantity}매 · ${row.amount}원',
                  style: context.textStyles.body1Medium,
                ),
                if (row.depositorName.isNotEmpty)
                  Text('입금자명 ${row.depositorName}'),
                Text(row.invitedBandName ?? '초대 밴드 없음'),
                Text(
                  [
                    '신청 ${_dateTime(row.appliedAt)}',
                    if (row.paidAt case final at?) '입금 ${_dateTime(at)}',
                    if (row.canceledAt case final at?) '취소 ${_dateTime(at)}',
                  ].join(' · '),
                  style: context.textStyles.caption1Regular,
                ),
                if (row.cancelState case final cancelState?)
                  Text(switch (cancelState) {
                    LiveBookingCancelState.refundNeeded => '환불 필요',
                    LiveBookingCancelState.paymentCheckNeeded => '입금 확인 필요',
                    LiveBookingCancelState.cancelDone => '취소 처리 완료',
                  }),
                if (list.canViewPhone &&
                    roster.phoneBookingId == row.bookingId &&
                    roster.phoneNumber != null)
                  Text(
                    roster.phoneNumber!,
                    key: ValueKey('live_booking_number_${row.bookingId}'),
                  ),
                Wrap(
                  spacing: AppSpacing.x2,
                  runSpacing: AppSpacing.x2,
                  children: [
                    if (list.canViewPhone)
                      AppButton(
                        key: ValueKey('live_booking_phone_${row.bookingId}'),
                        variant: AppButtonVariant.weak,
                        size: AppButtonSize.medium,
                        label: roster.phoneBookingId == row.bookingId
                            ? '번호 숨기기'
                            : '번호 보기',
                        onPressed: _requestingPhone == null
                            ? () => _togglePhone(row.bookingId)
                            : null,
                      ),
                    if (row.canRevert)
                      AppButton(
                        key: ValueKey('live_booking_revert_${row.bookingId}'),
                        variant: AppButtonVariant.weak,
                        size: AppButtonSize.medium,
                        label: '입금 확인 취소',
                        onPressed: !list.canManagePayment
                            ? null
                            : () => _reviewAction(_Operation.revert, {
                                row.bookingId,
                              }),
                      ),
                    if (row.canCompleteCancellation)
                      AppButton(
                        key: ValueKey('live_booking_cancel_${row.bookingId}'),
                        variant: AppButtonVariant.weak,
                        size: AppButtonSize.medium,
                        label: '취소 처리 완료',
                        onPressed: !list.canManagePayment
                            ? null
                            : () => _reviewAction(
                                _Operation.completeCancellation,
                                {row.bookingId},
                              ),
                      ),
                  ],
                ),
                if (review != null &&
                    review.operation != _Operation.confirm &&
                    review.ids.contains(row.bookingId))
                  _confirmation(review),
              ],
            ),
          ),
      ],
    );
  }
}

String _dateTime(DateTime instant) {
  final seoul = instant.toUtc().add(const Duration(hours: 9));
  String two(int value) => value.toString().padLeft(2, '0');
  return '${seoul.year}.${two(seoul.month)}.${two(seoul.day)} '
      '${two(seoul.hour)}:${two(seoul.minute)}';
}
