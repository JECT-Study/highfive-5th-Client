import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/qr/qr_list_card.dart';
import '../../../../shared/widgets/show/deposit_check_card.dart';
import '../../models/entry_ticket.dart';
import '../../models/onsite_application.dart';
import '../view_models/entry_view_model.dart';
import '../view_models/onsite_application_view_model.dart';
import '../widgets/entry_dev_cases_panel.dart';
import '../widgets/entry_status_display.dart';

/// Layout: 기존 입장 루트 안의 스크롤 화면. 상단 현황 → 신청 표식 →
/// 자기 밴드 현장 목록 → 별도 증빙 검토. 모든 값과 간격은 shared 위젯/토큰을 쓴다.
/// 표식 열기/닫기는 읽기, 합성 접수는 pending, 증빙 열기는 읽기,
/// 명시적 입금 확인만 confirmed, 실제 입장 버튼은 기존 이름 검색 화면에만 있다.
class OnsiteApplicationView extends ConsumerWidget {
  const OnsiteApplicationView({
    super.key,
    required this.onBack,
    required this.onLookup,
    required this.onInspectBooking,
    this.isActive,
  });

  final VoidCallback onBack;
  final VoidCallback onLookup;
  final ValueChanged<String> onInspectBooking;
  final bool Function()? isActive;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(onsiteApplicationViewModelProvider);
    final vm = ref.read(onsiteApplicationViewModelProvider.notifier);
    final entry = ref.watch(entryViewModelProvider);
    final request = state.request;
    final review = state.review;
    final rows = state.rows;
    bool foreground() =>
        context.mounted &&
        (isActive?.call() ?? true) &&
        ModalRoute.of(context)?.isCurrent == true;
    VoidCallback guarded(VoidCallback command) => () {
      if (foreground()) command();
    };
    void back() {
      if (!foreground()) return;
      if (request != null) {
        vm.closeApplicationSheet(request);
      } else if (review != null) {
        vm.closeTransfer(review);
      } else {
        onBack();
      }
    }

