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
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/empty_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/live_ticket_page.dart';
import '../../models/ticket_preview_concert.dart';
import '../providers/live_ticket_page_providers.dart';
import '../view_models/live_booking_view_model.dart';
import '../view_models/live_ticket_page_view_model.dart';
import '../view_models/live_ticket_sales_view_model.dart';
import '../widgets/live_booking_summary_card.dart';
import '../widgets/live_ticket_sales_controls.dart';
import '../widgets/ticket_application_link.dart';
import '../widgets/ticket_price_format.dart';
import 'live_booking_management.dart';
import 'ticket_editor_view.dart';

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
    required this.venueMap,
    this.onEditConcert,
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
  final Widget? venueMap;
  final VoidCallback? onEditConcert;
  final String? performDate;
  final String? startTime;
  final Future<void> Function()? onOpenEntry;

  /// 조립 계층이 서버에서 종료된 공연에만 입장 인원 위젯을 전달한다.
  final Widget? endedEntrySummary;

  @override
  ConsumerState<ConcertTicketTab> createState() => _ConcertTicketTabState();
}

class _ConcertTicketTabState extends ConsumerState<ConcertTicketTab> {
  MaterialPageRoute<void>? _editor;
  String? _blocked;

  // 상세 재조회로 지도 위젯이 다시 만들어져도 같은 공연장이면 초안을 유지한다.
  bool _sameVenue(ConcertTicketTab other) =>
      other.concertPlace == widget.concertPlace &&
      other.concert.address == widget.concert.address &&
      other.concert.coordinates == widget.concert.coordinates &&
      (other.venueMap == null) == (widget.venueMap == null);

  bool get _hasVenue =>
      widget.concert.coordinates != null &&
      (widget.concertPlace?.trim().isNotEmpty ?? false);

  Widget? get _venueNotice {
    if (!_hasVenue) {
      return Column(
        key: const ValueKey('concertTicket_missingVenue'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.x3,
        children: [
          const AppNotice(
            message: '공연 기본 정보에서 공연장을 검색하고 위치를 확정하면 티켓을 열 수 있어요.',
          ),
          if (widget.onEditConcert case final edit?)
            AppButton(
              key: const ValueKey('concertTicket_editVenue'),
              label: '공연 정보 수정',
              variant: AppButtonVariant.weak,
              onPressed: edit,
            ),
        ],
      );
    }
    if (widget.venueMap == null) {
      return const AppNotice(
        key: ValueKey('concertTicket_mapUnavailable'),
        message: '이 앱에서 지도를 사용할 수 없어 티켓을 열 수 없어요. 고객 지원에 문의해 주세요.',
      );
    }
    return null;
  }

  @override
  void didUpdateWidget(ConcertTicketTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.concertId != widget.concertId ||
        oldWidget.performDate != widget.performDate ||
        oldWidget.startTime != widget.startTime ||
        !_sameVenue(oldWidget) ||
        oldWidget.isHostLeader != widget.isHostLeader ||
        widget.endedEntrySummary != null ||
        oldWidget.overview != widget.overview) {
      _blocked = null;
      discardTicketEditor(_editor);
    }
  }

  @override
  void dispose() {
    discardTicketEditor(_editor);
    super.dispose();
  }

  Future<void> _edit(DateTime start, {LiveTicketPage? original}) async {
    final map = widget.venueMap;
    if (map == null ||
        !_hasVenue ||
        _editor != null ||
        _blocked != null ||
        !(original?.canManage ?? widget.isHostLeader)) {
      return;
    }
    if (!start.isAfter(DateTime.now())) {
      setState(() => _blocked = _alreadyStarted);
      return;
    }
    final concert = widget;
    final repository = ref.read(liveTicketPageRepositoryProvider);
    bool active() =>
        mounted &&
        (original?.canManage ?? widget.isHostLeader) &&
        concert.concertId == widget.concertId &&
        concert.performDate == widget.performDate &&
        concert.startTime == widget.startTime &&
        _sameVenue(concert) &&
        identical(repository, ref.read(liveTicketPageRepositoryProvider));
    final route = MaterialPageRoute<void>(
      builder: (_) => TicketEditorView(
        concertId: concert.concertId,
        original: original,
        concertStart: start,
        concertTitle: concert.concertTitle,
        concertPlace: concert.concertPlace,
        concert: concert.concert,
        venueMap: map,
        loadPreviewBands: concert.loadPreviewBands,
        applicationUriFor: concert.applicationUriFor,
        onForbidden: (message) {
          if (active()) setState(() => _blocked = message);
        },
        onSubmit: (draft) async {
          if (!active()) return false;
          final provider = liveTicketPageProvider(concert.concertId);
          final created = original == null
              ? await ref
                    .read(provider.notifier)
                    .create(draft, isHostLeader: widget.isHostLeader)
              : await ref
                    .read(liveTicketSalesProvider(concert.concertId).notifier)
                    .recreate(original, draft);
          if (!created || !active()) return false;
          if (ref.read(provider).asData?.value != null) {
            widget.onCreated?.call();
          }
          return true;
        },
      ),
    );
    _editor = route;
    try {
      await Navigator.of(context).push(route);
    } finally {
      _editor = null;
    }
  }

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
      padding: EdgeInsets.fromLTRB(
        AppSpacing.x5,
        widget.overview ? AppSpacing.x5 : AppSpacing.x2_5,
        AppSpacing.x5,
        widget.overview ? AppSpacing.x3 : AppSpacing.x5,
      ),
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
            final controls = LiveTicketSalesControls(
              concertId: concertId,
              page: page,
              applicationUri: uri,
              onRecreate: (start) => _edit(start, original: page),
              recreateBlocker: _venueNotice,
              showCard: widget.overview,
              showOwner: !widget.overview,
              performDate: performDate,
              startTime: startTime,
              onManagementChanged: refreshBookings,
            );
            if (widget.overview) return controls;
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
          if (_blocked case final message?) {
            return AppNotice(
              key: const ValueKey('concertTicket_createError'),
              message: message,
              type: AppNoticeType.warning,
            );
          }
          return _venueNotice ?? _CreateTicket(onStart: () => _edit(start));
        },
      ),
    );
  }
}

