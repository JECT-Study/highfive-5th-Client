import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/home/presentation/views/home_view.dart';
import '../features/home/presentation/widgets/live_home_concert_card.dart';
import '../features/performances/data/repositories/my_concerts_repository.dart';
import '../features/performances/models/concert_edit_form.dart';
import '../features/performances/models/my_concert.dart';
import '../features/ticketing/models/ticket_sales_status.dart';
import '../features/performances/presentation/providers/my_concerts_providers.dart';
import '../shared/theme/app_radius.dart';
import '../shared/theme/app_spacing.dart';
import '../shared/utils/date_format.dart';
import '../shared/widgets/app_button.dart';
import '../shared/widgets/app_notice.dart';
import '../shared/widgets/home/home_show_card.dart';
import '../shared/widgets/app_skeleton.dart';
import 'live_home_carousel.dart';
import 'live_home_providers.dart';
import 'live_home_ticket_qr.dart';

const _sectionGap = AppSpacing.x3_5;

Widget _inset(Widget child) => Padding(
  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
  child: child,
);

String _headingText(int? days) => switch (days) {
  0 => '다음 공연까지 D-day',
  final int n when n > 0 => '다음 공연까지 D-$n',
  _ => '진행 중인 공연',
};

/// 제목 자리. D-day 제목(D-n과 폭이 비슷하다)을 실제 글꼴·배율로 재어 최소 높이로 잡는다.
/// 불러오는 중과 불러온 뒤가 같은 높이를 쓰고, 제목이 더 길면 그만큼 늘어난다. 글자 위젯은 하나뿐이다.
class _HeadingSlot extends StatelessWidget {
  const _HeadingSlot({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final style = HomeView.headlineStyle(context);
    final direction = Directionality.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (_, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: _headingText(0), style: style),
          textDirection: direction,
          textScaler: scaler,
        )..layout(maxWidth: constraints.maxWidth);
        final height = painter.height;
        painter.dispose();
        return ConstrainedBox(
          constraints: BoxConstraints(minHeight: height),
          child: child,
        );
      },
    );
  }
}

/// 이전 화면에서 돌아와도 고른 페이지를 다시 읽을 수 있도록 페이지당 한 번 조회한다.
final _ongoingPageProvider = FutureProvider.autoDispose
    .family<MyConcertPage, int>(
      (ref, page) => ref
          .watch(myConcertsRepositoryProvider)
          .fetchPage(MyConcertType.ongoing, page: page),
      dependencies: [myConcertsRepositoryProvider],
      retry: (_, _) => null,
    );

class LiveHomeOperationsSection extends ConsumerStatefulWidget {
  const LiveHomeOperationsSection({
    super.key,
    required this.isActive,
    required this.onOpenDetail,
    required this.onOpenTickets,
    required this.onOpenEntry,
    this.onCreate,
    this.homeBuilder,
    this.applicationUriFor,
  });

  final bool isActive;
  final VoidCallback? onCreate;
  final Uri? Function(String)? applicationUriFor;
  final Widget Function(Widget? concerts, RefreshCallback refresh)? homeBuilder;
  final ValueChanged<int> onOpenDetail;
  final ValueChanged<int> onOpenTickets;
  final ValueChanged<int> onOpenEntry;

  @override
  ConsumerState<LiveHomeOperationsSection> createState() =>
      _LiveHomeOperationsSectionState();
}

