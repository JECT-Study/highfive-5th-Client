import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/empty_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/live_ticket_page.dart';
import '../../models/ticket_preview_concert.dart';
import '../providers/live_ticket_page_providers.dart';
import '../view_models/live_booking_view_model.dart';
import '../view_models/live_ticket_page_view_model.dart';
import '../view_models/live_ticket_sales_view_model.dart';
import '../widgets/concert_ticket_create_form.dart';
import '../widgets/live_booking_summary_card.dart';
import '../widgets/live_ticket_sales_controls.dart';
import '../widgets/ticket_application_link.dart';
import '../widgets/ticket_price_format.dart';
import 'live_booking_management.dart';

const _alreadyStarted = '이미 시작한 공연은 티켓을 열 수 없어요.';

/// 공연에 참여하는 팀이 조회하고, 페이지가 없으면 주최 대표자가 등록한다.
class ConcertTicketTab extends ConsumerStatefulWidget {
  const ConcertTicketTab({
    super.key,
    required this.concertId,
    required this.isHostLeader,
    required this.applicationUriFor,
    this.overview = false,
    this.onCreated,
    this.concertTitle,
    this.concertPlace,
    this.concert = const TicketPreviewConcert(),
    this.loadPreviewBands,
    this.performDate,
    this.startTime,
    this.onOpenEntry,
    this.endedEntrySummary,
  });

  final int concertId;
  final bool isHostLeader;
  final Uri? Function(String slug) applicationUriFor;
  final bool overview;
  final VoidCallback? onCreated;
  final String? concertTitle;
  final String? concertPlace;
  final TicketPreviewConcert concert;
  final Future<List<TicketPreviewBand>> Function()? loadPreviewBands;
  final String? performDate;
  final String? startTime;
  final Future<void> Function()? onOpenEntry;

  /// 조립 계층이 서버에서 종료된 공연에만 입장 인원 위젯을 전달한다.
  final Widget? endedEntrySummary;

  @override
  ConsumerState<ConcertTicketTab> createState() => _ConcertTicketTabState();
}

class _ConcertTicketTabState extends ConsumerState<ConcertTicketTab> {
  LiveTicketPage? _created;

