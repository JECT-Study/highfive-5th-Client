import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../../shared/widgets/qr/qr_list_card.dart';
import '../../models/entry_ticket.dart';
import '../../models/live_entry.dart';
import '../view_models/live_entry_view_model.dart';
import '../widgets/entry_status_display.dart';
import '../widgets/live_entry_guest_details.dart';
import '../widgets/live_entry_guest_search.dart';
import '../widgets/live_entry_scanner.dart';

class LiveConcertEntryView extends ConsumerStatefulWidget {
  const LiveConcertEntryView({
    super.key,
    required this.concertId,
    this.startWithScanner = false,
    this.onClose,
    this.concertInfo,
  });

  final int concertId;
  final bool startWithScanner;
  final VoidCallback? onClose;
  final Widget? concertInfo;

  @override
  ConsumerState<LiveConcertEntryView> createState() =>
      _LiveConcertEntryViewState();
}

class _LiveConcertEntryViewState extends ConsumerState<LiveConcertEntryView> {
  // 한 번 확인한 공연은 현황 조회가 실패했다가 복구돼도 카메라를 다시 열지 않는다.
  int? _handledShortcutFor;

  @override
  Widget build(BuildContext context) {
    final concertId = widget.concertId;
    final provider = liveEntryProvider(concertId);
    final state = ref.watch(provider);
    final vm = ref.read(provider.notifier);
    final close = widget.onClose ?? () => Navigator.of(context).maybePop();
    final status = state.status.asData?.value;
    final startWithScanner =
        widget.startWithScanner && _handledShortcutFor != concertId;
    if (status != null || state.status.hasError) {
      _handledShortcutFor = concertId;
    }
    if (status != null) {
      return _EntryWorkspace(
        startWithScanner: startWithScanner,
        key: ValueKey(concertId),
        concertInfo: widget.concertInfo,
        state: state,
        vm: vm,
        status: status,
        close: close,
      );
    }
    return Scaffold(
      appBar: _topBar(close),
      body: SafeArea(
        child: state.status.isLoading
            ? const LoadingView()
            : ListView(
                padding: const EdgeInsets.all(AppSpacing.x4),
                children: [
                  if (state.admission.asData?.value != null)
                    const AppNotice(message: '1명 입장을 처리했어요.'),
                  AppNotice(
                    message: switch (state.status.error) {
                      ApiException(statusCode: 401 || 403) ||
                      ApiException(
                        code: 'TICKET_001' || 'CONCERT_001',
                      ) => '이 공연의 입장 현황을 볼 수 없어요.',
                      _ => '입장 현황을 불러오지 못했어요.',
                    },
                  ),
                  const SizedBox(height: AppSpacing.x4),
                  AppButton(
                    key: const ValueKey('live_entry_refresh'),
                    label: '현황 다시 조회',
                    onPressed: state.needsReconciliation
                        ? vm.reconcile
                        : vm.refreshStatus,
                  ),
                ],
              ),
      ),
    );
  }
}

AppTopBar _topBar(VoidCallback close) => AppTopBar(
  title: '공연 입장 관리',
  leading: AppIconButton(
    icon: const AppIcon(AppIcons.arrowBack),
    tooltip: '뒤로 가기',
    onPressed: close,
  ),
);

class _EntryWorkspace extends StatefulWidget {
  const _EntryWorkspace({
    super.key,
    required this.state,
    required this.vm,
    required this.status,
    required this.close,
    required this.startWithScanner,
    required this.concertInfo,
  });

  final LiveEntryState state;
  final LiveEntryViewModel vm;
  final LiveEntryStatus status;
  final VoidCallback close;
  final Widget? concertInfo;
  final bool startWithScanner;

  @override
  State<_EntryWorkspace> createState() => _EntryWorkspaceState();
}