class _CreateTicket extends StatelessWidget {
  const _CreateTicket({required this.onStart});
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.x7_5,
    children: [
      const SizedBox(height: AppSpacing.x8 + AppSpacing.x2_5),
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
            style: context.textStyles.title2Bold,
          ),
          Text(
            '가격과 계좌를 입력하면 관객용 신청페이지와\n공유 링크가 생겨요. 장소/날짜가 확정돼야 열 수 있어요.',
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
        onPressed: onStart,
      ),
    ],
  );
}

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
  final Widget controls;
  final Future<void> Function()? onOpenEntry;

  @override
  ConsumerState<_PublishedTicket> createState() => _PublishedTicketState();
}

class _PublishedTicketState extends ConsumerState<_PublishedTicket> {
  bool _sheetOpen = false;

  // 명단의 조회 상태와 관계없이 현장 입장과 신청 QR에 접근할 수 있다.
  Future<void> _showTools() async {
    if (_sheetOpen) return;
    _sheetOpen = true;
    final original = widget.page;
    final concertId = widget.concertId;
    final uri = widget.uri;
    try {
      final action = await showAppBottomSheet<_TicketTool>(
        context,
        scrollable: true,
        builder: (sheet) => Consumer(
          builder: (_, ref, _) {
            final current = ref.watch(liveTicketPageProvider(concertId));
            if (current.isLoading) return const LoadingView();
            if (!mounted || !identical(current.asData?.value, original)) {
              _dismissStaleSheet(sheet);
              return const SizedBox.shrink();
            }
            final text = sheet.textStyles;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.x3,
              children: [
                if (widget.onOpenEntry != null)
                  AppButton(
                    key: const ValueKey('concertTicket_openEntry'),
                    label: '현장 입장 시작',
                    onPressed: () => Navigator.pop(sheet, _TicketTool.entry),
                  ),
                if (uri != null)
                  AppButton(
                    key: const ValueKey('concertTicket_qr'),
                    label: '신청 QR 보기 · 링크 복사',
                    icon: const AppIcon(AppIcons.qr),
                    variant: AppButtonVariant.weak,
                    onPressed: () => Navigator.pop(sheet, _TicketTool.qr),
                  ),
                Text('티켓 정보', style: text.title2SemiBold),
                Text(
                  '${formatTicketPrice(original.price)} · 판매 한도 ${original.salesLimit}매',
                  style: text.body1Medium,
                ),
                Text(
                  '취소 마감 ${ticketClosingTime(original.cancelDeadline)} (한국 시간)',
                  style: text.body1Regular,
                ),
                if (original.intro case final intro? when intro.isNotEmpty) ...[
                  Text('공연 소개', style: text.body1SemiBold),
                  Text(intro, style: text.body1Regular),
                ],
                if (original.notice case final notice?
                    when notice.isNotEmpty) ...[
                  Text('유의 사항', style: text.body1SemiBold),
                  Text(notice, style: text.body1Regular),
                ],
                LiveBookingSummaryCard(concertId: widget.concertId),
              ],
            );
          },
        ),
      );
      if (!mounted ||
          action == null ||
          !identical(original, widget.page) ||
          ModalRoute.isCurrentOf(context) != true) {
        return;
      }
      switch (action) {
        case _TicketTool.entry:
          await widget.onOpenEntry?.call();
        case _TicketTool.qr:
          if (uri != null) await _showQr(uri);
      }
    } finally {
      _sheetOpen = false;
    }
  }

  void _dismissStaleSheet(BuildContext sheet) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (sheet.mounted && ModalRoute.isCurrentOf(sheet) == true) {
        Navigator.pop(sheet);
      }
    });
  }

  Future<void> _showQr(Uri uri) async {
    final original = widget.page;
    final provider = liveTicketPageProvider(widget.concertId);
    final title = widget.concertTitle;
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
            _dismissStaleSheet(sheet);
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
  }

  @override
  Widget build(BuildContext context) {
    final changing =
        widget.page.canManage &&
        ref.watch(liveTicketSalesProvider(widget.concertId)).isLoading;
    return LiveBookingManagement(
      concertId: widget.concertId,
      trailing: AppIconButton(
        key: const ValueKey('concertTicket_tools'),
        tooltip: '현장 입장, 신청 QR 및 티켓 정보',
        icon: const AppIcon(AppIcons.more),
        onPressed: changing ? null : _showTools,
      ),
      header: Container(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.x4,
          AppSpacing.x0_5,
          AppSpacing.x4,
          AppSpacing.x4,
        ),
        decoration: BoxDecoration(
          color: context.colors.backgroundAlternative,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            widget.controls,
            LiveBookingSummaryCard(concertId: widget.concertId, compact: true),
          ],
        ),
      ),
    );
  }
}

enum _TicketTool { entry, qr }
