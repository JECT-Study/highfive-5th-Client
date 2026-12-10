import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_list_row.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/live_ticket_page.dart';
import '../../models/ticket_sales_status.dart';
import '../../models/ticket_preview_concert.dart';
import '../view_models/live_ticket_sales_view_model.dart';
import 'concert_ticket_create_form.dart';

enum _Panel { menu, pause, close, recreate, form, owners }

/// 공연 세션 안에서 열린 티켓 페이지에 대해서만 판매와 입금 확인 담당자를 관리한다.
class LiveTicketSalesControls extends ConsumerStatefulWidget {
  const LiveTicketSalesControls({
    super.key,
    required this.concertId,
    required this.page,
    this.concertTitle,
    this.concertPlace,
    this.concert = const TicketPreviewConcert(),
    this.loadPreviewBands,
    this.performDate,
    this.startTime,
    this.onManagementChanged,
  });

  final int concertId;
  final LiveTicketPage page;
  final String? concertTitle;
  final String? concertPlace;
  final TicketPreviewConcert concert;
  final Future<List<TicketPreviewBand>> Function()? loadPreviewBands;
  final String? performDate;
  final String? startTime;
  final VoidCallback? onManagementChanged;

  @override
  ConsumerState<LiveTicketSalesControls> createState() =>
      _LiveTicketSalesControlsState();
}

class _LiveTicketSalesControlsState
    extends ConsumerState<LiveTicketSalesControls> {
  _Panel _panel = _Panel.menu;
  bool _sending = false;

  @override
  void didUpdateWidget(LiveTicketSalesControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.concertId != widget.concertId ||
        oldWidget.performDate != widget.performDate ||
        oldWidget.startTime != widget.startTime ||
        !identical(oldWidget.page, widget.page)) {
      _panel = _Panel.menu;
    }
  }

  // 재생성은 티켓의 이전 자동 마감 시각이 아닌 현재 공연 일정으로 판단한다.
  DateTime? get _concertStart =>
      widget.performDate == null || widget.startTime == null
      ? null
      : DateTime.tryParse('${widget.performDate}T${widget.startTime}+09:00');

  bool get _canRecreate => _concertStart?.isAfter(DateTime.now()) == true;

  void _open(_Panel panel) => setState(() {
    _panel = (panel == _Panel.recreate || panel == _Panel.form) && !_canRecreate
        ? _Panel.menu
        : panel;
  });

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
          _panel = _Panel.menu;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    final owner = page.accountOwner;
    final ownerName = owner?.nickname ?? '이름 미등록';
    final bands = owner?.bandNames.join(', ') ?? '';
    final ownerSummary = Text(
      owner == null
          ? '계좌 주인 미지정'
          : '계좌 주인 · $ownerName${bands.isEmpty ? '' : ' ($bands)'}',
      style: context.textStyles.body1SemiBold,
    );
    if (!page.canManage) return ownerSummary;
    final provider = liveTicketSalesProvider(widget.concertId);
    final state = ref.watch(provider);
    final busy = state.isLoading || _sending;
    final model = ref.read(provider.notifier);
    final concertStart = _concertStart;
    Widget button(
      String label,
      String id,
      VoidCallback action, {
      AppButtonVariant variant = AppButtonVariant.weak,
    }) => AppButton(
      key: ValueKey('liveTicketSales_$id'),
      label: label,
      onPressed: busy ? null : action,
      variant: variant,
    );
    final cancel = button('취소', 'cancel', () => _open(_Panel.menu));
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
        if (busy) const LoadingView(),
        ...switch (_panel) {
          _Panel.menu => [
            if (page.status == TicketSalesStatus.open)
              button('판매 일시중지', 'pause', () => _open(_Panel.pause))
            else if (page.status == TicketSalesStatus.paused)
              button(
                '판매 재개',
                'resume',
                () =>
                    _submit(() => model.change(page, TicketSalesAction.resume)),
              )
            else if (concertStart == null)
              const AppNotice(message: '공연 날짜와 시작 시간을 정하면 티켓을 다시 열 수 있어요.')
            else if (!_canRecreate)
              const AppNotice(message: '공연이 시작되어 새 티켓 신청 페이지를 만들 수 없어요.')
            else
              button('신청 페이지 다시 만들기', 'recreate', () => _open(_Panel.recreate)),
            if (page.status != TicketSalesStatus.closed)
              button('판매 마감', 'close', () => _open(_Panel.close)),
            ownerSummary,
            button(
              owner == null ? '계좌 주인 지정' : '계좌 주인 변경',
              'owners',
              () => _open(_Panel.owners),
            ),
          ],
          _Panel.pause || _Panel.close => [
            AppNotice(
              message: _panel == _Panel.pause
                  ? '판매를 잠시 멈출까요? 나중에 다시 열 수 있어요.'
                  : '판매를 마감할까요? 이 링크에서는 새 티켓 신청을 받을 수 없어요.',
            ),
            button(
              _panel == _Panel.pause ? '일시중지하기' : '마감하기',
              'confirm',
              () => _submit(
                () => model.change(
                  page,
                  _panel == _Panel.pause
                      ? TicketSalesAction.pause
                      : TicketSalesAction.close,
                ),
              ),
              variant: _panel == _Panel.pause
                  ? AppButtonVariant.fill
                  : AppButtonVariant.danger,
            ),
            cancel,
          ],
          _Panel.recreate => [
            AppNotice(
              type: AppNoticeType.warning,
              message:
                  '다시 만들면 기존 링크가 만료되고 기존 신청과 입금 내역은 새 페이지로 옮겨지지 않아요.'
                  '\n현재 신청 ${page.appliedCount}매 · 입금 확인 ${page.paidCount}매',
            ),
            button('새 티켓 정보 입력', 'confirm', () => _open(_Panel.form)),
            cancel,
          ],
          _Panel.form => [
            ConcertTicketCreateForm(
              submitting: busy,
              concertTitle: widget.concertTitle,
              concertPlace: widget.concertPlace,
              concert: widget.concert,
              loadPreviewBands: widget.loadPreviewBands,
              concertStart: concertStart,
              submitLabel: '새 링크로 다시 만들기',
              onSubmit: (draft) async {
                if (!mounted || _panel != _Panel.form) return;
                if (!_canRecreate) {
                  _open(_Panel.menu);
                  return;
                }
                await _submit(() => model.recreate(page, draft));
              },
            ),
            cancel,
          ],
          _Panel.owners => [
            _OwnerPicker(
              concertId: widget.concertId,
              busy: busy,
              onSelect: (id) => _submit(() => model.changeOwner(page, id)),
            ),
            cancel,
          ],
        },
      ],
    );
  }
}

