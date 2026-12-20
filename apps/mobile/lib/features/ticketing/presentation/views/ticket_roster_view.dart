import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/ticket_roster_filter.dart';
import '../../models/ticket_roster_scope.dart';
import '../../models/ticket_team_totals.dart';
import '../view_models/ticket_roster_view_model.dart';
import '../widgets/ticket_deposit_list.dart';
import '../widgets/ticket_team_totals_section.dart';

/// 티켓 관리 탭 안에 넣는 조회 영역. 외부 페이지/라우터를 소유하지 않는다.
/// Layout: 한 세로 ListView가 필터·검색·행을 스크롤하고 상태 칩만 가로 스크롤한다.
/// 우선순위: 허용 명단의 합계 → 상태/팀 선택 → 검색과 신청 정보.
class TicketRosterView extends ConsumerStatefulWidget {
  const TicketRosterView({
    super.key,
    required this.scope,
    this.embedded = false,
  });

  final TicketRosterScope scope;
  final bool embedded;

  @override
  ConsumerState<TicketRosterView> createState() => _TicketRosterViewState();
}

class _TicketRosterViewState extends ConsumerState<TicketRosterView> {
  late final TextEditingController _search;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(
      text:
          ref
              .read(ticketRosterViewModelProvider(widget.scope))
              .value
              ?.query
              .text ??
          '',
    );
  }

  @override
  void didUpdateWidget(covariant TicketRosterView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scope != widget.scope) {
      _search.text =
          ref
              .read(ticketRosterViewModelProvider(widget.scope))
              .value
              ?.query
              .text ??
          '';
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final provider = ticketRosterViewModelProvider(scope);
    final state = ref.watch(provider);
    ref.listen(provider, (_, next) {
      final text = ref.read(provider.notifier).query.text;
      if (_search.text != text) {
        _search.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
      }
    });
    return state.when(
      // 권한 변경 중 이전 입금자 표기를 남기지 않는다.
      skipLoadingOnRefresh: false,
      skipLoadingOnReload: false,
      loading: () => const LoadingView.avatarList(),
      error: (error, _) =>
          error is TicketRosterFailure &&
              error.reason == TicketRosterFailureReason.expired
          ? Padding(
              key: const ValueKey('ticketRoster_expired'),
              padding: const EdgeInsets.all(AppSpacing.x5),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.x4,
                children: [
                  if (error.totals case final totals?)
                    TicketTeamTotalsSection(totals: totals),
                  Text(
                    '공연이 종료되어 합성 관객 정보를 더 이상 볼 수 없어요.',
                    style: context.textStyles.body1Regular,
                  ),
                ],
              ),
            )
          : Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.x5),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpacing.x4,
                  children: [
                    Text(switch (error) {
                      TicketRosterFailure(
                        reason: TicketRosterFailureReason.denied,
                      ) =>
                        '티켓 명단을 볼 권한이 없어요.',
                      _ => '명단을 불러오지 못했어요. 다시 시도해 주세요.',
                    }, style: context.textStyles.body1Regular),
                    AppButton(
                      label: '다시 시도',
                      onPressed: ref.read(provider.notifier).retry,
                      variant: AppButtonVariant.weak,
                    ),
                  ],
                ),
              ),
            ),
      data: (data) {
        final vm = ref.read(provider.notifier);
        final visible = data.visible;
        final children = <Widget>[
          TicketTeamTotalsSection(
            totals: TicketTeamTotals.fromRows(data.applicants),
          ),
          const SizedBox(height: AppSpacing.x5),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: AppSpacing.x2,
              children: [
                AppFilterChip(
                  label: data.bands[data.query.bandId] ?? '전체 팀',
                  selected: data.query.bandId != null,
                  onTap: () => showAppBottomSheet<void>(
                    context,
                    scrollable: true,
                    builder: (sheetContext) => Consumer(
                      builder: (context, sheetRef, child) => Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const AppModalHeader(title: '초대 밴드'),
                          for (final band in {
                            null: '전체 팀',
                            ...?sheetRef.watch(provider).value?.bands,
                          }.entries)
                            AppButton(
                              label: band.value,
                              variant: AppButtonVariant.weak,
                              onPressed: () {
                                vm.setBand(band.key);
                                Navigator.of(sheetContext).pop();
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                for (final filter in TicketRosterFilter.values)
                  AppChip(
                    key: ValueKey('ticket_roster_filter_${filter.name}'),
                    label: '${_filterLabel(filter)} ${data.count(filter)}',
                    selected: data.query.filter == filter,
                    onTap: () => vm.setFilter(filter),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.x4),
          AppTextField(
            key: ValueKey(('ticket_roster_search', scope)),
            controller: _search,
            hintText: data.applicants.any((row) => row.depositorLabel != null)
                ? '입금자명·신청자명'
                : '신청자명',
            prefix: AppIcon(
              AppIcons.search,
              color: context.colors.labelAlternative,
            ),
            onChanged: vm.setSearch,
          ),
          const SizedBox(height: AppSpacing.x3),
          if (visible.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.x8),
              child: Text(
                '조건에 맞는 신청 내역이 없어요. 검색어나 필터를 바꿔주세요.',
                style: context.textStyles.body1Regular,
              ),
            ),
          if (visible.isNotEmpty)
            TicketDepositList(scope: scope, applicants: visible),
        ];
        if (widget.embedded) {
          return Padding(
            key: ValueKey(scope),
            padding: const EdgeInsets.all(AppSpacing.x5),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          );
        }
        return ListView(
          key: ValueKey(scope),
          padding: const EdgeInsets.all(AppSpacing.x5),
          children: children,
        );
      },
    );
  }

  static String _filterLabel(TicketRosterFilter filter) => switch (filter) {
    TicketRosterFilter.all => '전체',
    TicketRosterFilter.pending => '입금 대기',
    TicketRosterFilter.confirmed => '입금 확인',
    TicketRosterFilter.onSite => '현장',
    TicketRosterFilter.entered => '입장',
    TicketRosterFilter.cancelled => '취소',
  };
}
