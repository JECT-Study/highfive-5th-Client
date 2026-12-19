import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_component_tokens.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_list_row.dart';
import '../../models/concert_schedule.dart';

/// 시작·끝 시각을 고르는 시트 (Figma 일정등록 `19:00 ⌄`). 30분 단위로 고른다.
///
/// 명세 없음: 시각 목록 시안이 없어 목록 줄로 만들었다. 시간은 선택 항목이라 맨 위 "선택 안 함"으로 지울 수 있다.
/// 고르면 `(시각,)`, 선택 안 함이면 `(null,)`, 그냥 닫으면 null을 돌려준다.
Future<(ScheduleTime?,)?> showScheduleTimeSheet(
  BuildContext context, {
  required String title,
  ScheduleTime? selected,
}) => showAppBottomSheet<(ScheduleTime?,)>(
  context,
  builder: (_) => Flexible(
    child: ScheduleTimeSheet(title: title, selected: selected),
  ),
);

class ScheduleTimeSheet extends StatefulWidget {
  const ScheduleTimeSheet({super.key, required this.title, this.selected});

  final String title;
  final ScheduleTime? selected;

  /// 하루의 30분 단위 시각.
  static final times = [
    for (var hour = 0; hour < 24; hour++)
      for (final minute in const [0, 30]) ScheduleTime(hour, minute),
  ];

  /// 처음 열면 보이는 시각 (고른 값이 없을 때). 합주는 보통 저녁이라 18:00 근처를 보인다.
  static const _defaultTime = ScheduleTime(18, 0);

  /// 목록 높이. 시트가 화면을 덮지 않게 7줄쯤만 보인다.
  static const _listHeight = AppListRowTokens.height * 7;

  static const clearKey = ValueKey('scheduleTime_clear');
  static ValueKey<String> timeKey(ScheduleTime time) =>
      ValueKey('scheduleTime_${time.label}');

  @override
  State<ScheduleTimeSheet> createState() => _ScheduleTimeSheetState();
}

class _ScheduleTimeSheetState extends State<ScheduleTimeSheet> {
  late final _scroll = ScrollController(
    initialScrollOffset:
        // "선택 안 함" 한 줄 뒤에서, 고른 시각이 두 번째 줄에 오게 한다.
        ScheduleTimeSheet.times.indexOf(
          _nearest(widget.selected ?? ScheduleTimeSheet._defaultTime),
        ) *
        AppListRowTokens.height,
  );
  bool _picked = false;

  /// 30분 단위가 아닌 시각(서버 값 등)은 가장 가까운 앞 칸으로 맞춰 스크롤한다.
  static ScheduleTime _nearest(ScheduleTime time) =>
      ScheduleTime(time.hour, time.minute < 30 ? 0 : 30);

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _pick(ScheduleTime? time) {
    // 연타로 시트 아래 화면까지 닫지 않게 한 번만 돌려준다.
    if (_picked) return;
    _picked = true;
    Navigator.of(context).pop((time,));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final selected = widget.selected;
    Widget? check(bool on) =>
        on ? AppIcon(AppIcons.check, color: colors.labelNormal) : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x2,
      children: [
        AppModalHeader(title: widget.title),
        // 좁은 화면에서도 헤더를 남기고 목록만 가능한 높이까지 줄인다.
        Flexible(
          child: SizedBox(
            height: ScheduleTimeSheet._listHeight,
            child: ListView(
              controller: _scroll,
              itemExtent: AppListRowTokens.height,
              children: [
                AppListRow(
                  key: ScheduleTimeSheet.clearKey,
                  title: '선택 안 함',
                  trailing: check(selected == null),
                  onTap: () => _pick(null),
                ),
                for (final time in ScheduleTimeSheet.times)
                  AppListRow(
                    key: ScheduleTimeSheet.timeKey(time),
                    title: time.label,
                    trailing: check(time == selected),
                    onTap: () => _pick(time),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
