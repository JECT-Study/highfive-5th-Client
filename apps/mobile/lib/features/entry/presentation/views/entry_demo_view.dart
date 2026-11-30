import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/qr/qr_list_card.dart';
import '../../models/entry_ticket.dart';
import '../providers/entry_providers.dart';
import '../view_models/entry_view_model.dart';
import '../view_models/onsite_application_view_model.dart';
import '../widgets/entry_dev_cases_panel.dart';
import '../widgets/entry_name_search.dart';
import '../widgets/entry_scan_waiting.dart';
import '../widgets/entry_status_display.dart';
import 'onsite_application_view.dart';

/// 각 라우트 인스턴스의 소유 범위. 같은 프리뷰 안의 View들은 이 원장과 VM을 공유한다.
class EntryDemoRoot extends StatelessWidget {
  const EntryDemoRoot({super.key, this.onBack, this.canPop = true});

  final VoidCallback? onBack;
  final bool canPop;

  @override
  Widget build(BuildContext context) => ProviderScope(
    overrides: [entryRepositoryProvider.overrideWith(createEntryRepository)],
    child: _EntryDemoNavigation(onBack: onBack, canPop: canPop),
  );
}

/// J175의 당일 카드도 이 루트의 콜백으로 연결한다. 표면 전환 때 원장을 재생성하지 않는다.
class _EntryDemoNavigation extends ConsumerStatefulWidget {
  const _EntryDemoNavigation({this.onBack, required this.canPop});

  final VoidCallback? onBack;
  final bool canPop;

  @override
  ConsumerState<_EntryDemoNavigation> createState() =>
      _EntryDemoNavigationState();
}

class _EntryDemoNavigationState extends ConsumerState<_EntryDemoNavigation> {
  bool _onsite = false;

  @override
  Widget build(BuildContext context) {
    // 표면을 이동해도 선택·검색·현황과 현장 단계가 같은 라우트 수명을 갖는다.
    ref.watch(entryViewModelProvider);
    ref.watch(onsiteApplicationViewModelProvider);
    if (_onsite) {
      return OnsiteApplicationView(
        isActive: () => mounted && _onsite,
        onBack: () => setState(() => _onsite = false),
        onLookup: () {
          final vm = ref.read(entryViewModelProvider.notifier);
          vm.openSearch();
          vm.search('현장 합성 관객');
          setState(() => _onsite = false);
        },
        onInspectBooking: (bookingId) {
          ref.read(entryViewModelProvider.notifier).openBooking(bookingId);
          setState(() => _onsite = false);
        },
      );
    }
    return EntryDemoView(
      isActive: () => mounted && !_onsite,
      onBack: widget.onBack,
      canPop: widget.canPop,
      onOpenOnsite: () => setState(() => _onsite = true),
    );
  }
}

/// 개발용 사례 선택 → 결과 → 확정 흐름. 스캔 가능한 그림이나 카메라 입력은 없다.
/// Layout: 상단 공연/현황, 중앙 사각 대기 영역 또는 결과 시트, 별도 접이식 DEV 사례.
/// 대기 → 조회만 / ready → 확정 또는 닫기 / 완료·거절 → 다음 합성 스캔.
class EntryDemoView extends ConsumerWidget {
  const EntryDemoView({
    super.key,
    this.onBack,
    this.canPop = true,
    this.onOpenOnsite,
    this.isActive,
  });

  final VoidCallback? onBack;
  final bool canPop;
  final VoidCallback? onOpenOnsite;
  final bool Function()? isActive;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(entryViewModelProvider);
    final vm = ref.read(entryViewModelProvider.notifier);
    final result = state.result;
    final selection = state.selection;
    final deniedSearch =
        state.searching && result?.verdict == EntryVerdict.denied;
    bool foreground() =>
        context.mounted &&
        (isActive?.call() ?? true) &&
        ModalRoute.of(context)?.isCurrent == true;
    VoidCallback guarded(VoidCallback command) => () {
      if (foreground()) command();
    };
    void back() {
      if (!foreground()) return;
      if (state.searching) {
        FocusScope.of(context).unfocus();
        vm.closeSearch();
      } else {
        (onBack ?? () => Navigator.of(context).maybePop())();
      }
    }

