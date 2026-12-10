import 'package:flutter/material.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_selection_controls.dart';
import 'live_booking_payment_row.dart';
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

typedef _Review = ({_Operation operation, Set<int> ids, bool bulk});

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
  int? _expandedId;

  void _toggleDetails(int id) {
    widget.vm.hidePhone();
    setState(() {
      _expandedId = _expandedId == id ? null : id;
      _review = null;
    });
  }

  void _reviewAction(_Operation operation, Set<int> ids, {bool bulk = false}) {
    widget.vm.hidePhone();
    setState(
      () => _review = (
        operation: operation,
        ids: Set.unmodifiable(ids),
        bulk: bulk,
      ),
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
    final rows = roster.visibleBookings.toList();
    final eligible = {
      for (final row in rows)
        if (row.canConfirm) row.bookingId,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x3,
      children: [
        if (eligible.isNotEmpty && list.canManagePayment) ...[
          Row(
            children: [
              AppCheckbox(
                key: const ValueKey('live_booking_select_all'),
                semanticLabel: '입금 대기 신청 전체 선택',
                checked: _selected.length == eligible.length,
                onChanged: (checked) => setState(() {
                  _review = null;
                  _selected.clear();
                  if (checked) _selected.addAll(eligible);
                }),
              ),
              Expanded(
                child: Text(
                  '전체선택  (${_selected.length}/${eligible.length})',
                  style: context.textStyles.caption1Medium,
                ),
              ),
            ],
          ),
          if (_selected.isNotEmpty)
            AppButton(
              key: const ValueKey('live_booking_confirm'),
              label: '${_selected.length}건 입금 확인',
              onPressed: () =>
                  _reviewAction(_Operation.confirm, _selected, bulk: true),
            ),
          if (review != null &&
              review.operation == _Operation.confirm &&
              review.bulk)
            _confirmation(review),
        ],
        for (final row in rows)
          LiveBookingPaymentRow(
            key: ValueKey('live_booking_row_${row.bookingId}'),
            booking: row,
            statusLabel: row.status.label,
            expanded: _expandedId == row.bookingId,
            onToggleDetails: () => _toggleDetails(row.bookingId),
            showSelectionColumn: eligible.isNotEmpty && list.canManagePayment,
            selection: !row.canConfirm || !list.canManagePayment
                ? null
                : AppCheckbox(
                    key: ValueKey('live_booking_select_${row.bookingId}'),
                    checked: _selected.contains(row.bookingId),
                    semanticLabel: '${row.name} 입금 확인 선택',
                    onChanged: (checked) => setState(() {
                      _review = null;
                      if (checked) {
                        _selected.add(row.bookingId);
                      } else {
                        _selected.remove(row.bookingId);
                      }
                    }),
                  ),
            action: _rowAction(row),
            confirmation:
                review != null &&
                    !review.bulk &&
                    review.ids.contains(row.bookingId)
                ? _confirmation(review)
                : null,
            phoneNumber: roster.phoneBookingId == row.bookingId
                ? roster.phoneNumber
                : null,
            phoneAction: list.canViewPhone
                ? AppButton(
                    key: ValueKey('live_booking_phone_${row.bookingId}'),
                    variant: AppButtonVariant.weak,
                    size: AppButtonSize.medium,
                    label: roster.phoneBookingId == row.bookingId
                        ? '번호 숨기기'
                        : '번호 보기',
                    onPressed: _requestingPhone == null
                        ? () => _togglePhone(row.bookingId)
                        : null,
                  )
                : null,
          ),
      ],
    );
  }

  Widget? _rowAction(LiveBooking row) {
    final canManage = widget.roster.list.canManagePayment;
    final _Operation operation;
    final String key;
    final String label;
    if (row.canConfirm && canManage) {
      (operation, key, label) = (_Operation.confirm, 'confirmOne', '입금 확인');
    } else if (row.canRevert) {
      (operation, key, label) = (_Operation.revert, 'revert', '확인 취소하기');
    } else if (row.canCompleteCancellation) {
      (operation, key, label) = (
        _Operation.completeCancellation,
        'cancel',
        '취소 처리 완료',
      );
    } else {
      return null;
    }
    return AppButton(
      key: ValueKey('live_booking_${key}_${row.bookingId}'),
      label: label,
      size: AppButtonSize.medium,
      variant: operation == _Operation.confirm
          ? AppButtonVariant.fill
          : AppButtonVariant.weak,
      onPressed: canManage
          ? () => _reviewAction(operation, {row.bookingId})
          : null,
    );
  }
}
