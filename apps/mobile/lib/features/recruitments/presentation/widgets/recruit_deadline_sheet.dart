import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/show/calendar_day_cell.dart';
import '../../../../shared/widgets/show/calendar_week_row.dart';

/// 공고 마감일을 고르는 달력 시트. 고른 날짜(시각 없음)를 돌려주고, 그냥 닫으면 null.
///
/// 명세 없음: Figma에 마감일 달력 시안이 없어 공연 생성의 날짜 시트(`PerformDateSheet`)와 같은 모양으로 만들었다.
/// [today]보다 이전 날짜와 [lastDate](공연 날짜, 미정이면 null) 이후 날짜는 고를 수 없다.
/// 공연 기능의 날짜 시트는 다른 기능에서 import할 수 없어 따로 둔다. 공용 달력으로 합치는 것은 후속 작업이다.
Future<DateTime?> showRecruitDeadlineSheet(
  BuildContext context, {
  required DateTime today,
  DateTime? lastDate,
  DateTime? initialDate,
}) => showAppBottomSheet<DateTime>(
  context,
  horizontalPadding: AppSpacing.x1,
  scrollable: true,
  builder: (_) => RecruitDeadlineSheet(
    today: today,
    lastDate: lastDate,
    initialDate: initialDate,
  ),
);

class RecruitDeadlineSheet extends StatefulWidget {
  const RecruitDeadlineSheet({
    super.key,
    required this.today,
    this.lastDate,
    this.initialDate,
  });

  final DateTime today;
  final DateTime? lastDate;
  final DateTime? initialDate;

  static const previousMonthKey = ValueKey('recruitDeadline_previousMonth');
  static const nextMonthKey = ValueKey('recruitDeadline_nextMonth');
  static const confirmKey = ValueKey('recruitDeadline_confirm');
  static ValueKey<String> dayKey(DateTime date) =>
      ValueKey('recruitDeadline_day_${date.year}-${date.month}-${date.day}');

  @override
  State<RecruitDeadlineSheet> createState() => _RecruitDeadlineSheetState();
}

class _RecruitDeadlineSheetState extends State<RecruitDeadlineSheet> {
  static const _weekdays = ['일', '월', '화', '수', '목', '금', '토'];

  late final DateTime _today = _dateOnly(widget.today);
  late final DateTime? _last = switch (widget.lastDate) {
    final date? => _dateOnly(date),
    null => null,
  };
  late DateTime? _selected = switch (widget.initialDate) {
    final date? when _selectable(_dateOnly(date)) => _dateOnly(date),
    _ => null,
  };
  late DateTime _month = _monthOf(_selected ?? _today);
  bool _confirmed = false;

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static DateTime _monthOf(DateTime value) => DateTime(value.year, value.month);

  bool _selectable(DateTime date) =>
      !date.isBefore(_today) && (_last == null || !date.isAfter(_last));

  bool get _canGoBack => _month.isAfter(_monthOf(_today));

  bool get _canGoForward => _last == null || _month.isBefore(_monthOf(_last));

  void _moveMonth(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  /// 일요일부터 시작하는 주 단위 칸. 이번 달이 아닌 자리는 null.
  List<List<DateTime?>> _weeks() {
    final leading = _month.weekday % DateTime.daysPerWeek; // 일요일 = 0
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    final cells = <DateTime?>[
      for (var i = 0; i < leading; i++) null,
      for (var day = 1; day <= days; day++)
        DateTime(_month.year, _month.month, day),
    ];
    while (cells.length % DateTime.daysPerWeek != 0) {
      cells.add(null);
    }
    return [
      for (var i = 0; i < cells.length; i += DateTime.daysPerWeek)
        cells.sublist(i, i + DateTime.daysPerWeek),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final selected = _selected;

    Widget monthButton(
      Key key,
      Widget icon,
      String tooltip, {
      required int delta,
      required bool enabled,
    }) => IconButton(
      style: ButtonStyle(overlayColor: noPressOverlay),
      key: key,
      onPressed: enabled ? () => _moveMonth(delta) : null,
      tooltip: tooltip,
      icon: icon,
      color: colors.labelNormal,
      disabledColor: colors.labelAssistive,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x4,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.x4),
          child: AppModalHeader(title: '공고 마감일'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x4),
          child: Row(
            children: [
              monthButton(
                RecruitDeadlineSheet.previousMonthKey,
                const AppIcon(AppIcons.arrowBack),
                '이전 달',
                delta: -1,
                enabled: _canGoBack,
              ),
              Expanded(
                child: Text(
                  '${_month.year}년 ${_month.month}월',
                  textAlign: TextAlign.center,
                  style: textStyles.title2Bold.copyWith(
                    color: colors.labelNormal,
                  ),
                ),
              ),
              monthButton(
                RecruitDeadlineSheet.nextMonthKey,
                // 다음 달은 이전 달 화살표를 좌우로 뒤집어 쓴다.
                Transform.flip(
                  flipX: true,
                  child: const AppIcon(AppIcons.arrowBack),
                ),
                '다음 달',
                delta: 1,
                enabled: _canGoForward,
              ),
            ],
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CalendarWeekRow(
              padding: EdgeInsets.zero,
              days: [
                for (final weekday in _weekdays)
                  SizedBox(
                    width: CalendarDayCell.size,
                    child: Text(
                      weekday,
                      textAlign: TextAlign.center,
                      style: textStyles.caption1Regular.copyWith(
                        color: colors.labelAlternative,
                      ),
                    ),
                  ),
              ],
            ),
            for (final week in _weeks())
              CalendarWeekRow(
                padding: EdgeInsets.zero,
                days: [
                  for (final date in week)
                    if (date == null)
                      const CalendarDayCell.empty()
                    else
                      CalendarDayCell(
                        key: RecruitDeadlineSheet.dayKey(date),
                        date: '${date.day}',
                        today: date == _today,
                        selected: date == selected,
                        onTap: _selectable(date)
                            ? () => setState(() => _selected = date)
                            : null,
                      ),
                ],
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x4),
          child: SizedBox(
            width: double.infinity,
            child: AppButton(
              key: RecruitDeadlineSheet.confirmKey,
              label: '선택 완료',
              onPressed: selected == null
                  ? null
                  : () {
                      // 연타로 시트 아래 화면까지 닫지 않게 한 번만 돌려준다.
                      if (_confirmed) return;
                      _confirmed = true;
                      Navigator.of(context).pop(selected);
                    },
            ),
          ),
        ),
      ],
    );
  }
}