  @override
  Widget build(BuildContext context) {
    final concertId = widget.concertId;
    final isHostLeader = widget.isHostLeader;
    final performDate = widget.performDate;
    final startTime = widget.startTime;
    final repository = ref.watch(liveTicketPageRepositoryProvider);
    final provider = liveTicketPageProvider(concertId);
    final page = ref.watch(provider);
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.x5),
      child: page.when(
        // 판매·입금 후 같은 페이지를 다시 읽는 동안 명단의 스크롤을 유지한다.
        skipLoadingOnRefresh: page.asData?.value != null,
        loading: () =>
            const LoadingView(key: ValueKey('concertTicket_loading')),
        error: (error, _) => switch (error) {
          ApiException(statusCode: 403, code: 'AUTH_005') => const AppNotice(
            message: '공연에 참여한 팀만 티켓 정보를 볼 수 있어요.',
          ),
          ApiException(code: 'CONCERT_001') => const AppNotice(
            message: '공연을 찾을 수 없어요.',
          ),
          _ => ErrorView(
            message: '티켓 정보를 불러오지 못했어요. 다시 시도해 주세요.',
            actionLabel: '다시 시도',
            actionKey: const ValueKey('concertTicket_retry'),
            onAction: () => ref.invalidate(provider),
          ),
        },
        data: (page) {
          if (widget.endedEntrySummary case final entry?) {
            if (page == null) {
              return const EmptyView.inline(
                message: '이 공연에는 조회할 티켓 신청 페이지가 없어요.',
              );
            }
            return Column(
              key: const ValueKey('concertTicket_ended'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.x4,
              children: [
                Text('공연 종료 집계', style: context.textStyles.title1Bold),
                Text(
                  '신청 ${page.appliedCount}장 (취소 제외) · 입금 확인 ${page.paidCount}장',
                  style: context.textStyles.body1Regular,
                ),
                entry,
                LiveBookingSummaryCard(concertId: concertId),
              ],
            );
          }
          if (page != null) {
            void refreshBookings() {
              if (!context.mounted ||
                  !identical(
                    repository,
                    ref.read(liveTicketPageRepositoryProvider),
                  )) {
                return;
              }
              ref.invalidate(liveBookingProvider(concertId));
              ref.invalidate(liveBookingSummaryProvider(concertId));
            }

            final uri = widget.applicationUriFor(page.slug);
            Widget controls({required bool roster, Widget? footer}) =>
                LiveTicketSalesControls(
                  footer: footer,
                  concertId: concertId,
                  page: page,
                  applicationUri: uri,
                  showCard: !roster,
                  showOwner: !widget.overview,
                  concertTitle: widget.concertTitle,
                  concertPlace: widget.concertPlace,
                  concert: widget.concert,
                  loadPreviewBands: widget.loadPreviewBands,
                  performDate: performDate,
                  startTime: startTime,
                  onManagementChanged: refreshBookings,
                );

            if (widget.overview) return controls(roster: false);
            if (identical(page, _created) && uri != null) {
              void dismiss() => setState(() => _created = null);
              return PopScope(
                canPop: false,
                onPopInvokedWithResult: (popped, _) {
                  if (!popped) dismiss();
                },
                child: TicketApplicationLinkPanel(
                  key: ObjectKey(page),
                  uri: uri,
                  page: page,
                  concertTitle: page.concertTitle ?? widget.concertTitle,
                  created: true,
                  onClose: dismiss,
                ),
              );
            }

            return _PublishedTicket(
              key: ValueKey((
                concertId,
                repository,
                page.ticketPageId,
                page.slug,
                page.accountOwner?.userId,
                page.canManage,
              )),
              page: page,
              concertId: concertId,
              concertTitle: widget.concertTitle,
              uri: uri,
              controls: controls,
              onOpenEntry: widget.onOpenEntry == null
                  ? null
                  : () async {
                      await widget.onOpenEntry!();
                      if (!mounted ||
                          !identical(
                            repository,
                            ref.read(liveTicketPageRepositoryProvider),
                          )) {
                        return;
                      }
                      refreshBookings();
                      ref.invalidate(provider);
                    },
            );
          }
          if (widget.overview) return const SizedBox.shrink();
          if (!isHostLeader) {
            return const EmptyView.inline(
              message: '아직 티켓 신청 페이지가 없어요. 주최 밴드 대표자가 개설할 수 있어요.',
            );
          }
          final start = performDate == null || startTime == null
              ? null
              : DateTime.tryParse('${performDate}T$startTime+09:00');
          if (start == null) {
            return const AppNotice(
              message: '공연 기본 정보에서 날짜와 시작 시간을 정하면 티켓을 열 수 있어요.',
            );
          }
          if (!start.isAfter(DateTime.now())) {
            return const AppNotice(message: _alreadyStarted);
          }
          return _CreateTicket(
            key: ValueKey((concertId, repository, start)),
            concertStart: start,
            concertTitle: widget.concertTitle,
            concertPlace: widget.concertPlace,
            concert: widget.concert,
            loadPreviewBands: widget.loadPreviewBands,
            onSubmit: (draft) async {
              final created = await ref
                  .read(provider.notifier)
                  .create(draft, isHostLeader: isHostLeader);
              if (mounted &&
                  created &&
                  concertId == widget.concertId &&
                  identical(
                    repository,
                    ref.read(liveTicketPageRepositoryProvider),
                  )) {
                final latest = ref.read(provider).asData?.value;
                if (latest != null) {
                  setState(() => _created = latest);
                  widget.onCreated?.call();
                }
              }
              return created;
            },
          );
        },
      ),
    );
  }
}

class _CreateTicket extends StatefulWidget {
  const _CreateTicket({
    super.key,
    required this.concertStart,
    required this.concertTitle,
    required this.concertPlace,
    required this.concert,
    required this.loadPreviewBands,
    required this.onSubmit,
  });

  final DateTime concertStart;
  final String? concertTitle;
  final String? concertPlace;
  final TicketPreviewConcert concert;
  final Future<List<TicketPreviewBand>> Function()? loadPreviewBands;
  final Future<bool> Function(LiveTicketPageDraft) onSubmit;

  @override
  State<_CreateTicket> createState() => _CreateTicketState();
}

class _CreateTicketState extends State<_CreateTicket> {
  bool _editing = false;
  bool _saving = false;
  bool _forbidden = false;
  String? _error;

