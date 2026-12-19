import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_component_tokens.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'app_bottom_sheet.dart';
import 'app_button.dart';

/// 서버의 시각은 24시간제다. 기기의 언어·시간대와 무관하게 분까지 그대로 표시한다.
String appTimeLabel(TimeOfDay time) =>
    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

/// 자유 입력 없이 분 단위로 고른다. 시트를 닫은 경우 기존 값을 유지한다.
Future<TimeOfDay?> showAppTimeSheet(
  BuildContext context, {
  required String title,
  required TimeOfDay initialTime,
}) {
  FocusScope.of(context).unfocus();
  return showAppBottomSheet<TimeOfDay>(
    context,
    backgroundColor: context.colors.raisedSurface,
    scrollable: true,
    builder: (_) => _TimeSheet(title: title, initialTime: initialTime),
  );
}

class _TimeSheet extends StatefulWidget {
  const _TimeSheet({required this.title, required this.initialTime});

  final String title;
  final TimeOfDay initialTime;

  @override
  State<_TimeSheet> createState() => _TimeSheetState();
}

class _TimeSheetState extends State<_TimeSheet> {
  late final _hour = FixedExtentScrollController(
    initialItem: widget.initialTime.hour,
  );
  late final _minute = FixedExtentScrollController(
    initialItem: widget.initialTime.minute,
  );
  late TimeOfDay _selected = widget.initialTime;
  bool _confirmed = false;

  @override
  void dispose() {
    _hour.dispose();
    _minute.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const extent = AppListRowTokens.height;
    final colors = context.colors;
    final style = context.textStyles.title1Bold.copyWith(
      color: colors.labelNormal,
    );

    Widget wheel({required bool hour}) => Expanded(
      child: Semantics(
        label: hour ? '시' : '분',
        child: CupertinoPicker(
          key: ValueKey(hour ? 'appTime_hour' : 'appTime_minute'),
          itemExtent: extent,
          looping: true,
          scrollController: hour ? _hour : _minute,
          selectionOverlay: null,
          onSelectedItemChanged: (value) => setState(() {
            _selected = hour
                ? _selected.replacing(hour: value)
                : _selected.replacing(minute: value);
          }),
          children: [
            for (
              int i = 0;
              i < (hour ? TimeOfDay.hoursPerDay : TimeOfDay.minutesPerHour);
              i++
            )
              Center(child: Text(i.toString().padLeft(2, '0'), style: style)),
          ],
        ),
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.x4,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppModalHeader(title: widget.title),
        SizedBox(
          height: extent * 5,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                height: extent,
                decoration: BoxDecoration(
                  color: colors.fillStrong,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
              ),
              Row(
                children: [
                  wheel(hour: true),
                  Text(':', style: style),
                  wheel(hour: false),
                ],
              ),
            ],
          ),
        ),
        AppButton(
          key: const ValueKey('appTime_confirm'),
          label: '${appTimeLabel(_selected)} 선택',
          onPressed: () {
            if (_confirmed) return;
            _confirmed = true;
            Navigator.of(context).pop(_selected);
          },
        ),
      ],
    );
  }
}