class _LiveHomeOperationsSectionState
    extends ConsumerState<LiveHomeOperationsSection> {
  int _page = 1;
  int? _selectedId;
  bool _adding = false;
  bool _visited = false;
  bool _showingQr = false;
  bool _firstListResolved = false;
  bool _coldSkeletonShown = false;
  Future<void>? _refreshing;
  Timer? _midnight;
  late final AppLifecycleListener _lifecycle;
  late bool _foreground;

  bool get _visible => widget.isActive && _foreground;

  @override
  void initState() {
    super.initState();
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        final foreground = state == AppLifecycleState.resumed;
        if (foreground == _foreground) return;
        setState(() => _foreground = foreground);
        if (_visible) {
          // 백그라운드에서 프레임이 멈춰 구독이 해제되지 않았을 때도 최신 권한과 수치를 읽는다.
          unawaited(_refresh());
        }
        _scheduleMidnight();
      },
    );
    _scheduleMidnight();
  }

  @override
  void didUpdateWidget(LiveHomeOperationsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive == widget.isActive) return;
    _scheduleMidnight();
    if (_visible && _visited) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _visible) unawaited(_refresh());
      });
    }
  }

  void _scheduleMidnight() {
    _midnight?.cancel();
    if (!_visible) return;
    final now = ref.read(myConcertsClockProvider)();
    final today = concertBusinessDate(now);
    final midnight = DateTime.utc(
      today.year,
      today.month,
      today.day + 1,
    ).subtract(const Duration(hours: 9));
    _midnight = Timer(midnight.difference(now), () {
      if (!mounted || !_visible) return;
      ref.invalidate(_ongoingPageProvider(_page));
      _scheduleMidnight();
    });
  }

  @override
  void dispose() {
    _midnight?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  void _changePage(int page) => setState(() {
    _refreshing = null;
    _page = page;
    _selectedId = null;
    _adding = false;
  });

  // 복귀 직후 다시 당겨도 목록부터 당일 집계까지 같은 요청을 기다린다.
  Future<void> _refresh() {
    if (_refreshing case final current?) return current;
    final request = _refreshPage(_page);
    _refreshing = request;
    return request.whenComplete(() {
      if (identical(request, _refreshing)) _refreshing = null;
    });
  }

  Future<void> _refreshPage(int pageNumber) async {
    final provider = _ongoingPageProvider(pageNumber);
    final previous = ref.read(provider);
    if (previous.isLoading) {
      await AsyncValue.guard(() => ref.read(provider.future));
      return;
    }
    final selected = _selected(previous.value?.items ?? []);
    final result = await AsyncValue.guard(() => ref.refresh(provider.future));
    if (!mounted ||
        !_visible ||
        _page != pageNumber ||
        result.hasError ||
        (_adding && !result.requireValue.hasNext)) {
      return;
    }
    final concert = _selected(result.requireValue.items);
    // 다른 공연이 선택되면 위젯 자체가 새 요청을 한다. 같은 카드만 다시 읽는다.
    if (concert == null || concert != selected) return;
    final today = concertBusinessDate(ref.read(myConcertsClockProvider)());
    final operations = liveHomeOperationsProvider((
      concert: concert,
      today: today,
    ));
    if (!ref.exists(operations)) return;
    final info = await AsyncValue.guard(
      () => ref.read(operations).isLoading
          ? ref.read(operations.future)
          : ref.refresh(operations.future),
    );
    if (!mounted ||
        !_visible ||
        pageNumber != _page ||
        (_adding && !result.requireValue.hasNext) ||
        info.value?.needsDayEntry != true ||
        _selected(result.requireValue.items) != concert) {
      return;
    }
    final id = concert.concertId;
    await Future.wait([
      if (ref.exists(liveHomeDayEntryProvider(id)))
        ref.read(liveHomeDayEntryProvider(id).notifier).refresh(),
      if (ref.exists(liveHomePendingQuantityProvider(id)))
        ref.read(liveHomePendingQuantityProvider(id).notifier).refresh(),
    ]);
  }

  Future<void> _openQr(MyConcert concert) async {
    final uriFor = widget.applicationUriFor;
    if (uriFor == null || _showingQr || !_visible) return;
    _showingQr = true;
    try {
      await showLiveHomeTicketQr(
        context,
        concertId: concert.concertId,
        title: concert.title,
        applicationUriFor: uriFor,
      );
    } finally {
      _showingQr = false;
    }
  }

  MyConcert? _selected(List<MyConcert> concerts) =>
      concerts.where((item) => item.concertId == _selectedId).firstOrNull ??
      concerts.firstOrNull;

  @override
  Widget build(BuildContext context) {
    _visited = _visited || _visible;
    final content = _visited ? _content() : null;
    final builder = widget.homeBuilder;
    // 라우트가 위에 올라와도 목록을 떼지 않는다. 가려진 카드의 실시간 구독만 멈춘다.
    return builder != null
        ? builder(content, _refresh)
        : content ?? const SizedBox.shrink();
  }

  Widget? _content() {
    final provider = _ongoingPageProvider(_page);
    final page = ref.watch(provider);
    return page.when(
      loading: () {
        if (!_firstListResolved) _coldSkeletonShown = true;
        return const _ConcertSkeleton();
      },
      error: (_, _) {
        _firstListResolved = true;
        _coldSkeletonShown = false;
        return _inset(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.x2,
            children: [
              AppNotice(
                message: '내 공연을 불러오지 못했어요.',
                actionLabel: '다시 시도',
                onAction: () => ref.invalidate(provider),
              ),
              if (_page > 1) _pageControls(_page, hasNext: false),
            ],
          ),
        );
      },
      data: (page) {
        final settleFirstList = !_firstListResolved && _coldSkeletonShown;
        _firstListResolved = true;
        _coldSkeletonShown = false;
        final concerts = page.items;
        if (concerts.isEmpty && !_hasPageControls(page)) return null;
        final pageNumber = _page;
        final selected = _selected(concerts);
        final today = concertBusinessDate(ref.watch(myConcertsClockProvider)());
        final canAdd = !page.hasNext && widget.onCreate != null;
        final adding = canAdd && _adding;
        final days = daysUntilLocalDate(selected?.performDate, today);
        final title = _headingText(days);
        final height = LiveHomeCarousel.listHeight(context, concerts, today);
        final reduceMotion = MediaQuery.disableAnimationsOf(context);
        bool isCurrent() {
          if (!mounted ||
              !_visible ||
              (_adding && canAdd) ||
              _page != pageNumber) {
            return false;
          }
          final latest = ref.read(provider);
          return !latest.isLoading &&
              !latest.hasError &&
              _selected(latest.value?.items ?? []) == selected;
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: _sectionGap,
          children: [
            if (selected != null) ...[
              _inset(
                _HeadingSlot(
                  child: Text(title, style: HomeView.headlineStyle(context)),
                ),
              ),
              // 첫 목록의 카드만 즉시 교체하고, 넓은 자리표시 아래의 빈자리만 짧게 줄인다.
              // 자식은 자연 높이로 위에 붙여 새 동작·오류·권한 회수를 가리거나 기다리게 하지 않는다.
              TweenAnimationBuilder<double>(
                tween: Tween(
                  begin: settleFirstList && !reduceMotion
                      ? LiveHomeCarousel.cardHeight(context)
                      : height,
                  end: height,
                ),
                duration: settleFirstList && !reduceMotion
                    ? kThemeAnimationDuration
                    : Duration.zero,
                curve: Curves.easeOut,
                builder: (_, reservedHeight, child) => ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: reduceMotion ? height : reservedHeight,
                  ),
                  child: Align(alignment: Alignment.topCenter, child: child),
                ),
                child: LiveHomeCarousel(
                  concerts: concerts,
                  today: today,
                  index: adding ? concerts.length : concerts.indexOf(selected),
                  onCreate: canAdd ? widget.onCreate : null,
                  onSelected: (index) => setState(() {
                    _adding = index == concerts.length;
                    if (!_adding) _selectedId = concerts[index].concertId;
                  }),
                  current: IgnorePointer(
                    ignoring: !_visible,
                    child: TickerMode(
                      enabled: _visible,
                      child: _SelectedConcert(
                        key: ValueKey(selected.concertId),
                        concert: selected,
                        onRefreshList: () => unawaited(_refresh()),
                        isCurrent: isCurrent,
                        today: today,
                        onOpenDetail: widget.onOpenDetail,
                        onOpenTickets: widget.onOpenTickets,
                        onOpenEntry: widget.onOpenEntry,
                        onOpenApplicationQr: widget.applicationUriFor == null
                            ? null
                            : () => unawaited(_openQr(selected)),
                      ),
                    ),
                  ),
                ),
              ),
            ],
            if (_hasPageControls(page))
              _inset(_pageControls(_page, hasNext: page.hasNext)),
          ],
        );
      },
    );
  }

  Widget _pageControls(int page, {required bool hasNext}) => Row(
    spacing: AppSpacing.x2,
    children: [
      if (page > 1)
        Expanded(
          child: AppButton(
            key: const ValueKey('home_previous_page'),
            label: '이전 공연 목록',
            variant: AppButtonVariant.weak,
            onPressed: () => _changePage(page - 1),
          ),
        ),
      if (hasNext)
        Expanded(
          child: AppButton(
            key: const ValueKey('home_next_page'),
            label: '다음 공연 목록',
            variant: AppButtonVariant.weak,
            onPressed: () => _changePage(page + 1),
          ),
        ),
    ],
  );

  bool _hasPageControls(MyConcertPage page) => _page > 1 || page.hasNext;
}

