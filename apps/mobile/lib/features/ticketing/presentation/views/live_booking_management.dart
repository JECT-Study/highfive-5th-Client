import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/empty_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/live_booking.dart';
import '../view_models/live_booking_view_model.dart';
import '../widgets/live_booking_rows.dart';

/// 공연 탭의 스크롤을 공유한다. 화면이 가려지면 검색어·명단·연락처의 구독을 해제한다.
/// 명단에서 직접 연 확인 창은 같은 화면의 일부로 보고 조회 결과와 선택을 유지한다.
class LiveBookingManagement extends ConsumerStatefulWidget {
  const LiveBookingManagement({
    super.key,
    required this.concertId,
    this.header,
    this.closeAction,
  });
  final Widget? header;
  final Widget? closeAction;

  final int concertId;

  @override
  ConsumerState<LiveBookingManagement> createState() =>
      _LiveBookingManagementState();
}

class _LiveBookingManagementState extends ConsumerState<LiveBookingManagement>
    with WidgetsBindingObserver {
  bool _foreground = true;
  int _visit = 0;
  bool _confirming = false;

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

  Future<bool> _confirm(Widget dialog) async {
    _confirming = true;
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        barrierColor: context.colors.materialDimmer,
        builder: (_) => dialog,
      );
      return confirmed ?? false;
    } finally {
      _confirming = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_foreground ||
        (ModalRoute.isCurrentOf(context) == false && !_confirming) ||
        !TickerMode.valuesOf(context).enabled) {
      return const SizedBox.shrink();
    }
    return _Management(
      key: ValueKey((widget.concertId, _visit)),
      concertId: widget.concertId,
      confirm: _confirm,
      header: widget.header,
      closeAction: widget.closeAction,
    );
  }
}

class _Management extends ConsumerWidget {
  const _Management({
    super.key,
    required this.concertId,
    required this.confirm,
    required this.header,
    required this.closeAction,
  });

  final Widget? header;
  final Widget? closeAction;
  final int concertId;
  final Future<bool> Function(Widget dialog) confirm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = liveBookingProvider(concertId);
    final state = ref.watch(provider);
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
          state.asData?.value.resultKey !=
              ref.read(provider).asData?.value.resultKey) {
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
          spacing: AppSpacing.x2,
          children: [
            Expanded(
              child: Text('관객 명단', style: context.textStyles.title2SemiBold),
            ),
            // Figma 아이콘 세트에 새로고침 아이콘이 없어 공연 입장 관리의 '현황 새로고침'처럼 글자 버튼으로 둔다.
            AppButton(
              key: const ValueKey('live_booking_refresh'),
              label: '새로고침',
              size: AppButtonSize.small,
              variant: AppButtonVariant.weak,
              onPressed: state.isLoading
                  ? null
                  : () {
                      ref.invalidate(liveBookingSummaryProvider(concertId));
                      vm.reload();
                    },
            ),
            ?closeAction,
          ],
        ),
        // 명단의 첫 응답을 기다리는 동안에도 집계 구독을 유지한다.
        if (state.asData == null && header != null) header!,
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
            header: header,
            roster: roster,
            vm: vm,
            run: run,
            confirm: confirm,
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
    required this.header,
    required this.vm,
    required this.run,
    required this.confirm,
  });

  final LiveBookingRoster roster;
  final Widget? header;
  final LiveBookingViewModel vm;
  final Future<void> Function(Future<bool> Function(), String) run;
  final Future<bool> Function(Widget dialog) confirm;

  @override
  State<_Roster> createState() => _RosterState();
}

class _RosterState extends State<_Roster> {
  late final _query = TextEditingController(text: widget.roster.keyword);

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
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: AppSpacing.x2,
            children: [
              _BandFilter(roster: roster, onChanged: widget.vm.filterBand),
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
        ),
        ?widget.header,
        AppTextField(
          key: const ValueKey('live_booking_search'),
          controller: _query,
          hintText: '입금자명·신청자명',
          textInputAction: TextInputAction.search,
          variant: AppTextFieldVariant.search,
          onSubmitted: _search,
          onChanged: widget.vm.search,
          prefix: IconButton(
            key: const ValueKey('live_booking_search_submit'),
            tooltip: '검색',
            icon: const AppIcon(AppIcons.search),
            onPressed: () => _search(_query.text),
          ),
        ),
        if (roster.visibleBookings.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.x8),
            child: EmptyView.inline(
              message: roster.keyword.isNotEmpty || roster.band != null
                  ? '조건에 맞는 신청이 없어요.'
                  : switch (roster.status) {
                      LiveBookingStatus.paymentPending => '입금 대기 중인 신청이 없어요.',
                      LiveBookingStatus.paid => '입금이 완료된 신청이 없어요.',
                      LiveBookingStatus.onsite => '현장 신청이 없어요.',
                      LiveBookingStatus.entered => '입장한 관객이 없어요.',
                      LiveBookingStatus.canceled => '취소된 신청이 없어요.',
                      null => '아직 신청한 관객이 없어요.',
                    },
            ),
          )
        else
          LiveBookingRows(
            key: ValueKey(roster.resultKey),
            roster: roster,
            vm: widget.vm,
            run: widget.run,
            confirm: widget.confirm,
          ),
      ],
    );
  }
}

class _BandFilter extends StatelessWidget {
  const _BandFilter({required this.roster, required this.onChanged});

  final LiveBookingRoster roster;
  final ValueChanged<LiveBookingBand?> onChanged;

  @override
  Widget build(BuildContext context) {
    final active = roster.band;
    final width = MediaQuery.sizeOf(context).width;
    Widget option(LiveBookingBand? band) {
      final selected = band == null
          ? active == null
          : active != null && band.id == active.id;
      return Semantics(
        selected: selected,
        child: MenuItemButton(
          key: ValueKey(
            'live_booking_band_${band == null ? 'all' : band.id ?? 'none'}',
          ),
          onPressed: () => onChanged(band),
          trailingIcon: selected ? const AppIcon(AppIcons.check) : null,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: width * 0.6),
            child: Text(band?.label ?? '전체 팀'),
          ),
        ),
      );
    }

    return MenuAnchor(
      menuChildren: [
        option(null),
        for (final band in roster.bandOptions) option(band),
      ],
      builder: (context, controller, _) => ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width * 0.5),
        child: AppFilterChip(
          key: const ValueKey('live_booking_band_picker'),
          label: active?.label ?? '전체 팀',
          selected: active != null,
          onTap: () {
            if (controller.isOpen) {
              controller.close();
            } else {
              controller.open();
            }
          },
        ),
      ),
    );
  }
}
