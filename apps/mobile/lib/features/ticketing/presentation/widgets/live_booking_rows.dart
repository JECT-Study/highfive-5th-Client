import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_component_tokens.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_selection_controls.dart';
import '../../../../shared/widgets/replay_mask.dart';
import '../../models/live_booking.dart';
import '../view_models/live_booking_view_model.dart';
import 'live_booking_payment_row.dart';
import 'ticket_price_format.dart';

enum _Operation { confirm, revert, completeCancellation }

/// 행은 신청 ID로 유지하고 선택과 연락처는 현재 조회 결과에만 연결한다.
class LiveBookingRows extends StatefulWidget {
  const LiveBookingRows({
    super.key,
    required this.roster,
    required this.vm,
    required this.run,
    required this.confirm,
  });

  final LiveBookingRoster roster;
  final LiveBookingViewModel vm;
  final Future<void> Function(Future<bool> Function(), String) run;

  /// 명단을 유지한 채 확인 창을 띄우고, 확인을 누르면 true를 돌려준다.
  final Future<bool> Function(Widget dialog) confirm;

  @override
  State<LiveBookingRows> createState() => _LiveBookingRowsState();
}

class _LiveBookingRowsState extends State<LiveBookingRows> {
  Set<LiveBooking> _selected = {};
  final _bulk = OverlayPortalController();

  void _select(Set<LiveBooking> next) {
    setState(() => _selected = next);
    if (_selected.isEmpty) {
      _bulk.hide();
    } else if (!_bulk.isShowing) {
      _bulk.show();
    }
  }

  int? _requestingPhone;
  int? _expandedId;