/// 첫 로딩 자리표시. 제목 줄과 카드의 위치·높이를 실제 목록(제목 + 캐러셀)과 같게 잡는다.
class _ConcertSkeleton extends StatelessWidget {
  const _ConcertSkeleton();

  @override
  Widget build(BuildContext context) {
    return AppSkeleton(
      child: _inset(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: _sectionGap,
          children: [
            _HeadingSlot(
              child: AppSkeletonLine(
                style: HomeView.headlineStyle(context),
                widthFactor: .5,
              ),
            ),
            AppSkeletonBox(
              key: const ValueKey('home_concertSkeleton'),
              height: LiveHomeCarousel.cardHeight(context),
              radius: AppRadius.md,
            ),
          ],
        ),
      ),
    );
  }
}

class _SelectedConcert extends ConsumerWidget {
  const _SelectedConcert({
    super.key,
    required this.concert,
    required this.isCurrent,
    required this.onRefreshList,
    required this.today,
    required this.onOpenDetail,
    required this.onOpenTickets,
    required this.onOpenEntry,
    required this.onOpenApplicationQr,
  });

  final MyConcert concert;
  final VoidCallback? onOpenApplicationQr;
  final bool Function() isCurrent;
  final VoidCallback onRefreshList;
  final DateTime today;
  final ValueChanged<int> onOpenDetail;
  final ValueChanged<int> onOpenTickets;
  final ValueChanged<int> onOpenEntry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = liveHomeOperationsProvider((
      concert: concert,
      today: today,
    ));
    final result = ref.watch(provider);
    LiveHomeOperations? ready(AsyncValue<LiveHomeOperations> state) =>
        state.isLoading || state.hasError ? null : state.value;
    bool active() => context.mounted && isCurrent();
    final base = result.hasError || result.isReloading ? null : result.value;
    final id = concert.concertId;
    final entryProvider = liveHomeDayEntryProvider(id);
    final pendingProvider = liveHomePendingQuantityProvider(id);
    final day = base?.needsDayEntry == true;
    final entry = day ? ref.watch(entryProvider) : null;
    final pending = day ? ref.watch(pendingProvider) : null;
    final info = entry != null && pending != null
        ? base!.withDayEntry(entry, pending)
        : base;
    LiveHomeOperations? current() {
      final latest = ready(ref.read(provider));
      return latest != null && latest.needsDayEntry
          ? latest.withDayEntry(
              ref.read(entryProvider),
              ref.read(pendingProvider),
            )
          : latest;
    }