class _OwnerPicker extends ConsumerStatefulWidget {
  const _OwnerPicker({
    required this.concertId,
    required this.busy,
    required this.onSelect,
  });

  final int concertId;
  final bool busy;
  final ValueChanged<int> onSelect;

  @override
  ConsumerState<_OwnerPicker> createState() => _OwnerPickerState();
}

class _OwnerPickerState extends ConsumerState<_OwnerPicker> {
  int? _selectedUserId;

  @override
  Widget build(BuildContext context) {
    final provider = liveOwnerCandidatesProvider(widget.concertId);
    return ref
        .watch(provider)
        .when(
          skipLoadingOnRefresh: false,
          loading: () => const LoadingView(),
          error: (_, _) => ErrorView(
            message: '계좌 주인으로 지정할 팀원을 불러오지 못했어요.',
            actionLabel: '다시 불러오기',
            actionKey: const ValueKey('liveTicketSales_reloadOwners'),
            onAction: () => ref.invalidate(provider),
          ),
          data: (candidates) {
            final selected = candidates.bands
                .expand((b) => b.members)
                .where(
                  (m) =>
                      m.id == _selectedUserId &&
                      m.id != candidates.currentOwnerUserId,
                )
                .firstOrNull;
            if (selected != null) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.x2,
                children: [
                  AppNotice(
                    message:
                        '${selected.nickname ?? '선택한 팀원'}에게 온라인 입금 확인 권한을 넘길까요?',
                  ),
                  AppButton(
                    key: const ValueKey('liveTicketSales_confirmOwner'),
                    label: '지정하기',
                    onPressed: widget.busy
                        ? null
                        : () => widget.onSelect(selected.id),
                  ),
                  AppButton(
                    label: '다른 팀원 선택',
                    variant: AppButtonVariant.weak,
                    onPressed: widget.busy
                        ? null
                        : () => setState(() => _selectedUserId = null),
                  ),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.x2,
              children: [
                if (candidates.bands.every((band) => band.members.isEmpty))
                  const AppNotice(message: '지정할 수 있는 참여 팀원이 없어요.'),
                for (final band in candidates.bands.where(
                  (b) => b.members.isNotEmpty,
                )) ...[
                  Text(band.name, style: context.textStyles.title2SemiBold),
                  for (final member in band.members)
                    AppListRow(
                      key: ValueKey(
                        'liveTicketSales_owner_${band.id}_${member.id}',
                      ),
                      title: [
                        member.nickname ?? '이름 미등록',
                        ...member.otherBandNames,
                      ].join(' · '),
                      trailing: member.id == candidates.currentOwnerUserId
                          ? Semantics(
                              label: '현재 계좌 주인',
                              child: AppIcon(
                                AppIcons.check,
                                color: context.colors.labelNormal,
                              ),
                            )
                          : null,
                      onTap:
                          widget.busy ||
                              member.id == candidates.currentOwnerUserId
                          ? null
                          : () => setState(() => _selectedUserId = member.id),
                    ),
                ],
              ],
            );
          },
        );
  }
}
