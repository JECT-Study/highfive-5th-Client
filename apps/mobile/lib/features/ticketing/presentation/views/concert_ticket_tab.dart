import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/app_tag.dart';
import '../../../../shared/widgets/empty_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/live_ticket_page.dart';
import '../../models/ticket_sales_status.dart';
import '../../models/ticket_preview_concert.dart';
import '../providers/live_ticket_page_providers.dart';
import '../view_models/live_booking_view_model.dart';
import '../view_models/live_ticket_page_view_model.dart';
import '../view_models/live_ticket_sales_view_model.dart';
import '../widgets/concert_ticket_create_form.dart';
import '../widgets/live_booking_summary_card.dart';
import '../widgets/live_ticket_sales_controls.dart';
import 'live_booking_management.dart';

const _alreadyStarted = '이미 시작한 공연은 티켓을 열 수 없어요.';

/// 공연에 참여하는 팀이 조회하고, 페이지가 없으면 주최 대표자가 등록한다.
class ConcertTicketTab extends ConsumerWidget {
  const ConcertTicketTab({
    super.key,
    required this.concertId,
    required this.isHostLeader,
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
  Widget build(BuildContext context, WidgetRef ref) {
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
          if (endedEntrySummary case final entry?) {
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

            return Column(
              key: ValueKey((concertId, repository, page.ticketPageId)),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.x4,
              children: [
                _PublishedTicket(page: page),
                LiveBookingSummaryCard(concertId: concertId),
                if (onOpenEntry case final open?)
                  AppButton(
                    key: const ValueKey('concertTicket_openEntry'),
                    label: '현장 입장 관리',
                    variant: AppButtonVariant.weak,
                    onPressed: () async {
                      await open();
                      if (!context.mounted ||
                          !identical(
                            repository,
                            ref.read(liveTicketPageRepositoryProvider),
                          )) {
                        return;
                      }
                      refreshBookings();
                      ref.invalidate(provider);
                    },
                  ),
                LiveTicketSalesControls(
                  concertId: concertId,
                  page: page,
                  concertTitle: concertTitle,
                  concertPlace: concertPlace,
                  concert: concert,
                  loadPreviewBands: loadPreviewBands,
                  performDate: performDate,
                  startTime: startTime,
                  onManagementChanged: refreshBookings,
                ),
                _BookingSection(
                  key: ValueKey((page.accountOwner?.userId, page.canManage)),
                  concertId: concertId,
                  canManageSales: page.canManage,
                ),
              ],
            );
          }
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
            concertTitle: concertTitle,
            concertPlace: concertPlace,
            concert: concert,
            loadPreviewBands: loadPreviewBands,
            onSubmit: (draft) => ref
                .read(provider.notifier)
                .create(draft, isHostLeader: isHostLeader),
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
          const EmptyView.inline(message: '아직 티켓 신청 페이지가 없어요.'),
          AppButton(
            key: const ValueKey('concertTicket_start'),
            label: '티켓 신청 페이지 만들기',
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

class _PublishedTicket extends StatelessWidget {
  const _PublishedTicket({required this.page});
  final LiveTicketPage page;

  @override
  Widget build(BuildContext context) {
    final style = context.textStyles;
    final price = page.price;
    return Column(
      key: const ValueKey('concertTicket_published'),
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.x3,
      children: [
        Wrap(
          spacing: AppSpacing.x2,
          runSpacing: AppSpacing.x1,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('티켓 신청 현황', style: style.title1Bold),
            AppTag(
              label: switch (page.status) {
                TicketSalesStatus.open => '판매 중',
                TicketSalesStatus.paused => '판매 일시중지',
                TicketSalesStatus.closed => '판매 마감',
              },
            ),
          ],
        ),
        Text(
          price == null ? '무료 공연' : '티켓 1장 $price원',
          style: style.body1SemiBold,
        ),
        Text(
          '판매 한도 ${page.salesLimit}장 · 남은 티켓 ${page.remainingCount}장',
          style: style.body1Regular,
        ),
        Text(
          '신청 ${page.appliedCount}장 · 입금 확인 ${page.paidCount}장',
          style: style.body1Regular,
        ),
        Text(
          '취소 마감 ${_timeInSeoul(page.cancelDeadline)}',
          style: style.body1Regular,
        ),
        Text(
          '판매 마감 ${_timeInSeoul(page.autoClosesAt)}',
          style: style.body1Regular,
        ),
        if (page.intro case final String intro when intro.isNotEmpty) ...[
          Text('공연 소개', style: style.title2SemiBold),
          Text(intro, style: style.body1Regular),
        ],
        if (page.notice case final String notice when notice.isNotEmpty) ...[
          Text('유의 사항', style: style.title2SemiBold),
          Text(notice, style: style.body1Regular),
        ],
      ],
    );
  }

  String _timeInSeoul(DateTime instant) {
    final date = instant.toUtc().add(const Duration(hours: 9));
    String two(int n) => n.toString().padLeft(2, '0');
    return '${date.year}.${two(date.month)}.${two(date.day)} ${two(date.hour)}:${two(date.minute)} (한국 시간)';
  }
}

class _BookingSection extends ConsumerStatefulWidget {
  const _BookingSection({
    super.key,
    required this.concertId,
    required this.canManageSales,
  });

  final int concertId;
  final bool canManageSales;

  @override
  ConsumerState<_BookingSection> createState() => _BookingSectionState();
}

class _BookingSectionState extends ConsumerState<_BookingSection> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    // 계좌 주인 변경 중에는 이전 계정의 연락처·입금 권한을 사용할 수 없다.
    final changing =
        widget.canManageSales &&
        ref.watch(liveTicketSalesProvider(widget.concertId)).isLoading;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x3,
      children: [
        AppButton(
          key: const ValueKey('live_booking_toggle'),
          label: _expanded ? '관객 명단 닫기' : '관객 명단 보기',
          variant: AppButtonVariant.weak,
          onPressed: changing
              ? null
              : () => setState(() => _expanded = !_expanded),
        ),
        if (_expanded && !changing)
          LiveBookingManagement(concertId: widget.concertId),
      ],
    );
  }
}
