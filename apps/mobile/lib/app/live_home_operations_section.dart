import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/home/presentation/widgets/live_home_concert_card.dart';
import '../features/performances/data/repositories/my_concerts_repository.dart';
import '../features/performances/models/concert_edit_form.dart';
import '../features/performances/models/my_concert.dart';
import '../features/performances/presentation/providers/my_concerts_providers.dart';
import '../shared/theme/app_spacing.dart';
import '../shared/utils/date_format.dart';
import '../shared/widgets/app_button.dart';
import '../shared/widgets/app_chip.dart';
import '../shared/widgets/app_notice.dart';
import '../shared/widgets/home/home_show_card.dart';
import '../shared/widgets/loading_view.dart';
import 'live_home_providers.dart';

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
  });

  final bool isActive;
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
          ref.invalidate(_ongoingPageProvider(_page));
          ref.invalidate(liveHomeOperationsProvider);
          ref.invalidate(liveHomeDayEntryProvider);
          ref.invalidate(liveHomePendingQuantityProvider);
        }
        _scheduleMidnight();
      },
    );
    _scheduleMidnight();
  }

  @override
  void didUpdateWidget(LiveHomeOperationsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive != widget.isActive) _scheduleMidnight();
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
    _page = page;
    _selectedId = null;
  });

  Future<void> _retryAccess(int id) async {
    final pageNumber = _page;
    final provider = _ongoingPageProvider(pageNumber);
    final result = await AsyncValue.guard(() => ref.refresh(provider.future));
    if (!mounted || !_visible || _page != pageNumber) return;
    final concert = _selected(result.value?.items ?? []);
    if (concert == null || concert.concertId != id) return;
    // 목록에도 같은 공연이 남아 있을 때만 상세 권한을 다시 확인한다.
    final today = concertBusinessDate(ref.read(myConcertsClockProvider)());
    ref.invalidate(
      liveHomeOperationsProvider((concert: concert, today: today)),
    );
    ref.invalidate(liveHomeDayEntryProvider(id));
    ref.invalidate(liveHomePendingQuantityProvider(id));
  }

  MyConcert? _selected(List<MyConcert> concerts) =>
      concerts.where((item) => item.concertId == _selectedId).firstOrNull ??
      concerts.firstOrNull;

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    final provider = _ongoingPageProvider(_page);
    final page = ref.watch(provider);
    final content = page.when(
      skipLoadingOnRefresh: false,
      loading: () => const LoadingView(),
      error: (_, _) => Column(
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
      data: (page) {
        final concerts = page.items;
        if (concerts.isEmpty && !_hasPageControls(page)) return null;
        final pageNumber = _page;
        final wanted = _selectedId;
        final selected = _selected(concerts);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.x2,
          children: [
            if (concerts.length > 1)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  spacing: AppSpacing.x2,
                  children: [
                    for (final concert in concerts)
                      AppChip(
                        key: ValueKey('home_select_${concert.concertId}'),
                        label: concert.title,
                        selected: concert.concertId == selected?.concertId,
                        onTap: () =>
                            setState(() => _selectedId = concert.concertId),
                      ),
                  ],
                ),
              ),
            if (selected != null)
              _SelectedConcert(
                key: ValueKey(selected.concertId),
                concert: selected,
                onRefreshList: () =>
                    unawaited(_retryAccess(selected.concertId)),
                isCurrent: () =>
                    mounted &&
                    _visible &&
                    _page == pageNumber &&
                    _selectedId == wanted,
                today: concertBusinessDate(
                  ref.watch(myConcertsClockProvider)(),
                ),
                onOpenDetail: widget.onOpenDetail,
                onOpenTickets: widget.onOpenTickets,
                onOpenEntry: widget.onOpenEntry,
              ),
            if (_hasPageControls(page))
              _pageControls(_page, hasNext: page.hasNext),
          ],
        );
      },
    );
    if (content == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.x4),
      child: content,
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
  });

  final MyConcert concert;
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
    final base = ready(result);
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
    final poster = concert.posterImageUrl;
    return LiveHomeConcertCard(
      key: ValueKey('home_live_$id'),
      title: concert.title,
      statusLabel:
          info?.statusLabel ?? (result.hasError ? '내 공연' : '운영 정보 확인 중'),
      type: info?.type ?? HomeShowCardType.summary,
      isHost: concert.isHost,
      poster: poster == null || poster.isEmpty ? null : NetworkImage(poster),
      details: [
        ?formatLocalDateDotted(concert.performDate),
        if (start != null) '공연 $start',
        if (concert.area?.isNotEmpty == true) concert.area!,
      ],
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