  // 탭을 연 채 공연 시작 시각을 지나면 버튼을 눌렀을 때도 다시 확인한다.
  bool _canContinue() {
    if (!mounted || _saving || _forbidden) return false;
    if (widget.concertStart.isAfter(DateTime.now())) return true;
    setState(() {
      _forbidden = true;
      _error = _alreadyStarted;
    });
    return false;
  }

  Future<void> _submit(LiveTicketPageDraft draft) async {
    if (!_canContinue()) return;
    setState(() {
      _error = null;
      _saving = true;
    });
    try {
      await widget.onSubmit(draft);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _forbidden =
            error is ApiException &&
            (error.code == 'AUTH_005' || error.code == 'TICKET_003');
        _error = switch (error) {
          ApiException(code: 'AUTH_005') => '주최 밴드 대표자만 티켓을 열 수 있어요.',
          ApiException(code: 'CONCERT_001') => '공연을 찾을 수 없어요.',
          ApiException(code: 'TICKET_002') =>
            '공연 기본 정보에서 날짜와 시작 시간을 먼저 정해 주세요.',
          ApiException(code: 'TICKET_003') => _alreadyStarted,
          ApiException(code: 'TICKET_004') => '문의 전화번호 또는 링크를 입력해 주세요.',
          ApiException(code: 'TICKET_005' || 'TICKET_006') =>
            '취소 마감은 지금부터 공연 시작 사이로 선택해 주세요.',
          ApiException(code: 'COMMON_004') ||
          FormatException() => '입력한 티켓 정보를 다시 확인해 주세요.',
          _ => '티켓을 열지 못했어요. 잠시 후 다시 시도해 주세요.',
        };
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.x4,
    children: [
      if (!_forbidden)
        if (_editing) ...[
          ConcertTicketCreateForm(
            concertStart: widget.concertStart,
            concertTitle: widget.concertTitle,
            concertPlace: widget.concertPlace,
            concert: widget.concert,
            loadPreviewBands: widget.loadPreviewBands,
            submitting: _saving,
            onSubmit: _submit,
          ),
        ] else ...[
          const SizedBox(height: AppSpacing.x8 + AppSpacing.x5),
          Center(
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: context.colors.fillStrong,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: AppIcon(
                  AppIcons.noTicket,
                  color: context.colors.labelAssistive,
                ),
              ),
            ),
          ),
          Column(
            spacing: AppSpacing.x2,
            children: [
              Text(
                '아직 티켓을 열지 않았어요',
                textAlign: TextAlign.center,
                style: context.textStyles.title1Bold,
              ),
              Text(
                '가격과 계좌를 입력하면 관객용 신청 페이지와\n공유 링크가 생겨요. 날짜와 시작 시간이 필요해요.',
                textAlign: TextAlign.center,
                style: context.textStyles.body1Regular.copyWith(
                  color: context.colors.labelNeutral,
                ),
              ),
            ],
          ),
          AppButton(
            key: const ValueKey('concertTicket_start'),
            label: '티켓 신청 링크 만들기',
            onPressed: () {
              if (_canContinue()) setState(() => _editing = true);
            },
          ),
        ],
      if (_error case final message?)
        Semantics(
          liveRegion: true,
          child: AppNotice(
            key: const ValueKey('concertTicket_createError'),
            message: message,
            type: AppNoticeType.warning,
          ),
        ),
      if (_editing && !_forbidden)
        AppButton(
          label: '작성 취소',
          variant: AppButtonVariant.weak,
          onPressed: _saving
              ? null
              : () => setState(() {
                  _editing = false;
                  _error = null;
                }),
        ),
    ],
  );
}

/// 명단을 열기 전에는 전체 집계만 요청한다. 명단을 닫으면 연락처와 검색어도 폐기한다.
class _PublishedTicket extends ConsumerStatefulWidget {
  const _PublishedTicket({
    super.key,
    required this.page,
    required this.concertId,
    required this.concertTitle,
    required this.uri,
    required this.controls,
    required this.onOpenEntry,
  });

  final LiveTicketPage page;
  final int concertId;
  final String? concertTitle;
  final Uri? uri;
  final Widget Function({required bool roster, Widget? footer}) controls;
  final Future<void> Function()? onOpenEntry;

  @override
  ConsumerState<_PublishedTicket> createState() => _PublishedTicketState();
}