class _EntryWorkspaceState extends State<_EntryWorkspace>
    with WidgetsBindingObserver {
  final _scrollController = ScrollController();
  final _searchFocus = FocusNode();
  bool _scanning = false;
  bool _searchFirst = false;
  late final Timer _statusTimer;

  @override
  void initState() {
    super.initState();
    if (widget.startWithScanner &&
        !widget.state.admission.isLoading &&
        !widget.state.needsReconciliation) {
      widget.vm.armScan();
      _scanning = true;
    }
    WidgetsBinding.instance.addObserver(this);
    _statusTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _refreshVisibleStatus(),
    );
  }

  @override
  void didUpdateWidget(_EntryWorkspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state.admission.isLoading) _searchFirst = false;
    final receipt = widget.state.admission.asData?.value;
    if (receipt != null && receipt != oldWidget.state.admission.asData?.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollController.hasClients) {
          _scrollController.jumpTo(0);
        }
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshVisibleStatus();
  }

  void _refreshVisibleStatus() {
    if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
        ModalRoute.of(context)?.isCurrent == true &&
        !widget.state.admission.isLoading &&
        !widget.state.needsReconciliation) {
      widget.vm.refreshStatus();
    }
  }

  @override
  void dispose() {
    _statusTimer.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final vm = widget.vm;
    final status = widget.status;
    final busy = state.admission.isLoading || state.needsReconciliation;
    if (_scanning) {
      void closeScanner() => setState(() => _scanning = false);
      return PopScope<Object?>(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) closeScanner();
        },
        child: LiveEntryScanner(
          onClose: closeScanner,
          concertInfo: widget.concertInfo,
          status: status,
          onSearch: state.canSearchByName && !busy
              ? () {
                  if (!_scanning) return;
                  setState(() {
                    _scanning = false;
                    _searchFirst = true;
                  });
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && _searchFocus.context != null) {
                      _searchFocus.requestFocus();
                    }
                  });
                }
              : null,
          onScan: (token) {
            if (!_scanning || ModalRoute.of(context)?.isCurrent != true) return;
            closeScanner();
            vm.scan(token);
          },
        ),
      );
    }
    return Scaffold(
      appBar: _topBar(widget.close),
      body: SafeArea(
        child: ListView(
          controller: _scrollController,
          padding: const EdgeInsets.all(AppSpacing.x4),
          children: [
            if (_searchFirst && state.canSearchByName) ...[
              LiveEntryGuestSearch(
                state: state,
                vm: vm,
                busy: busy,
                focusNode: _searchFocus,
              ),
              const SizedBox(height: AppSpacing.x4),
            ],
            EntryStatusDisplay(
              totals: EntryTotals(
                confirmed: status.confirmedCount,
                entered: status.enteredCount,
              ),
            ),
            if (status.overLimit)
              AppNotice(
                message: '판매 한도 ${status.salesLimit}매를 초과했어요.',
                type: AppNoticeType.warning,
              ),
            const SizedBox(height: AppSpacing.x4),
            if (state.needsReconciliation) ...[
              const AppNotice(
                message: '입장 결과를 받지 못했어요. 현황을 다시 조회하고 해당 관객의 입장 여부를 확인해 주세요.',
                type: AppNoticeType.warning,
              ),
              AppButton(
                key: const ValueKey('live_entry_reconcile'),
                label: '입장 현황 다시 조회',
                onPressed: vm.reconcile,
              ),
            ] else if (state.admission.hasError)
              AppNotice(
                message: _commandError(state.admission.error),
                type: AppNoticeType.warning,
              )
            else if (state.admission.asData?.value case final receipt?) ...[
              _EntryReceipt(
                key: const ValueKey('live_entry_receipt'),
                receipt: receipt,
              ),
              const SizedBox(height: AppSpacing.x4),
            ],
            AppButton(
              key: const ValueKey('live_entry_scan'),
              label: state.admission.isLoading ? '입장 처리 중' : 'QR 스캔으로 1명 입장',
              icon: const AppIcon(AppIcons.qr),
              loading: state.admission.isLoading,
              onPressed: busy
                  ? null
                  : () {
                      FocusScope.of(context).unfocus();
                      vm.armScan();
                      setState(() {
                        _searchFirst = false;
                        _scanning = true;
                      });
                    },
            ),
            const SizedBox(height: AppSpacing.x3),
            if (!state.needsReconciliation)
              AppButton(
                key: const ValueKey('live_entry_refresh'),
                label: '현황 새로고침',
                variant: AppButtonVariant.weak,
                onPressed: busy ? null : vm.refreshStatus,
              ),
            if (!_searchFirst && state.canSearchByName) ...[
              const SizedBox(height: AppSpacing.x6),
              LiveEntryGuestSearch(state: state, vm: vm, busy: busy),
            ] else if (!state.canSearchByName) ...[
              const SizedBox(height: AppSpacing.x4),
              const AppNotice(
                message: '이 계정은 관객 명단을 검색할 권한이 없어요. 관객의 QR로 입장해 주세요.',
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EntryReceipt extends StatelessWidget {
  const _EntryReceipt({super.key, required this.receipt});

  final LiveEntryReceipt receipt;

  @override
  Widget build(BuildContext context) {
    final guest = receipt.guest;
    final entered = DateTime.tryParse(receipt.enteredAt)?.toLocal();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x3,
      children: [
        Text(
          '${guest.name}님 1명 입장을 처리했어요.',
          style: context.textStyles.title2Bold,
        ),
        QrListCard(
          rows: [
            ...liveEntryGuestRows(guest),
            (
              label: '입장 시각',
              value: entered == null
                  ? '확인 필요'
                  : TimeOfDay.fromDateTime(entered).format(context),
            ),
          ],
        ),
      ],
    );
  }
}

String _commandError(Object? error) => switch (error) {
  ApiException(code: 'ENTRY_001') => '등록되지 않은 QR이에요. 해당 공연의 입장권을 확인해 주세요.',
  ApiException(code: 'ENTRY_002' || 'BOOKING_006') =>
    '다른 공연의 입장권이에요. 신청한 공연을 확인해 주세요.',
  ApiException(code: 'ENTRY_003') => '입금 대기 중이거나 취소된 신청이에요. 신청 상태를 확인해 주세요.',
  ApiException(code: 'ENTRY_004') => '이미 입장한 QR이에요. 다른 입장권인지 확인해 주세요.',
  ApiException(code: 'ENTRY_005') => '이 신청의 관객은 모두 입장했어요.',
  ApiException(statusCode: 409) => '이미 입장했거나 남은 인원이 없어요. 최신 입장 현황을 확인해 주세요.',
  ApiException(statusCode: 400 || 404 || 422) =>
    '이 공연에서 입장할 수 없는 티켓이에요. 신청 정보를 확인해 주세요.',
  _ => '입장을 처리하지 못했어요. 신청 상태를 확인해 주세요.',
};