    final page = PopScope<Object?>(
      canPop: !foreground(),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && foreground()) back();
      },
      child: Scaffold(
        key: const ValueKey('onsite_page'),
        appBar: AppTopBar(
          title: 'DEV · 현장 신청',
          leading: AppIconButton(
            key: const ValueKey('onsite_back'),
            icon: const AppIcon(AppIcons.arrowBack),
            tooltip: '이전 단계',
            onPressed: back,
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.x4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.x4,
              children: [
                const AppNotice(
                  message: 'DEV · 관객 웹 대신 합성 신청을 만듭니다. 실제 신청·이체·입장이 아닙니다.',
                ),
                EntryStatusDisplay(totals: entry.totals),
                if (state.outcome case final outcome?)
                  AppNotice(
                    key: ValueKey('onsite_outcome_${outcome.name}'),
                    message: switch (outcome) {
                      OnsiteVerdict.pending => '현장 신청 2매 접수 · 입금 대기 · 입장 불가',
                      OnsiteVerdict.confirmed =>
                        '입금 확인 완료 · 입장 여부는 티켓별 현황에서 확인하세요.',
                      OnsiteVerdict.cancelled => '현장 신청이 취소되었습니다.',
                      OnsiteVerdict.denied => '현재 권한이나 신청 상태로는 처리할 수 없습니다.',
                      OnsiteVerdict.closed =>
                        '현장 접수 마감 · 기존 확인 티켓은 별도로 입장할 수 있습니다.',
                    },
                  ),
                if (rows == null)
                  const AppNotice(
                    key: ValueKey('onsite_denied'),
                    message: '현장 신청을 볼 권한이 없습니다.',
                  )
                else if (request != null)
                  AppBottomSheet(
                    key: const ValueKey('onsite_application_sheet'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpacing.x4,
                      children: [
                        const AppModalHeader(
                          title: '현장 신청용 QR 자리표시자',
                          subtitle: '입장권이 아닙니다. 스캔·링크·관객 웹 연결이 없습니다.',
                        ),
                        AspectRatio(
                          key: const ValueKey('onsite_qr_placeholder'),
                          aspectRatio: 1,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: context.colors.backgroundAlternative,
                              borderRadius: BorderRadius.circular(AppRadius.xl),
                            ),
                            child: Center(
                              child: Text(
                                'DEV 신청 표식\n스캔 불가',
                                textAlign: TextAlign.center,
                                style: context.textStyles.body1Medium.copyWith(
                                  color: context.colors.labelNormal,
                                ),
                              ),
                            ),
                          ),
                        ),
                        AppButton(
                          key: const ValueKey('onsite_create_pending'),
                          label: 'DEV · 합성 현장 신청 2매 접수',
                          onPressed: state.salesOpen == true
                              ? guarded(() => vm.createPending(request))
                              : null,
                        ),
                        AppButton(
                          key: const ValueKey('onsite_close_sheet'),
                          label: '닫기',
                          variant: AppButtonVariant.weak,
                          onPressed: guarded(
                            () => vm.closeApplicationSheet(request),
                          ),
                        ),
                      ],
                    ),
                  )
                else if (review != null)
                  AppBottomSheet(
                    key: const ValueKey('onsite_transfer_review'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpacing.x4,
                      children: [
                        const AppModalHeader(
                          title: '모의 이체 증빙 검토',
                          subtitle: '실제 이체 사실이 아닙니다. 이 화면을 열어도 입금은 확정되지 않습니다.',
                        ),
                        QrListCard(
                          rows: [
                            (
                              label: '대상',
                              value: rows
                                  .singleWhere(
                                    (row) => row.id == review.bookingId,
                                  )
                                  .name,
                            ),
                            (label: '합성 신청', value: review.bookingId),
                            (label: '검토 자료', value: 'DEV 가상 이체 완료 표시 · 2매'),
                          ],
                        ),
                        AppButton(
                          key: const ValueKey('onsite_confirm_deposit'),
                          label: '모의 입금 확인 (자기 밴드 담당)',
                          onPressed: guarded(() => vm.confirmDeposit(review)),
                        ),
                        AppButton(
                          key: const ValueKey('onsite_cancel_review'),
                          label: '검토 취소',
                          variant: AppButtonVariant.weak,
                          onPressed: guarded(() => vm.closeTransfer(review)),
                        ),
                        EntryDevCasesPanel(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: AppSpacing.x4,
                            children: [
                              AppButton(
                                key: const ValueKey(
                                  'onsite_cancel_application',
                                ),
                                label: 'DEV · 검토 중 신청 취소',
                                onPressed: guarded(
                                  () => vm.cancelReviewedApplication(review),
                                ),
                              ),
                              AppButton(
                                key: const ValueKey('onsite_revoke_review'),
                                label: 'DEV · 검토 중 담당 권한 회수',
                                onPressed: guarded(
                                  () => vm.revokePermission(review),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                else ...[
                  AppButton(
                    key: const ValueKey('onsite_open_sheet'),
                    label: state.salesOpen == true
                        ? '신청용 QR 자리표시자 열기'
                        : '현장 신청 마감',
                    onPressed: state.salesOpen == true
                        ? guarded(vm.openApplicationSheet)
                        : null,
                  ),
                  if (rows.isEmpty)
                    const AppNotice(
                      key: ValueKey('onsite_empty'),
                      message: '자기 밴드의 합성 현장 신청이 없습니다.',
                    ),
                  for (final row in rows)
                    Column(
                      key: ValueKey('onsite_row_${row.id}'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpacing.x2,
                      children: [
                        Text(
                          '합성 신청 ${row.id}',
                          key: ValueKey('onsite_identity_${row.id}'),
                          style: context.textStyles.body1Regular.copyWith(
                            color: context.colors.labelAlternative,
                          ),
                        ),
                        DepositCheckCard(
                          status: row.status == EntryBookingStatus.pending
                              ? DepositCheckStatus.unconfirmed
                              : DepositCheckStatus.confirmed,
                          name: row.name,
                          amount: 'DEV 2매',
                          details: [row.band, row.phoneSuffix],
                          tagLabel: row.status == EntryBookingStatus.pending
                              ? '입금 대기'
                              : '입금 확인',
                          actionLabel: row.status == EntryBookingStatus.pending
                              ? '모의 이체 검토'
                              : '이 신청의 입장 정보 확인',
                          onAction: row.status == EntryBookingStatus.pending
                              ? guarded(() => vm.reviewTransfer(row.id))
                              : entry.totals == null
                              ? null
                              : guarded(() => onInspectBooking(row.id)),
                          checked: false,
                          onCheckedChanged: null,
                        ),
                      ],
                    ),
                  AppButton(
                    key: const ValueKey('onsite_lookup'),
                    label: '기존 이름 검색 · 개별 티켓 입장',
                    variant: AppButtonVariant.weak,
                    onPressed: entry.totals == null ? null : guarded(onLookup),
                  ),
                  EntryDevCasesPanel(
                    child: AppButton(
                      key: const ValueKey('onsite_close_sales'),
                      label: 'DEV · 현장 신규 접수 마감',
                      variant: AppButtonVariant.weak,
                      onPressed: state.salesOpen == true
                          ? guarded(vm.closeSales)
                          : null,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    if (Router.maybeOf(context) == null) return page;
    return BackButtonListener(
      onBackButtonPressed: () async {
        if (!foreground()) return false;
        back();
        return true;
      },
      child: page,
    );
  }
}
