import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/qr/qr_list_card.dart';
import '../../../../shared/widgets/replay_mask.dart';
import '../../models/live_entry.dart';
import '../view_models/live_entry_view_model.dart';
import 'live_entry_guest_details.dart';

/// Figma 2217:123739, 124734, 123759. 권한이 회수되면 화면과 함께 사라져야
/// 하므로 별도 모달 경로에 관객 정보를 복사하지 않고 현재 상태에서 그린다.
class LiveEntrySheet extends StatelessWidget {
  const LiveEntrySheet({
    super.key,
    required this.state,
    required this.selected,
    required this.searching,
    required this.onConfirm,
    required this.onDismiss,
    required this.onReconcile,
    required this.onClose,
  });

  final LiveEntryState state;
  final LiveEntryGuest? selected;
  final bool searching;
  final VoidCallback onConfirm;
  final VoidCallback onDismiss;
  final VoidCallback onReconcile;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final receipt = state.admission.asData?.value;
    final guest = receipt?.guest ?? selected;
    final backLabel = searching ? '검색 결과로 돌아가기' : '다음 스캔';
    return SafeArea(
      bottom: false,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: SingleChildScrollView(
          child: Material(
            type: MaterialType.transparency,
            child: AppBottomSheet(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.x4,
                children: [
                  if (state.admission.isLoading)
                    const AppButton(
                      label: '입장 처리 중',
                      loading: true,
                      onPressed: null,
                    )
                  else if (state.needsReconciliation) ...[
                    const AppModalHeader(
                      title: '입장 결과를 받지 못했어요',
                      subtitle: '입장 현황을 다시 조회하고 해당 관객의 입장 여부를 확인해 주세요.',
                    ),
                    AppButton(
                      key: const ValueKey('live_entry_reconcile'),
                      label: '입장 현황 다시 조회',
                      onPressed: onReconcile,
                    ),
                    AppButton(
                      label: '현장 입장 종료',
                      variant: AppButtonVariant.weak,
                      onPressed: onClose,
                    ),
                  ] else if (state.awaitingNextScan) ...[
                    const AppModalHeader(
                      title: '입장 현황을 다시 불러왔어요',
                      subtitle:
                          '해당 관객의 입장 여부를 확인하고 이전 QR을 치운 뒤 다음 티켓을 스캔해 주세요.',
                    ),
                    AppButton(
                      key: const ValueKey('live_entry_restart'),
                      label: '다음 스캔',
                      onPressed: onDismiss,
                    ),
                  ] else if (state.admission.hasError) ...[
                    _EntryError(error: state.admission.error),
                    AppButton(
                      key: const ValueKey('live_entry_retry'),
                      label: searching ? backLabel : '다시 스캔',
                      onPressed: onDismiss,
                    ),
                  ] else if (guest != null) ...[
                    _GuestInfo(
                      key: ValueKey(
                        receipt == null
                            ? 'live_entry_selected'
                            : 'live_entry_receipt',
                      ),
                      guest: guest,
                      receipt: receipt,
                    ),
                    if (receipt != null)
                      AppButton(
                        key: const ValueKey('live_entry_done'),
                        label: backLabel,
                        onPressed: onDismiss,
                      )
                    else ...[
                      if (guest.status == 'ONSITE')
                        const AppNotice(
                          key: ValueKey('live_entry_onsite_payment'),
                          message: '첫 입장을 처리하면 신청 전체가 입금 확인돼요. 전체 금액이 입금됐는지 확인해 주세요.',
                        ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: AppSpacing.x2,
                        children: [
                          if (guest.canEnter)
                            AppButton(
                              key: const ValueKey('live_entry_confirm'),
                              label: guest.status == 'ONSITE'
                                  ? '입금 확인 후 1명 입장'
                                  : '1명 입장 처리',
                              onPressed: onConfirm,
                            ),
                          AppButton(
                            key: const ValueKey('live_entry_cancel'),
                            label: '닫기',
                            variant: AppButtonVariant.weak,
                            onPressed: onDismiss,
                          ),
                        ],
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GuestInfo extends StatelessWidget {
  const _GuestInfo({super.key, required this.guest, this.receipt});

  final LiveEntryGuest guest;
  final LiveEntryReceipt? receipt;

  @override
  Widget build(BuildContext context) {
    final text = context.textStyles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x4,
      children: [
        Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: AppSpacing.x2_5,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(guest.name, style: text.title2SemiBold),
                  ReplayMask(
                    child: Text(
                      '***-****-${guest.phoneLast4}',
                      style: text.body1Medium.copyWith(
                        color: context.colors.labelAlternative,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.x2),
            LiveEntryGuestBadge(guest: guest),
          ],
        ),
        QrListCard(
          rows: [
            if (receipt == null) ...[
              (label: '신청 번호', value: '${guest.bookingId}'),
              if (guest.depositorName case final name? when name != guest.name)
                (label: '입금자', value: name),
            ],
            ...liveEntryGuestRows(guest),
            if (receipt == null &&
                guest.status == 'ONSITE' &&
                guest.amount != null)
              (label: '신청 전체 입금액', value: '${guest.amount}원'),
            if (receipt case final result?)
              (label: '입장 시각', value: _time(result) ?? '확인 필요'),
          ],
        ),
        if (receipt != null)
          Semantics(
            liveRegion: true,
            child: const AppNotice(message: '1명 입장을 처리했어요.'),
          ),
      ],
    );
  }
}

class _EntryError extends StatelessWidget {
  const _EntryError({required this.error});
  final Object? error;

  @override
  Widget build(BuildContext context) {
    final (title, subtitle) = switch (error) {
      ApiException(code: 'ENTRY_001') => (
        '등록되지 않은 QR이에요',
        '해당 공연의 입장권을 확인해 주세요.',
      ),
      ApiException(code: 'ENTRY_002' || 'BOOKING_006') => (
        '다른 공연의 티켓이에요',
        '공연을 다시 확인해 주세요.',
      ),
      ApiException(code: 'ENTRY_003') => (
        '입장할 수 없는 신청이에요',
        '입금 대기 중이거나 취소된 신청이에요.',
      ),
      ApiException(code: 'ENTRY_004') => ('이미 입장한 티켓이에요', '다른 입장권인지 확인해 주세요.'),
      ApiException(code: 'ENTRY_005') => ('모두 입장한 신청이에요', '이 신청에 남은 인원이 없어요.'),
      ApiException(statusCode: 409) => (
        '이미 입장했거나 남은 인원이 없어요',
        '최신 입장 현황을 확인해 주세요.',
      ),
      _ => ('입장을 처리하지 못했어요', '티켓과 신청 상태를 확인해 주세요.'),
    };
    return Column(
      spacing: AppSpacing.x4,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: context.colors.backgroundWarning,
            shape: BoxShape.circle,
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.x4_5),
            child: AppIcon(
              AppIcons.exclamation,
              color: context.colors.statusDestructive,
            ),
          ),
        ),
        AppModalHeader(title: title, subtitle: subtitle, centered: true),
      ],
    );
  }
}

String? _time(LiveEntryReceipt receipt) {
  final time = DateTime.tryParse(receipt.enteredAt)?.toLocal();
  if (time == null) return null;
  return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
}

/// Figma 2217:124709, 123707. 완료 알림은 다음 조작이나 화면 전환을 막지 않는다.
class LiveEntrySuccessNotice extends StatelessWidget {
  const LiveEntrySuccessNotice({
    super.key,
    required this.receipt,
    required this.searching,
  });
  final LiveEntryReceipt receipt;
  final bool searching;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final label = context.textStyles.caption1SemiBold.copyWith(
      color: searching ? colors.accentText : colors.labelNormal,
    );
    return IgnorePointer(
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
          child: Align(
            alignment: searching ? Alignment.bottomCenter : Alignment.topCenter,
            child: Container(
              margin: const EdgeInsets.all(AppSpacing.x5),
              padding: const EdgeInsets.all(AppSpacing.x3_5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.md),
                color: searching
                    ? colors.primaryTintSurface
                    : colors.backgroundNormal,
              ),
              child: Row(
                spacing: AppSpacing.x2,
                children: [
                  AppIcon(
                    searching
                        ? AppIcons.checkCircle
                        : AppIcons.entryCheckCircle,
                    size: AppSpacing.x5,
                  ),
                  Expanded(
                    child: Text(
                      '${receipt.guest.name}님 1명 입장했어요',
                      style: label,
                    ),
                  ),
                  if (_time(receipt) case final time?) Text(time, style: label),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
