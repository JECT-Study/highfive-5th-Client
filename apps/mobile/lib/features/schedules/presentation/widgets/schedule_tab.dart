import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/empty_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../../shared/widgets/show/show_date_card.dart';
import '../../models/concert_schedule.dart';
import '../providers/schedule_providers.dart';
import '../view_models/schedule_list_view_model.dart';
import 'schedule_labels.dart';

/// 공연 페이지의 일정 탭 내용 (Figma `일정` 1372:5818·1742:17971). 공연 페이지 스크롤 안에 들어가는 sliver다.
///
/// 위에서부터 전체·우리 팀 칩, `‹ 10월 ›` 달 이동, 그 달의 일정 카드. 일정 등록 버튼은 공연 페이지가 띄운다.
/// 명세는 "월간 캘린더"지만 Figma대로 달력 칸 없이 달마다 목록으로 보인다 (docs/api/concert-schedule.md).
class ScheduleTab extends ConsumerWidget {
  const ScheduleTab({super.key, required this.concertId, this.onOpenSchedule});

  final int concertId;

  /// 일정 상세를 연다. null이면 카드가 눌리지 않는다.
  final ValueChanged<int>? onOpenSchedule;

  /// 아래 일정 등록 버튼에 마지막 카드가 가리지 않도록 남기는 여백.
  static const _bottomInset = 96.0;

  static const allChipKey = ValueKey('scheduleTab_all');
  static const teamChipKey = ValueKey('scheduleTab_team');
  static const previousMonthKey = ValueKey('scheduleTab_previousMonth');
  static const nextMonthKey = ValueKey('scheduleTab_nextMonth');
  static const concertDayKey = ValueKey('scheduleTab_concertDay');
  static const teamHintKey = ValueKey('scheduleTab_teamHint');
  static const monthKey = ValueKey('scheduleTab_month');
  static const emptyKey = ValueKey('scheduleTab_empty');
  static ValueKey<String> cardKey(int scheduleId) =>
      ValueKey('scheduleTab_card_$scheduleId');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = scheduleListProvider(concertId);
    final state = ref.watch(provider);
    final notifier = ref.read(provider.notifier);
    final colors = context.colors;
    final textStyles = context.textStyles;
    final now = ref.watch(scheduleClockProvider)();
    final today = DateTime(now.year, now.month, now.day);

    final entries = state.entries;
    final month = state.month;
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.x5,
        AppSpacing.x4,
        AppSpacing.x5,
        _bottomInset,
      ),
      sliver: SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.x2,
              children: [
                Row(
                  spacing: AppSpacing.x2,
                  children: [
                    for (final scope in ScheduleScope.values)
                      AppChip(
                        key: scope == ScheduleScope.all
                            ? allChipKey
                            : teamChipKey,
                        label: scope.label,
                        selected: state.scope == scope,
                        onTap: () => notifier.selectScope(scope),
                      ),
                  ],
                ),
                if (state.scope == ScheduleScope.team && state.bandCount > 1)
                  Text(
                    '두 팀의 일정을 함께 보여줘요.',
                    key: teamHintKey,
                    style: textStyles.caption1Regular.copyWith(
                      color: colors.labelAlternative,
                    ),
                  ),
                // Figma: 칩과 달 사이 16, 달 이동 버튼 사이 글자.
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.x2),
                  child: Row(
                    children: [
                      IconButton(
                        style: ButtonStyle(overlayColor: noPressOverlay),
                        key: previousMonthKey,
                        onPressed: notifier.previousMonth,
                        tooltip: '이전 달',
                        icon: const AppIcon(AppIcons.arrowBack),
                        color: colors.labelNormal,
                      ),
                      Text(
                        key: monthKey,
                        month.year == today.year
                            ? '${month.month}월'
                            : '${month.year}년 ${month.month}월',
                        style: textStyles.title1Bold.copyWith(
                          color: colors.labelNormal,
                        ),
                      ),
                      IconButton(
                        style: ButtonStyle(overlayColor: noPressOverlay),
                        key: nextMonthKey,
                        onPressed: notifier.nextMonth,
                        tooltip: '다음 달',
                        // 다음 달은 이전 달 화살표를 좌우로 뒤집어 쓴다.
                        icon: Transform.flip(
                          flipX: true,
                          child: const AppIcon(AppIcons.arrowBack),
                        ),
                        color: colors.labelNormal,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // 달마다 읽는다. 읽는 동안·실패해도 칩과 달 이동은 남긴다.
          if (state.schedules == null)
            SliverPadding(
              padding: EdgeInsets.only(
                top: state.loadFailed ? AppSpacing.x8 : AppSpacing.x2,
              ),
              sliver: SliverToBoxAdapter(
                child: state.loadFailed
                    ? ErrorView(
                        message: '일정을 불러오지 못했어요. 다시 시도해 주세요.',
                        actionLabel: '다시 시도',
                        onAction: notifier.reload,
                      )
                    : const LoadingView.cardList(padding: EdgeInsets.zero),
              ),
            )
          else if (entries.isEmpty)
            const SliverPadding(
              padding: EdgeInsets.only(top: AppSpacing.x4),
              sliver: SliverToBoxAdapter(
                child: EmptyView.inline(key: emptyKey, message: '등록된 일정이 없어요.'),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.only(top: AppSpacing.x2),
              sliver: SliverList.separated(
                itemCount: entries.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.x2_5),
                itemBuilder: (context, index) =>
                    _card(entries[index], today, state),
              ),
            ),
        ],
      ),
    );
  }

  Widget _card(
    ScheduleListEntry entry,
    DateTime today,
    ScheduleListState state,
  ) {
    final date = entry.date;
    final day = entry.concertDay;
    if (day != null) {
      // 공연 날은 QA처럼 진한 카드로 보이고 누르지 않는다 (공연 정보는 정보 탭에 있다).
      // 우리 팀 칩에서는 내 팀 태그를 붙인다 (QA 3216:56782).
      return ShowDateCard(
        key: concertDayKey,
        day: '${date.day}',
        weekday: weekdayLabel(date),
        title: day.title,
        type: ShowDateCardType.today,
        details: [?day.startTime?.hourLabel, ?day.place],
        bandLabel: state.scope == ScheduleScope.team && state.bands.isNotEmpty
            ? bandNames(state.bands)
            : null,
      );
    }
    final schedule = entry.schedule!;
    final open = onOpenSchedule;
    return ShowDateCard(
      key: cardKey(schedule.scheduleId),
      day: '${date.day}',
      weekday: weekdayLabel(date),
      title: schedule.title,
      type: date == today ? ShowDateCardType.today : ShowDateCardType.normal,
      details: [
        ?schedule.startTime?.label,
        ?schedule.selectedPlace?.name ?? schedule.place,
      ],
      bandLabel: schedule.visibility == ScheduleVisibility.team
          ? bandNames(schedule.bands)
          : null,
      onTap: open == null ? null : () => open(schedule.scheduleId),
    );
  }
}
