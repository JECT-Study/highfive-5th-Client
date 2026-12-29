import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_component_tokens.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_toast.dart';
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
    this.headerBuilder,
  });
  final Widget Function(LiveBookingBand? band)? headerBuilder;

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
    if (_confirming) return false;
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
    if (!_foreground) return const SizedBox.shrink();
    return _Management(
      key: ValueKey((widget.concertId, _visit)),
      concertId: widget.concertId,
      confirm: _confirm,
      headerBuilder: widget.headerBuilder,
      active:
          (ModalRoute.isCurrentOf(context) != false || _confirming) &&
          TickerMode.valuesOf(context).enabled,
    );
  }
}

class _Management extends ConsumerWidget {
  const _Management({
    super.key,
    required this.concertId,
    required this.confirm,
    required this.headerBuilder,
    required this.active,
  });

  final Widget Function(LiveBookingBand? band)? headerBuilder;
  final bool active;
  final int concertId;
  final Future<bool> Function(Widget dialog) confirm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 계좌 주인 변경 시트를 연 동안에도 변경을 시작한 헤더의 상태는 유지한다.
    // 연락처와 검색·선택 상태는 명단이 가려지는 즉시 폐기한다.
    final provider = liveBookingProvider(concertId);
    final state = active ? ref.watch(provider) : null;
    final roster = state?.asData?.value;
    final vm = active ? ref.read(provider.notifier) : null;
    final amounts = headerBuilder == null || roster == null
        ? const <LiveBandAmount>[]
        : ref.watch(
            liveBookingSummaryProvider(concertId).select(
              (value) => value.asData?.value.bands ?? const <LiveBandAmount>[],
            ),
          );

    Future<void> run(Future<bool> Function() command, String failure) async {
      bool currentVisit() =>
          context.mounted &&
          ModalRoute.isCurrentOf(context) != false &&
          TickerMode.valuesOf(context).enabled &&
          (WidgetsBinding.instance.lifecycleState == null ||
              WidgetsBinding.instance.lifecycleState ==
                  AppLifecycleState.resumed) &&
          identical(vm, ref.read(provider.notifier));
      if (state == null ||
          roster?.refreshing == true ||
          !currentVisit() ||
          state.asData?.value.resultKey !=
              ref.read(provider).asData?.value.resultKey) {
        return;
      }
      try {
        await command();
      } catch (error) {
        if (context.mounted && currentVisit()) {
          showAppToast(
            context,
            error is LiveBookingRevertFailure ? _revertMessage(error) : failure,
          );
        }
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x2_5,
      children: [
        if (roster != null && vm != null)
          _Filters(
            roster: roster,
            amounts: amounts,
            vm: vm,
            onRefresh: () {
              if (ref.read(provider).asData?.value.refreshing != false) return;
              ref.invalidate(liveBookingSummaryProvider(concertId));
              vm.reload();
            },
          )
        else
          const SizedBox(height: AppSpacing.x8 + AppSpacing.x1_5),
        if (headerBuilder case final header?)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
            child: header(roster?.band),
          ),
        if (state != null && vm != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
            child: state.when(
              skipLoadingOnRefresh: false,
              skipLoadingOnReload: false,
              loading: () =>
                  const LoadingView.avatarList(padding: EdgeInsets.zero),
              error: (_, _) => ErrorView(
                message: '관객 명단을 불러오지 못했어요. 공연 관리 권한을 확인해 주세요.',
                actionLabel: '다시 시도',
                actionKey: const ValueKey('live_booking_retry'),
                onAction: vm.reload,
              ),
              data: (data) => _Roster(
                key: ObjectKey(vm),
                roster: data,
                vm: vm,
                run: run,
                confirm: confirm,
              ),
            ),
          ),
      ],
    );
  }
}

String _revertMessage(LiveBookingRevertFailure failure) {
  final reason = switch (failure.reason) {
    LiveBookingRevertReason.entered => '입장한 티켓이 있어 1건은 취소할 수 없어요.',
    LiveBookingRevertReason.rejected => '1건은 처리가 거절됐어요.',
    LiveBookingRevertReason.unknown => '1건은 결과를 알 수 없어요. 명단을 확인해 주세요.',
    LiveBookingRevertReason.filterChanged => '조회 조건이 바뀌어 멈췄어요.',
  };
  return '입금 확인 취소 ${failure.completed}건 완료 · ${failure.unattempted}건 미시도\n$reason';
}

extension on LiveBookingFilter {
  String get label => switch (this) {
    LiveBookingFilter.online => '온라인 입금',
    LiveBookingFilter.onsite => '현장 입금',
    LiveBookingFilter.canceled => '취소',
    LiveBookingFilter.entered => '입장',
    LiveBookingFilter.all => '전체',
    LiveBookingFilter.free => '무료 신청',
  };
}