    final scaffold = Scaffold(
      appBar: AppTopBar(
        title: state.searching ? '이름으로 찾기' : '합성 입장 프리뷰',
        leading: AppIconButton(
          key: ValueKey(state.searching ? 'entry_search_back' : 'entry_back'),
          icon: const Icon(Icons.arrow_back_ios_new),
          tooltip: state.searching ? '스캔으로 돌아가기' : '프리뷰 닫기',
          onPressed: back,
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          key: ValueKey((state.searching, result != null)),
          padding: const EdgeInsets.all(AppSpacing.x4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.x4,
            children: [
              const AppNotice(message: 'DEV · 가명과 합성 티켓만 사용합니다. 실제 입장이 아닙니다.'),
              Text(
                '합성 공연',
                textAlign: TextAlign.center,
                style: context.textStyles.title1Bold.copyWith(
                  color: context.colors.labelNormal,
                ),
              ),
              EntryStatusDisplay(totals: state.totals),
              if (result == null && !state.searching && onOpenOnsite != null)
                AppButton(
                  key: const ValueKey('entry_onsite_application'),
                  label: 'DEV · 현장 신청 목록 및 모의 입금 확인',
                  variant: AppButtonVariant.weak,
                  onPressed: guarded(() => onOpenOnsite?.call()),
                ),
              if (result == null && state.searching)
                EntryNameSearch(
                  query: state.query,
                  matches: state.matches,
                  onChanged: (query) {
                    if (foreground()) vm.search(query);
                  },
                  onSelect: (bookingId) {
                    if (!foreground()) return;
                    FocusScope.of(context).unfocus();
                    vm.selectBooking(bookingId);
                  },
                )
              else if (result == null)
                EntryScanWaiting(
                  key: const ValueKey('entry_scan'),
                  onScan: (id) {
                    if (foreground()) vm.scan(id);
                  },
                  onDenied: guarded(vm.revokePermission),
                  onSearch: guarded(vm.openSearch),
                )
              else
                AppBottomSheet(
                  key: ValueKey(_stateKey(result.verdict)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.x4,
                    children: [
                      AppModalHeader(
                        title: _title(result.verdict),
                        subtitle: result.verdict == EntryVerdict.ready
                            ? '선택한 합성 티켓 1매를 입장 처리합니다.'
                            : null,
                      ),
                      if (result.guest case final guest?)
                        QrListCard(
                          key: const ValueKey('entry_guest_details'),
                          rows: [
                            (label: '예매자', value: guest.booking.name),
                            (label: '합성 신청', value: guest.booking.id),
                            (label: '가짜 뒷자리', value: guest.booking.phoneSuffix),
                            (label: '신청 수량', value: '${guest.quantity}매'),
                            (label: '남은 인원', value: '${guest.remaining}명'),
                            (label: '초대 밴드', value: guest.booking.band),
                            (
                              label: '신청 상태',
                              value: switch (guest.booking.status) {
                                EntryBookingStatus.confirmed => '입금 확인',
                                EntryBookingStatus.pending => '입금 대기',
                                EntryBookingStatus.cancelled => '취소',
                              },
                            ),
                            (label: '합성 티켓 단위', value: guest.ticketId),
                            if (result.enteredAt case final enteredAt?)
                              (
                                label: '최초 입장 시각 (UTC)',
                                value: enteredAt
                                    .toUtc()
                                    .toIso8601String()
                                    .substring(11, 19),
                              ),
                          ],
                        ),
                      if (result.verdict == EntryVerdict.ready)
                        AppButton(
                          key: const ValueKey('entry_confirm'),
                          label: '1명 입장 처리',
                          onPressed: guarded(() => vm.confirm(selection)),
                        ),
                      AppButton(
                        key: ValueKey(
                          deniedSearch
                              ? 'entry_search_denied_back'
                              : result.verdict == EntryVerdict.ready
                              ? 'entry_close_result'
                              : 'entry_next_scan',
                        ),
                        label: deniedSearch
                            ? '스캔으로 돌아가기'
                            : result.verdict == EntryVerdict.ready
                            ? '닫기'
                            : (state.searching ? '검색 결과로 돌아가기' : '다음 합성 스캔'),
                        variant: AppButtonVariant.weak,
                        onPressed: deniedSearch ? back : guarded(vm.nextScan),
                      ),
                      if (result.verdict == EntryVerdict.ready)
                        EntryDevCasesPanel(
                          child: AppButton(
                            key: const ValueKey('entry_revoke_before_confirm'),
                            label: 'DEV · 확정 직전 권한 상실 재현',
                            variant: AppButtonVariant.weak,
                            onPressed: guarded(vm.revokePermission),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    final page = PopScope<Object?>(
      canPop: !foreground() || (canPop && !state.searching),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && foreground() && (state.searching || onBack != null)) {
          back();
        }
      },
      child: scaffold,
    );
    // Router의 직접 진입도 자식 검색을 먼저 닫는다. 루트 폴백과 한 곳에서 판단한다.
    if (onBack == null || Router.maybeOf(context) == null) return page;
    return BackButtonListener(
      onBackButtonPressed: () async {
        if (!foreground()) return false;
        if (state.searching || !canPop) {
          back();
          return true;
        }
        return false;
      },
      child: page,
    );
  }

  static String _stateKey(EntryVerdict verdict) => switch (verdict) {
    EntryVerdict.ready => 'entry_result',
    EntryVerdict.admitted => 'entry_complete',
    EntryVerdict.duplicate => 'entry_duplicate',
    EntryVerdict.wrongConcert => 'entry_wrong_concert',
    EntryVerdict.unknown => 'entry_unknown',
    EntryVerdict.expired => 'entry_expired',
    EntryVerdict.denied => 'entry_denied',
    EntryVerdict.cancelled => 'entry_cancelled',
    EntryVerdict.unpaid => 'entry_unpaid',
  };

  static String _title(EntryVerdict verdict) => switch (verdict) {
    EntryVerdict.ready => '입장 정보 확인',
    EntryVerdict.admitted => '입장이 완료되었어요',
    EntryVerdict.duplicate => '이미 입장한 티켓이에요',
    EntryVerdict.wrongConcert => '다른 공연의 티켓이에요',
    EntryVerdict.unknown => '등록되지 않은 합성 티켓이에요',
    EntryVerdict.expired => '만료된 티켓이에요',
    EntryVerdict.denied => '입장 처리 권한이 없어요',
    EntryVerdict.cancelled => '취소된 신청이에요',
    EntryVerdict.unpaid => '입금 확인 전에는 입장할 수 없어요',
  };
}