class _PublishedTicketState extends ConsumerState<_PublishedTicket> {
  bool _roster = false;
  bool _qrOpen = false;

  void _showRoster(bool show) {
    setState(() => _roster = show);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Scrollable.ensureVisible(
          context,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        );
      }
    });
  }

  Future<void> _showQr(Uri uri) async {
    if (_qrOpen) return;
    _qrOpen = true;
    final original = widget.page;
    final provider = liveTicketPageProvider(widget.concertId);
    final title = widget.concertTitle;
    try {
      await showAppBottomSheet<void>(
        context,
        scrollable: true,
        builder: (sheet) => Consumer(
          builder: (context, ref, _) {
            final state = ref.watch(provider);
            final page = state.asData?.value;
            if (state.isLoading) return const LoadingView();
            // 재개설·세션 전환 뒤에는 이전 주소를 다시 내보낼 수 없다.
            if (!mounted ||
                page == null ||
                page.ticketPageId != original.ticketPageId ||
                page.slug != original.slug) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (sheet.mounted && ModalRoute.isCurrentOf(sheet) == true) {
                  Navigator.pop(sheet);
                }
              });
              return const SizedBox.shrink();
            }
            return TicketApplicationLinkPanel(
              key: ValueKey(uri),
              uri: uri,
              page: page,
              concertTitle: page.concertTitle ?? title,
              onClose: () {
                if (ModalRoute.isCurrentOf(sheet) == true) Navigator.pop(sheet);
              },
            );
          },
        ),
      );
    } finally {
      _qrOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    final uri = widget.uri;
    final changing =
        page.canManage &&
        ref.watch(liveTicketSalesProvider(widget.concertId)).isLoading;
    final summary = LiveBookingSummaryCard(
      concertId: widget.concertId,
      compact: _roster,
    );
    final toggle = AppButton(
      key: const ValueKey('live_booking_toggle'),
      label: _roster ? '명단 닫기' : '관객 명단 보기',
      size: _roster ? AppButtonSize.small : AppButtonSize.medium,
      variant: AppButtonVariant.weak,
      onPressed: changing ? null : () => _showRoster(!_roster),
    );
    final text = context.textStyles;
    return PopScope(
      canPop: !_roster,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && _roster) _showRoster(false);
      },
      child: _roster && !changing
          ? LiveBookingManagement(
              concertId: widget.concertId,
              closeAction: toggle,
              header: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [widget.controls(roster: true), summary],
              ),
            )
          : widget.controls(
              roster: false,
              footer: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.x3,
                children: [
                  Row(
                    spacing: AppSpacing.x2,
                    children: [
                      Expanded(child: toggle),
                      if (widget.onOpenEntry case final open?)
                        Expanded(
                          child: AppButton(
                            key: const ValueKey('concertTicket_openEntry'),
                            label: '현장 입장 시작',
                            variant: AppButtonVariant.weak,
                            size: AppButtonSize.medium,
                            onPressed: changing ? null : open,
                          ),
                        ),
                    ],
                  ),
                  if (uri != null)
                    AppButton(
                      key: const ValueKey('concertTicket_qr'),
                      label: '신청 QR 보기 · 링크 복사',
                      icon: const AppIcon(AppIcons.qr),
                      variant: AppButtonVariant.weak,
                      size: AppButtonSize.medium,
                      onPressed: changing ? null : () => _showQr(uri),
                    ),
                  summary,
                  Divider(color: context.colors.lineNeutral),
                  Text('티켓 정보', style: text.title2SemiBold),
                  Text(
                    '${formatTicketPrice(page.price)} · 판매 한도 ${page.salesLimit}매',
                    style: text.body1Medium,
                  ),
                  Text(
                    '취소 마감 ${ticketClosingTime(page.cancelDeadline)} (한국 시간)',
                    style: text.body1Regular,
                  ),
                  if (page.intro case final intro? when intro.isNotEmpty) ...[
                    Text('공연 소개', style: text.body1SemiBold),
                    Text(intro, style: text.body1Regular),
                  ],
                  if (page.notice case final notice?
                      when notice.isNotEmpty) ...[
                    Text('유의 사항', style: text.body1SemiBold),
                    Text(notice, style: text.body1Regular),
                  ],
                ],
              ),
            ),
    );
  }
}