class _Filters extends StatelessWidget {
  const _Filters({
    required this.roster,
    required this.vm,
    required this.onRefresh,
    required this.amounts,
  });
  final LiveBookingRoster roster;
  final LiveBookingViewModel vm;
  final VoidCallback onRefresh;
  final List<LiveBandAmount> amounts;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
      child: Row(
        spacing: AppSpacing.x2,
        children: [
          _BandFilter(
            roster: roster,
            amounts: amounts,
            onChanged: vm.filterBand,
          ),
          for (final entry in roster.counts.entries)
            AppChip(
              key: ValueKey('live_booking_filter_${entry.key.name}'),
              label: '${entry.key.label} ${entry.value}',
              selected: entry.key == roster.filter,
              onTap: () => vm.filter(entry.key),
            ),
          // 로딩 점이 글자보다 짧아도 가로 스크롤의 끝 위치가 달라지지 않는다.
          TextFieldTapRegion(
            child: SizedBox(
              width:
                  MediaQuery.textScalerOf(context).scale(AppFontSize.body1) *
                      4 +
                  AppButtonTokens.smallPaddingX * 2,
              child: AppButton(
                key: const ValueKey('live_booking_refresh'),
                label: '새로고침',
                size: AppButtonSize.small,
                variant: AppButtonVariant.weak,
                loading: roster.refreshing,
                onPressed: onRefresh,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Roster extends StatefulWidget {
  const _Roster({
    super.key,
    required this.roster,
    required this.vm,
    required this.run,
    required this.confirm,
  });

  final LiveBookingRoster roster;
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          key: const ValueKey('live_booking_search'),
          controller: _query,
          hintText: roster.searchByDepositor ? '입금자명·신청자명' : '신청자명',
          textInputAction: TextInputAction.search,
          variant: AppTextFieldVariant.search,
          onSubmitted: _search,
          onChanged: widget.vm.search,
          prefix: IconButton(
            key: const ValueKey('live_booking_search_submit'),
            tooltip: '검색',
            style: IconButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size.square(AppSpacing.x6),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: AppIcon(
              AppIcons.search,
              color: context.colors.labelAlternative,
            ),
            onPressed: () => _search(_query.text),
          ),
        ),
        if (roster.visibleBookings.isEmpty)
          _EmptyRoster(roster: roster)
        else
          ExcludeFocus(
            excluding: roster.refreshing,
            child: IgnorePointer(
              ignoring: roster.refreshing,
              child: LiveBookingRows(
                roster: roster,
                vm: widget.vm,
                run: widget.run,
                confirm: widget.confirm,
              ),
            ),
          ),
      ],
    );
  }
}

class _EmptyRoster extends StatelessWidget {
  const _EmptyRoster({required this.roster});
  final LiveBookingRoster roster;

  @override
  Widget build(BuildContext context) {
    final filtered = roster.keyword.isNotEmpty || roster.band != null;
    final message = filtered
        ? '조건에 맞는 신청이 없어요'
        : switch (roster.filter) {
            LiveBookingFilter.online => '온라인 신청이 없어요',
            LiveBookingFilter.onsite => '현장 신청이 없어요',
            LiveBookingFilter.entered => '입장한 관객이 없어요',
            LiveBookingFilter.canceled => '취소된 신청이 없어요',
            LiveBookingFilter.free || LiveBookingFilter.all => '아직 신청한 관객이 없어요',
          };
    return Padding(
      key: const ValueKey('live_booking_empty'),
      padding: const EdgeInsets.only(
        top: AppSpacing.x2_5 + AppSpacing.x5 * 4,
        bottom: AppSpacing.x5 * 4,
      ),
      child: Column(
        spacing: AppSpacing.x1_5,
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: context.textStyles.title2Bold,
          ),
          Text(
            filtered ? '검색어나 팀, 신청 상태를 바꿔 보세요.' : '신청이 들어오면 여기에 보여요.',
            textAlign: TextAlign.center,
            style: context.textStyles.body1Regular.copyWith(
              color: context.colors.labelAlternative,
            ),
          ),
        ],
      ),
    );
  }
}

class _BandFilter extends StatelessWidget {
  const _BandFilter({
    required this.roster,
    required this.amounts,
    required this.onChanged,
  });

  final List<LiveBandAmount> amounts;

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
        for (final band in roster.bandOptions(amounts)) option(band),
      ],
      builder: (context, controller, _) => ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width * 0.5),
        child: AppFilterChip(
          key: const ValueKey('live_booking_band_picker'),
          label: active?.label ?? '전체 팀',
          selected: true,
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
