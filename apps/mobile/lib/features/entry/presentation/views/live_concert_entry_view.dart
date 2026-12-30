import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/live_entry.dart';
import '../view_models/live_entry_view_model.dart';
import '../widgets/live_entry_guest_search.dart';
import '../widgets/live_entry_scan_surface.dart';
import '../widgets/live_entry_scanner.dart';
import '../widgets/live_entry_sheet.dart';

class LiveConcertEntryView extends ConsumerWidget {
  const LiveConcertEntryView({
    super.key,
    required this.concertId,
    this.onClose,
    this.concertInfo,
  });

  final int concertId;
  final VoidCallback? onClose;
  final Widget? concertInfo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = liveEntryProvider(concertId);
    final state = ref.watch(provider);
    final vm = ref.read(provider.notifier);
    final close = onClose ?? () => Navigator.of(context).maybePop();
    // 홈과 티켓 탭 모두 서버가 이 공연의 입장 권한을 확인한 뒤에만 카메라를 연다.
    if (state.status.asData?.value case final status?) {
      return _EntryWorkspace(
        key: ValueKey(concertId),
        concertInfo: concertInfo,
        state: state,
        vm: vm,
        status: status,
        close: close,
      );
    }
    return Scaffold(
      appBar: AppTopBar(
        title: '현장 입장',
        leading: AppIconButton(
          icon: const AppIcon(AppIcons.close),
          tooltip: '닫기',
          onPressed: close,
        ),
      ),
      body: SafeArea(
        child: state.status.isLoading
            ? const LoadingView()
            : ListView(
                padding: const EdgeInsets.all(AppSpacing.x5),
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

class _EntryWorkspace extends StatefulWidget {
  const _EntryWorkspace({
    super.key,
    required this.state,
    required this.vm,
    required this.status,
    required this.close,
    required this.concertInfo,
  });

  final LiveEntryState state;
  final LiveEntryViewModel vm;
  final LiveEntryStatus status;
  final VoidCallback close;
  final Widget? concertInfo;

  @override
  State<_EntryWorkspace> createState() => _EntryWorkspaceState();
}

class _EntryWorkspaceState extends State<_EntryWorkspace>
    with WidgetsBindingObserver {
  bool _searching = false;
  int? _selectedId;
  int _scanSession = 0;
  late final Timer _statusTimer;
  Timer? _noticeTimer;
  LiveEntryReceipt? _notice;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _statusTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _refreshVisibleStatus(),
    );
  }

  @override
  void didUpdateWidget(_EntryWorkspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 명단 권한 거절과 현황 재조회가 한 프레임 안에 끝나도 검색을 닫는다.
    if (!widget.state.canSearchByName) {
      _searching = false;
      _selectedId = null;
      _notice = null;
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
    _noticeTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _returnToScanner() {
    FocusScope.of(context).unfocus();
    widget.vm.search('');
    setState(() {
      _searching = false;
      _selectedId = null;
      _notice = null;
    });
  }

  void _dismissSheet() {
    final state = widget.state;
    if (state.admission.isLoading || state.needsReconciliation) return;
    if (_selectedId != null) {
      setState(() => _selectedId = null);
      return;
    }
    final receipt = state.admission.asData?.value;
    widget.vm.dismissResult();
    if (receipt != null) {
      _noticeTimer?.cancel();
      setState(() => _notice = receipt);
      _noticeTimer = Timer(const Duration(seconds: 3), () {
        setState(() => _notice = null);
      });
    }
  }

  Widget _scanner(bool paused) {
    if (paused) {
      // 결과 확인 중에는 카메라 자체를 제거해 같은 QR이 다시 검출되지 않게 한다.
      return LiveEntryScanSurface(
        camera: const SizedBox.expand(),
        concertInfo: widget.concertInfo,
        status: widget.status,
        invalid: false,
        onClose: widget.close,
        onSearch: null,
        paused: true,
      );
    }
    final receipt = _notice;
    final session = _scanSession;
    bool current() =>
        mounted &&
        session == _scanSession &&
        ModalRoute.of(context)?.isCurrent == true;
    return LiveEntryScanner(
      onClose: widget.close,
      concertInfo: widget.concertInfo,
      status: widget.status,
      notice: receipt == null
          ? null
          : LiveEntrySuccessNotice(receipt: receipt, searching: false),
      onSearch: widget.state.canSearchByName
          ? () {
              if (!current()) return;
              setState(() {
                _scanSession++;
                _searching = true;
                _notice = null;
              });
            }
          : null,
      onScan: (token) {
        if (!current()) return;
        _scanSession++;
        _notice = null;
        widget.vm.scan(token);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final selected = state.results.asData?.value
        .where((guest) => guest.bookingId == _selectedId)
        .firstOrNull;
    final busy = state.admission.isLoading || state.needsReconciliation;
    final hasSheet =
        busy ||
        state.awaitingNextScan ||
        selected != null ||
        state.admission.hasError ||
        state.admission.asData?.value != null;
    final workspace = PopScope<Object?>(
      canPop: !busy && !_searching,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (hasSheet) {
          _dismissSheet();
        } else if (_searching) {
          _returnToScanner();
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          ExcludeFocus(
            excluding: hasSheet,
            child: _searching
                ? LiveEntryGuestSearch(
                    state: state,
                    vm: widget.vm,
                    busy: hasSheet,
                    onBack: _returnToScanner,
                    onSelect: (guest) {
                      setState(() {
                        _notice = null;
                        _selectedId = guest.bookingId;
                      });
                    },
                  )
                : _scanner(hasSheet),
          ),
          if (_notice case final receipt? when _searching && !hasSheet)
            SafeArea(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.x5),
                  child: LiveEntrySuccessNotice(
                    receipt: receipt,
                    searching: true,
                  ),
                ),
              ),
            ),
          if (hasSheet) ...[
            ModalBarrier(
              color: context.colors.materialDimmer,
              dismissible: _searching && !busy,
              onDismiss: _searching && !busy ? _dismissSheet : null,
            ),
            LiveEntrySheet(
              state: state,
              selected: selected,
              searching: _searching,
              onDismiss: _dismissSheet,
              onConfirm: (paymentCheckedFor) {
                if (selected == null || _selectedId != selected.bookingId) {
                  return;
                }
                setState(() => _selectedId = null);
                widget.vm.enterBooking(
                  selected.bookingId,
                  paymentCheckedFor: paymentCheckedFor,
                );
              },
              onReconcile: widget.vm.reconcile,
              onClose: widget.close,
            ),
          ],
        ],
      ),
    );
    // 스캔 중과 결과 확인 중에 같은 어두운 바탕을 유지한다.
    return _searching
        ? workspace
        : Theme(data: AppTheme.concertDark, child: workspace);
  }
}
