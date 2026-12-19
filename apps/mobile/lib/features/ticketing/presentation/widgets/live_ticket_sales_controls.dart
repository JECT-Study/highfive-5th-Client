import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/live_ticket_page.dart';
import '../../models/ticket_sales_status.dart';
import '../view_models/live_ticket_sales_view_model.dart';
import 'live_account_owner_row.dart';
import 'ticket_sales_card.dart';
import 'ticket_sales_menu.dart';

/// 공연 세션 안에서 열린 티켓 페이지에 대해서만 판매와 입금 확인 담당자를 관리한다.
class LiveTicketSalesControls extends ConsumerStatefulWidget {
  const LiveTicketSalesControls({
    super.key,
    required this.concertId,
    required this.page,
    required this.applicationUri,
    required this.onRecreate,
    this.recreateBlocker,
    this.showOwner = true,
    this.showCard = true,
    this.performDate,
    this.startTime,
    this.onManagementChanged,
  });

  final int concertId;
  final LiveTicketPage page;
  final Uri? applicationUri;

  final Future<void> Function(DateTime start) onRecreate;
  final Widget? recreateBlocker;
  final bool showOwner;
  final bool showCard;
  final String? performDate;
  final String? startTime;
  final VoidCallback? onManagementChanged;

  @override
  ConsumerState<LiveTicketSalesControls> createState() =>
      _LiveTicketSalesControlsState();
}

class _LiveTicketSalesControlsState
    extends ConsumerState<LiveTicketSalesControls> {
  bool _sending = false;
  bool _choosing = false;

  // 재생성은 티켓의 이전 자동 마감 시각이 아닌 현재 공연 일정으로 판단한다.
  DateTime? get _concertStart =>
      widget.performDate == null || widget.startTime == null
      ? null
      : DateTime.tryParse('${widget.performDate}T${widget.startTime}+09:00');

  bool get _canRecreate =>
      widget.recreateBlocker == null &&
      _concertStart?.isAfter(DateTime.now()) == true;

  bool _stillCurrent(LiveTicketPage page) =>
      mounted &&
      identical(page, widget.page) &&
      page.canManage &&
      ModalRoute.isCurrentOf(context) != false &&
      TickerMode.valuesOf(context).enabled;

  Future<void> _manage() async {
    if (_choosing || _sending) return;
    final page = widget.page;
    _choosing = true;
    try {
      final action = await showTicketSalesMenu(context, page);
      if (action == null || !_stillCurrent(page)) return;
      if (action != TicketSalesAction.resume) {
        if (!mounted ||
            !await confirmSalesChange(context, action) ||
            !_stillCurrent(page)) {
          return;
        }
      }
      await _submit(
        () => ref
            .read(liveTicketSalesProvider(widget.concertId).notifier)
            .change(page, action),
      );
    } finally {
      _choosing = false;
    }
  }

  Future<void> _recreate() async {
    if (_choosing || _sending || !_canRecreate) return;
    final page = widget.page;
    _choosing = true;
    try {
      if (await confirmRecreate(context, page) &&
          _stillCurrent(page) &&
          _canRecreate) {
        await widget.onRecreate(_concertStart!);
      }
    } finally {
      _choosing = false;
    }
  }

  Future<void> _submit(Future<bool> Function() command) async {
    final scope = liveTicketSalesProvider(widget.concertId);
    if (!widget.page.canManage || _sending || ref.read(scope).isLoading) return;
    setState(() => _sending = true);
    final changed = widget.onManagementChanged;
    try {
      changed?.call();
      await command();
    } finally {
      changed?.call();
      if (mounted) {
        setState(() {
          _sending = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    final provider = liveTicketSalesProvider(widget.concertId);
    final state = page.canManage
        ? ref.watch(provider)
        : const AsyncData<void>(null);
    final busy = state.isLoading || _sending;
    final concertStart = _concertStart;
    final hasFutureStart = concertStart?.isAfter(DateTime.now()) == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x3,
      children: [
        if (state.hasError)
          AppNotice(
            type: AppNoticeType.warning,
            message: switch (state.error) {
              ApiException(code: 'AUTH_005') => '티켓을 관리할 권한이 없어요.',
              ApiException(code: 'TICKET_008') => '참여 팀원을 다시 선택해 주세요.',
              ApiException(code: 'TICKET_007') =>
                '판매 상태가 달라졌어요. 현재 상태를 확인해 주세요.',
              ApiException(code: 'TICKET_002' || 'TICKET_003') =>
                '공연 날짜와 시작 시간을 확인해 주세요. 시작한 공연은 티켓을 열 수 없어요.',
              ApiException(
                code: 'TICKET_004' || 'TICKET_005' || 'TICKET_006',
              ) =>
                '문의처와 취소 마감 시간을 확인해 주세요.',
              _ => '변경 결과를 확인하지 못했어요. 현재 판매 상태와 계좌 주인을 확인해 주세요.',
            },
          ),
        if (busy && !widget.showCard) const LoadingView(),
        if (widget.showCard)
          TicketSalesCard(
            page: page,
            uri: widget.applicationUri,
            busy: busy,
            onManage: page.canManage && page.status != TicketSalesStatus.closed
                ? _manage
                : null,
            onRecreate:
                page.canManage &&
                    hasFutureStart &&
                    widget.recreateBlocker == null
                ? _recreate
                : null,
          ),
        if (widget.showOwner)
          LiveAccountOwnerRow(
            concertId: widget.concertId,
            page: page,
            busy: busy,
            onManagementChanged: widget.onManagementChanged,
          ),
        if (widget.showCard &&
            page.canManage &&
            page.status == TicketSalesStatus.closed) ...[
          if (!hasFutureStart)
            AppNotice(
              message: concertStart == null
                  ? '공연 날짜와 시작 시간을 정하면 티켓을 다시 열 수 있어요.'
                  : '공연이 시작되어 새 티켓 신청 페이지를 만들 수 없어요.',
            )
          else
            ?widget.recreateBlocker,
        ],
      ],
    );
  }
}