  @override
  void didUpdateWidget(LiveBookingRows oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.roster.resultKey == widget.roster.resultKey) return;
    _expandedId = null;
    _requestingPhone = null;
    _selected = {};
    if (_bulk.isShowing) {
      // 상위 오버레이는 빌드가 끝난 뒤 닫는다. 이전 선택은 즉시 숨긴다.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _selected.isEmpty && _bulk.isShowing) _bulk.hide();
      });
    }
  }

  void _toggleDetails(int id) {
    widget.vm.hidePhone();
    setState(() => _expandedId = _expandedId == id ? null : id);
  }

  /// 처리할 신청의 금액·입금자를 확인 창에서 보여 주고, 확인한 경우에만 서버에 보낸다.
  Future<void> _review(_Operation operation, List<LiveBooking> bookings) async {
    widget.vm.hidePhone();
    final resultKey = widget.roster.resultKey;
    final selection = _selected;
    final confirmed = await widget.confirm(_dialog(operation, bookings));
    if (!confirmed ||
        !mounted ||
        widget.roster.resultKey != resultKey ||
        !identical(selection, _selected)) {
      return;
    }
    final vm = widget.vm;
    final ids = {for (final booking in bookings) booking.bookingId};
    await widget.run(
      () => switch (operation) {
        _Operation.confirm => vm.confirm(ids),
        _Operation.revert when ids.length == 1 => vm.revert(ids.single),
        _Operation.revert => vm.revertSelected(ids),
        _Operation.completeCancellation => vm.completeCancellation(ids.single),
      },
      '처리 상태를 다시 확인해 주세요.',
    );
  }

  Widget _dialog(_Operation operation, List<LiveBooking> bookings) {
    final single = bookings.length == 1 ? bookings.single : null;
    var quantity = 0;
    var amount = 0;
    for (final booking in bookings) {
      quantity += booking.quantity;
      amount += booking.amount;
    }
    final (title, message, confirmLabel) = switch ((
      operation,
      single?.cancelState,
    )) {
      (_Operation.confirm, _) => (
        '입금을 확인할까요?',
        '확인하면 신청 수량만큼 입장 QR이 발급돼요.',
        '입금 확인',
      ),
      (_Operation.revert, _) => (
        '입금 확인을 취소할까요?',
        '신청은 유지되고 입금 대기로 돌아가요.\n다시 확인할 때까지 입장 QR을 쓸 수 없어요.',
        '확인 취소',
      ),
      (
        _Operation.completeCancellation,
        LiveBookingCancelState.paymentCheckNeeded,
      ) =>
        (
          '입금 여부를 확인했나요?',
          '입금 내역이 있다면 직접 환불한 뒤 눌러 주세요. 입금이 없으면 환불하지 않아도 돼요.\n취소 완료로 바꾸면 되돌릴 수 없어요.',
          '환불 완료',
        ),
      (_Operation.completeCancellation, _) => (
        '환불을 마쳤나요?',
        '직접 환불을 마친 뒤 눌러 주세요.\n취소 완료로 바꾸면 되돌릴 수 없어요.',
        '환불 완료',
      ),
    };
    final dialog = AppDialog(
      adaptiveLayout: true,
      title: title,
      message: message,
      details: [
        if (single == null)
          (label: '선택한 신청', value: '${bookings.length}건')
        else
          (label: '신청자', value: '${single.name} ${single.phoneLast4}'),
        (label: '신청 금액', value: '${formatTicketPrice(amount)} ($quantity매)'),
        if (single != null && single.depositorName.isNotEmpty)
          (label: '입금자명', value: single.depositorName),
        if (single?.paidAt case final at?)
          (label: '입금 완료', value: formatBookingTime(at).substring(5)),
        if (single?.canceledAt case final at?)
          (label: '취소 요청', value: formatBookingTime(at).substring(5)),
      ],
      cancelLabel: '닫기',
      confirmLabel: confirmLabel,
      raisedSurface: true,
    );
    // 단건 창은 명단과 별도의 경로에서 신청자·연락처·입금자명을 표시한다.
    return single == null ? dialog : ReplayMask(child: dialog);
  }

  Future<void> _togglePhone(int id) async {
    if (widget.roster.phoneBookingId == id) {
      widget.vm.hidePhone();
      return;
    }
    if (_requestingPhone != null) return;
    final resultKey = widget.roster.resultKey;
    setState(() => _requestingPhone = id);
    await widget.run(
      () => widget.vm.revealPhone(id),
      '연락처를 불러오지 못했어요. 조회 권한을 확인해 주세요.',
    );
    if (mounted && widget.roster.resultKey == resultKey) {
      setState(() => _requestingPhone = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final roster = widget.roster;
    final list = roster.list;
    final rows = roster.visibleBookings;
    final selected = _selected;
    // 첫 체크가 명령을 정한다. 선택 전 전체선택은 처리할 대기가 있으면 확인을 우선한다.
    final reverting = selected.isEmpty
        ? !rows.any((row) => row.canConfirm)
        : selected.first.canRevert;
    final eligible = rows
        .where((row) => reverting ? roster.canRevert(row) : row.canConfirm)
        .toSet();
    final selectable = roster.canManagePayment && eligible.isNotEmpty;
    final operation = reverting ? '확인 취소' : '입금 확인';
    bool current() =>
        mounted &&
        widget.roster.resultKey == roster.resultKey &&
        identical(selected, _selected) &&
        !roster.refreshing;

    Widget? checkbox(LiveBooking row) {
      if (!selectable || (!row.canConfirm && !roster.canRevert(row))) {
        return null;
      }
      final action = row.canConfirm ? '입금 확인' : '확인 취소';
      return AppCheckbox(
        key: ValueKey('live_booking_select_${row.bookingId}'),
        checked: selected.contains(row),
        semanticLabel: '${row.name} $action 선택',
        onChanged: selected.isNotEmpty && !eligible.contains(row)
            ? null
            : (checked) {
                if (!current()) return;
                _select(
                  checked ? {...selected, row} : ({...selected}..remove(row)),
                );
              },
      );
    }

    // 명단은 공연 상세 스크롤의 일부다. 선택이 바뀌어도 관객 행의 위치를 유지한다.
    return OverlayPortal(
      controller: _bulk,
      overlayChildBuilder: (context) => selected.isEmpty
          ? const SizedBox.shrink()
          : MediaQuery.fromView(
              view: View.of(context),
              child: _BulkConfirmationBar(
                count: selected.length,
                reverting: reverting,
                onPressed: () {
                  if (!current() || !eligible.containsAll(selected)) return;
                  _review(
                    reverting ? _Operation.revert : _Operation.confirm,
                    selected.toList(),
                  );
                },
              ),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (selectable)
            Row(
              children: [
                AppCheckbox(
                  key: const ValueKey('live_booking_select_all'),
                  semanticLabel: '$operation 전체 선택',
                  checked: selected.length == eligible.length,
                  onChanged: (checked) {
                    if (current()) _select(checked ? eligible : {});
                  },
                ),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: context.textStyles.caption1Regular,
                      children: [
                        TextSpan(text: '$operation 전체선택  '),
                        TextSpan(
                          text: '(${selected.length}/${eligible.length})',
                          style: TextStyle(color: context.colors.labelNeutral),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          for (final row in rows)
            LiveBookingPaymentRow(
              key: ValueKey('live_booking_row_${row.bookingId}'),
              booking: row,
              showPaymentDetails: roster.showPaymentDetails,
              statusLabel: _statusLabel(row),
              paymentNote: _paymentNote(row),
              expanded: list.canViewPhone && _expandedId == row.bookingId,
              onToggleDetails: list.canViewPhone
                  ? () => _toggleDetails(row.bookingId)
                  : null,
              showSelectionColumn: selectable,
              selection: checkbox(row),
              action: _rowAction(row),
              phoneNumber: roster.phoneBookingId == row.bookingId
                  ? roster.phoneNumber
                  : null,
              phoneAction: list.canViewPhone
                  ? AppButton(
                      key: ValueKey('live_booking_phone_${row.bookingId}'),
                      variant: AppButtonVariant.weak,
                      size: AppButtonSize.small,
                      label: roster.phoneBookingId == row.bookingId
                          ? '번호 숨기기'
                          : '번호 보기',
                      onPressed: _requestingPhone == null
                          ? () => _togglePhone(row.bookingId)
                          : null,
                    )
                  : null,
            ),
          if (_selected.isNotEmpty)
            // SliverSafeArea 안에서는 하단 여백을 이미 제외한 값이다.
            SizedBox(
              height:
                  _BulkConfirmationBar.height +
                  MediaQuery.paddingOf(context).bottom,
            ),
        ],
      ),
    );
  }

  String _statusLabel(LiveBooking row) {
    if (row.status == LiveBookingStatus.canceled) {
      final all = widget.roster.filter == LiveBookingFilter.all;
      return switch (row.cancelState) {
        LiveBookingCancelState.cancelDone => '취소 완료',
        LiveBookingCancelState.refundNeeded => all ? '환불 필요' : '입금 완료',
        LiveBookingCancelState.paymentCheckNeeded => all ? '입금 확인 필요' : '확인 필요',
        null => '취소',
      };
    }
    if (row.status == LiveBookingStatus.entered) return '입장';
    if (widget.roster.free || row.amount == 0) return '무료';
    return row.status == LiveBookingStatus.paid ? '입금 완료' : '확인 필요';
  }

  String? _paymentNote(LiveBooking row) {
    final roster = widget.roster;
    if (!roster.canManagePayment || row.amount <= 0) return null;
    if (row.status == LiveBookingStatus.onsite) {
      return '첫 입장 처리 시 신청 전체가 입금 완료로 바뀌어요.';
    }
    return switch (roster.revertBlocks[row.bookingId]) {
      LiveBookingRevertBlock.entered => '입장한 티켓이 있어 확인을 취소할 수 없어요.',
      LiveBookingRevertBlock.awaitingRefresh => '입금 확인을 취소했어요. 명단을 새로고침해 주세요.',
      null => null,
    };
  }

  Widget? _rowAction(LiveBooking row) {
    if (!widget.roster.canManagePayment) return null;
    VoidCallback review(_Operation operation) =>
        () => _review(operation, [row]);
    if (row.canConfirm) {
      return AppButton(
        key: ValueKey('live_booking_confirmOne_${row.bookingId}'),
        label: '입금 확인하기',
        size: AppButtonSize.small,
        onPressed: review(_Operation.confirm),
      );
    }
    if (widget.roster.canRevert(row)) {
      return AppButton(
        key: ValueKey('live_booking_revert_${row.bookingId}'),
        label: '확인 취소하기',
        size: AppButtonSize.small,
        variant: AppButtonVariant.weak,
        onPressed: review(_Operation.revert),
      );
    }
    if (row.canCompleteCancellation) {
      return AppButton(
        key: ValueKey('live_booking_cancel_${row.bookingId}'),
        label: '환불하기',
        size: AppButtonSize.small,
        variant: AppButtonVariant.danger,
        onPressed: review(_Operation.completeCancellation),
      );
    }
    return null;
  }
}

/// 명단 바깥의 Overlay에서 슬리버가 차감하기 전의 키보드·시스템 여백을 적용한다.
class _BulkConfirmationBar extends StatelessWidget {
  const _BulkConfirmationBar({
    required this.count,
    required this.reverting,
    required this.onPressed,
  });
  static const height =
      AppSpacing.x2_5 + AppButtonTokens.largeHeight + AppSpacing.x3_5;

  final int count;
  final bool reverting;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.viewInsetsOf(context).bottom > 0 ||
        ModalRoute.isCurrentOf(context) == false) {
      return const SizedBox.shrink();
    }
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Material(
        color: context.colors.raisedSurface,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.x5,
              AppSpacing.x2_5,
              AppSpacing.x5,
              AppSpacing.x3_5,
            ),
            child: AppButton(
              key: ValueKey(
                reverting
                    ? 'live_booking_revert_selected'
                    : 'live_booking_confirm',
              ),
              label: reverting ? '$count건 입금 취소' : '$count건 입금 확인',
              onPressed: onPressed,
            ),
          ),
        ),
      ),
    );
  }
}
