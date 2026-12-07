import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/empty_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/live_booking.dart';
import '../view_models/live_booking_view_model.dart';
import '../widgets/live_booking_rows.dart';

/// 공연 탭의 스크롤을 공유한다. 화면이 가려지면 검색어·명단·연락처의 구독을 해제한다.
class LiveBookingManagement extends ConsumerStatefulWidget {
  const LiveBookingManagement({super.key, required this.concertId});

  final int concertId;

  @override
  ConsumerState<LiveBookingManagement> createState() =>
      _LiveBookingManagementState();
}

class _LiveBookingManagementState extends ConsumerState<LiveBookingManagement>
    with WidgetsBindingObserver {
  bool _foreground = true;
  int _visit = 0;

  @override
  void initState() {
    super.initState();
    final binding = WidgetsBinding.instance;
    _foreground =
        binding.lifecycleState == null ||
        binding.lifecycleState == AppLifecycleState.resumed;
    binding.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (_foreground == foreground) return;
    if (!foreground) {
      // 비활성·복귀 사이에 프레임이 없어도 이전 번호나 지연 응답을 폐기한다.
      final provider = liveBookingProvider(widget.concertId);
      if (ref.exists(provider)) ref.read(provider.notifier).hidePhone();
      ref.invalidate(provider);
      ref.invalidate(liveBookingSummaryProvider(widget.concertId));
      _visit++;
    }
    setState(() => _foreground = foreground);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_foreground ||
        ModalRoute.isCurrentOf(context) == false ||
        !TickerMode.valuesOf(context).enabled) {
      return const SizedBox.shrink();
    }
    return _Management(
      key: ValueKey((widget.concertId, _visit)),
      concertId: widget.concertId,
    );
  }
}

class _Management extends ConsumerWidget {
  const _Management({super.key, required this.concertId});

  final int concertId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = liveBookingProvider(concertId);
    final state = ref.watch(provider);
    final summaryProvider = liveBookingSummaryProvider(concertId);
    final summary = ref.watch(summaryProvider);
    final vm = ref.read(provider.notifier);

    Future<void> run(Future<bool> Function() command, String failure) async {
      bool currentVisit() =>
          context.mounted &&
          ModalRoute.isCurrentOf(context) != false &&
          TickerMode.valuesOf(context).enabled &&
          (WidgetsBinding.instance.lifecycleState == null ||
              WidgetsBinding.instance.lifecycleState ==
                  AppLifecycleState.resumed) &&
          identical(vm, ref.read(provider.notifier));
      if (!currentVisit() ||
          !identical(
            state.asData?.value.list,
            ref.read(provider).asData?.value.list,
          )) {
        return;
      }
      try {
        await command();
      } catch (_) {
        if (context.mounted && currentVisit()) {
          showAppToast(context, failure);
        }
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x3,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('관객 명단', style: context.textStyles.title2SemiBold),
            ),
            IconButton(
              tooltip: '명단과 집계 새로고침',
              onPressed: state.isLoading
                  ? null
                  : () {
                      ref.invalidate(liveBookingSummaryProvider(concertId));
                      vm.reload();
                    },
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        state.when(
          skipLoadingOnRefresh: false,
          skipLoadingOnReload: false,
          loading: () => const LoadingView(),
          error: (_, _) => ErrorView(
            message: '관객 명단을 불러오지 못했어요. 공연 관리 권한을 확인해 주세요.',
            actionLabel: '다시 시도',
            actionKey: const ValueKey('live_booking_retry'),
            onAction: vm.reload,
          ),
          data: (roster) => _Roster(
            key: ObjectKey(roster.list),
            roster: roster,
            vm: vm,
            run: run,
            summary: _Summary(
              state: summary,
              retry: () => ref.invalidate(summaryProvider),
            ),
          ),
        ),
      ],
    );
  }
}

class _Roster extends StatefulWidget {
  const _Roster({
    super.key,
    required this.roster,
    required this.vm,
    required this.run,
    required this.summary,
  });

  final LiveBookingRoster roster;
  final LiveBookingViewModel vm;
  final Future<void> Function(Future<bool> Function(), String) run;
  final Widget summary;

  @override
  State<_Roster> createState() => _RosterState();
}

class _RosterState extends State<_Roster> {
  late final _query = TextEditingController(text: widget.roster.keyword);
  bool _editing = false;

  void _search(String text) {
    FocusScope.of(context).unfocus();
    widget.vm.search(text);
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final roster = widget.roster;
    final counts = roster.list.counts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x3,
      children: [
        widget.summary,
        AppTextField(
          key: const ValueKey('live_booking_search'),
          controller: _query,
          hintText: '입금자명 검색',
          textInputAction: TextInputAction.search,
          variant: AppTextFieldVariant.search,
          onSubmitted: _search,
          onChanged: (value) {
            widget.vm.hidePhone();
            final editing = value.trim() != roster.keyword;
            if (_editing != editing) setState(() => _editing = editing);
          },
          suffix: IconButton(
            key: const ValueKey('live_booking_search_submit'),
            tooltip: '검색',
            icon: const Icon(Icons.search),
            onPressed: () => _search(_query.text),
          ),
        ),
        if (!_editing) ...[
          Wrap(
            spacing: AppSpacing.x2,
            runSpacing: AppSpacing.x2,
            children: [
              for (final status in [null, ...LiveBookingStatus.values])
                AppChip(
                  key: ValueKey('live_booking_filter_${status?.name ?? 'all'}'),
                  label:
                      '${status?.label ?? '전체'} ${status == null ? counts.values.fold(0, (a, b) => a + b) : counts[status] ?? 0}',
                  selected: status == roster.status,
                  onTap: () => widget.vm.filter(status),
                ),
            ],
          ),
          if (roster.list.bookings.isEmpty)
            EmptyView.inline(
              message: roster.keyword.isEmpty && roster.status == null
                  ? '아직 신청한 관객이 없어요.'
                  : '조건에 맞는 신청이 없어요.',
            )
          else
            LiveBookingRows(roster: roster, vm: widget.vm, run: widget.run),
        ],
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.state, required this.retry});
  final AsyncValue<LiveBookingSummary> state;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) {
    return state.when(
      skipLoadingOnRefresh: false,
      skipLoadingOnReload: false,
      loading: () => const LoadingView(),
      error: (_, _) => ErrorView(
        message: '입금 집계를 불러오지 못했어요.',
        actionLabel: '집계 다시 시도',
        onAction: retry,
      ),
      data: (summary) => Column(
        key: const ValueKey('live_booking_summary'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.x2,
        children: [
          Text('입금 집계', style: context.textStyles.body1SemiBold),
          for (final (label, value) in [
            ('전체', summary.total),
            for (final band in summary.bands) (band.bandName, band.amount),
            ('초대 밴드 없음', summary.none),
          ]) ...[
            Text(
              '$label  ${value.amount}원',
              style: context.textStyles.body1Medium,
            ),
            if (value.canceledQuantity > 0 || value.canceledAmount > 0)
              Text(
                '취소 ${value.canceledQuantity}매(${value.canceledAmount}원)는 금액에서 빠져요.',
                style: context.textStyles.caption1Regular,
              ),
          ],
        ],
      ),
    );
  }
}