    final start = formatLocalTime(concert.startTime);
    final loadingCard = info == null && !result.hasError;
    return LiveHomeConcertCard(
      key: ValueKey('home_live_$id'),
      title: concert.title,
      statusLabel:
          info?.statusLabel ??
          (loadingCard ? concert.cardStatus(today) : '내 공연'),
      type:
          info?.type ??
          (loadingCard ? concert.cardType(today) : HomeShowCardType.summary),
      isHost: concert.isHost,
      selling: info?.highlightSales ?? false,
      poster: concert.cardPoster,
      startTime: start,
      recruiting: info?.recruiting == true,
      details: concert.cardDetails(info?.teamCount),
      bands: info?.bands ?? const [],
      stats: info?.stats ?? const [],
      exceededSalesLimit: info?.exceededSalesLimit,
      nextSchedule: info?.nextSchedule,
      onOpenDetail: () {
        if (active()) onOpenDetail(id);
      },
      onOpenTickets: info?.canOpenTickets == true
          ? () {
              if (active() && current()?.canOpenTickets == true) {
                onOpenTickets(id);
              }
            }
          : null,
      applicationNotice: switch (info?.salesStatus) {
        TicketSalesStatus.closed => '현장 판매가 마감되었어요',
        TicketSalesStatus.paused => '신청이 일시중지되었어요',
        _ => null,
      },
      onOpenApplicationQr:
          day &&
              info?.salesStatus == TicketSalesStatus.open &&
              onOpenApplicationQr != null
          ? () {
              if (active() &&
                  current()?.salesStatus == TicketSalesStatus.open) {
                onOpenApplicationQr!();
              }
            }
          : null,
      onOpenEntry: info?.canOpenEntry == true
          ? () {
              if (active() && current()?.canOpenEntry == true) {
                onOpenEntry(id);
              }
            }
          : null,
      notice: result.hasError ? '운영 정보를 불러오지 못했어요.' : info?.notice,
      onRetry: result.hasError || info?.notice != null
          ? () {
              if (!active()) return;
              if (info?.accessLost == true) {
                onRefreshList();
                return;
              }
              if (info?.needsDayEntry == true) {
                if (pending?.hasError == true) ref.invalidate(pendingProvider);
                if (entry?.hasError == true || pending?.hasError != true) {
                  ref.invalidate(entryProvider);
                }
              } else {
                ref.invalidate(provider);
              }
            }
          : null,
    );
  }
}
