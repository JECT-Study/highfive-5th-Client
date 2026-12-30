import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/show/calendar_day_cell.dart';
import '../../../../shared/widgets/show/calendar_week_row.dart';
import 'schedule_labels.dart';

/// 일정 날짜를 고르는 달력 시트. 고른 날짜(시각 없음)를 돌려주고, 그냥 닫으면 null.
///
/// QA `Date and time - Pickers` 3216:57205: 달 글자와 둥근 이전·다음 버튼, 월요일부터 시작, 일정이 있는 날의 점,
/// `10.28 (수) 선택` 버튼.
/// [allowsPastDates]가 false면(등록) 오늘 이전 날짜를 누를 수 없다. 수정은 지난 일정도 고칠 수 있게 제한을 두지 않는다.
/// 다른 기능의 날짜 시트는 import할 수 없어 따로 둔다. 공용 달력으로 합치는 것은 후속 작업이다.
Future<DateTime?> showScheduleDateSheet(
  BuildContext context, {
  required DateTime today,
  DateTime? initialDate,
  bool allowsPastDates = true,
  Future<Set<DateTime>> Function(DateTime month)? scheduledDays,
}) => showAppBottomSheet<DateTime>(
  context,
  horizontalPadding: AppSpacing.x1,
  scrollable: true,
  builder: (_) => ScheduleDateSheet(
    today: today,
    initialDate: initialDate,
    allowsPastDates: allowsPastDates,
    scheduledDays: scheduledDays,
  ),
);

class ScheduleDateSheet extends StatefulWidget {
  const ScheduleDateSheet({
    super.key,
    required this.today,
    this.initialDate,
    this.allowsPastDates = true,
    this.scheduledDays,
  });

  final DateTime today;
  final DateTime? initialDate;
  final bool allowsPastDates;

  /// 달마다 이미 일정이 있는 날을 읽는다. null이면 점을 찍지 않는다.
  final Future<Set<DateTime>> Function(DateTime month)? scheduledDays;

  static const previousMonthKey = ValueKey('scheduleDate_previousMonth');
  static const nextMonthKey = ValueKey('scheduleDate_nextMonth');
  static const confirmKey = ValueKey('scheduleDate_confirm');
  static ValueKey<String> dayKey(DateTime date) =>
      ValueKey('scheduleDate_day_${date.year}-${date.month}-${date.day}');

  @override
  State<ScheduleDateSheet> createState() => _ScheduleDateSheetState();
}

class _ScheduleDateSheetState extends State<ScheduleDateSheet> {
  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  /// 달마다 한 번만 읽는다. 앞뒤로 옮겨도 다시 읽지 않는다.
  final _marked = <DateTime, Future<Set<DateTime>>>{};

  late final DateTime _today = _dateOnly(widget.today);
  late DateTime? _selected = switch (widget.initialDate) {
    final date? when _selectable(_dateOnly(date)) => _dateOnly(date),
    _ => null,
  };
  late DateTime _month = DateTime(
    (_selected ?? _today).year,
    (_selected ?? _today).month,
  );
  bool _confirmed = false;

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  bool _selectable(DateTime date) =>
      widget.allowsPastDates || !date.isBefore(_today);

  bool get _canGoBack =>
      widget.allowsPastDates ||
      _month.isAfter(DateTime(_today.year, _today.month));

  void _moveMonth(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  static String _two(int value) => value.toString().padLeft(2, '0');

  /// 월요일부터 시작하는 주 단위 칸. 이번 달이 아닌 자리는 null.
  List<List<DateTime?>> _weeks() {
    final leading = _month.weekday - DateTime.monday; // 월요일 = 0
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
    final load = widget.scheduledDays;
    final marked = load == null
        ? null
        : _marked.putIfAbsent(_month, () => load(_month));

    // QA: 달 글자 오른쪽에 둥근 이전·다음 버튼.
    Widget arrow(Key key, {required bool previous}) => Material(
      color: colors.backgroundAlternative,
      shape: const CircleBorder(),
      child: AppIconButton(
        key: key,
        tooltip: previous ? '이전 달' : '다음 달',
        icon: RotatedBox(
          quarterTurns: previous ? 0 : 2,
          child: const AppIcon(AppIcons.arrowBack),
        ),
        onPressed: previous && !_canGoBack
            ? null
            : () => _moveMonth(previous ? -1 : 1),
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x4,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x4),
          child: Row(
            spacing: AppSpacing.x2_5,
            children: [
              Expanded(
                child: Text(
                  '${_month.year}년 ${_month.month}월',
                  style: textStyles.title1Bold.copyWith(
                    color: colors.labelNormal,
                  ),
                ),
              ),
              arrow(ScheduleDateSheet.previousMonthKey, previous: true),
              arrow(ScheduleDateSheet.nextMonthKey, previous: false),
            ],
          ),
        ),
        FutureBuilder<Set<DateTime>>(
          future: marked,
          builder: (context, snapshot) {
            final days = snapshot.data ?? const <DateTime>{};
            return Column(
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
                            key: ScheduleDateSheet.dayKey(date),
                            date: '${date.day}',
                            today: date == _today,
                            selected: date == selected,
                            marked: days.contains(date),
                            onTap: _selectable(date)
                                ? () => setState(() => _selected = date)
                                : null,
                          ),
                    ],
                  ),
              ],
            );
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x4),
          child: SizedBox(
            width: double.infinity,
            child: AppButton(
              key: ScheduleDateSheet.confirmKey,
              label: selected == null
                  ? '날짜를 골라 주세요'
                  : '${_two(selected.month)}.${_two(selected.day)} '
                        '(${weekdayLabel(selected)}) 선택',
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
