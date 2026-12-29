import 'package:flutter/material.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/app_selection_controls.dart';
import '../../models/live_entry.dart';

/// 명단에서 선택한 신청에만 유효한 확인이다. 체크 자체로는 서버에 쓰지 않는다.
class LiveEntryAdmissionActions extends StatefulWidget {
  const LiveEntryAdmissionActions({
    super.key,
    required this.guest,
    required this.onConfirm,
    required this.onDismiss,
  });

  final LiveEntryGuest guest;
  final ValueChanged<LiveEntryGuest?> onConfirm;
  final VoidCallback onDismiss;

  @override
  State<LiveEntryAdmissionActions> createState() =>
      _LiveEntryAdmissionActionsState();
}

class _LiveEntryAdmissionActionsState extends State<LiveEntryAdmissionActions> {
  bool _checked = false;

  void _check(bool value) => setState(() => _checked = value);

  @override
  Widget build(BuildContext context) {
    final guest = widget.guest;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x2,
      children: [
        if (guest.canEnter && guest.requiresPaymentCheck) ...[
          AppNotice(
            key: const ValueKey('live_entry_onsite_payment'),
            message: guest.amount == null
                ? '신청 금액이 표시되지 않아요.\n'
                      '입장 전 전액 입금을 직접 확인해 주세요.\n'
                      '첫 1명이 입장할 때 전액이 기록돼요.'
                : '첫 1명이 입장할 때 신청 전체의 입금이 기록돼요.',
          ),
          MergeSemantics(
            child: InkWell(
              onTap: () => _check(!_checked),
              child: Row(
                children: [
                  AppCheckbox(checked: _checked, onChanged: _check),
                  Expanded(
                    child: Text(
                      '신청 ${guest.quantity}매 전액 입금을 확인했어요',
                      style: context.textStyles.body1SemiBold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (guest.canEnter)
          AppButton(
            key: const ValueKey('live_entry_confirm'),
            label: '1명 입장 처리',
            onPressed: guest.requiresPaymentCheck && !_checked
                ? null
                : () => widget.onConfirm(_checked ? guest : null),
          ),
        AppButton(
          key: const ValueKey('live_entry_cancel'),
          label: '닫기',
          variant: AppButtonVariant.weak,
          onPressed: widget.onDismiss,
        ),
      ],
    );
  }
}
