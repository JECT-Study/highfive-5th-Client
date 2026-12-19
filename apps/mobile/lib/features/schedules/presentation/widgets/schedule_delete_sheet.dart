import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../models/concert_schedule.dart';
import 'schedule_labels.dart';

/// 일정 삭제 확인 시트 (Figma 1702:15553). 삭제하기면 true, 취소하거나 닫으면 false.
Future<bool> showScheduleDeleteSheet(
  BuildContext context, {
  required ConcertSchedule schedule,
}) async =>
    await showAppBottomSheet<bool>(
      context,
      scrollable: true,
      builder: (_) => ScheduleDeleteSheet(schedule: schedule),
    ) ??
    false;

class ScheduleDeleteSheet extends StatefulWidget {
  const ScheduleDeleteSheet({super.key, required this.schedule});

  final ConcertSchedule schedule;

  static const cancelKey = ValueKey('scheduleDelete_cancel');
  static const confirmKey = ValueKey('scheduleDelete_confirm');

  @override
  State<ScheduleDeleteSheet> createState() => _ScheduleDeleteSheetState();
}

class _ScheduleDeleteSheetState extends State<ScheduleDeleteSheet> {
  bool _closed = false;

  /// 연타로 시트 아래 화면까지 닫지 않게 한 번만 돌려준다.
  void _close(bool confirmed) {
    if (_closed) return;
    _closed = true;
    Navigator.of(context).pop(confirmed);
  }

  @override
  Widget build(BuildContext context) {
    final schedule = widget.schedule;
    final colors = context.colors;
    final textStyles = context.textStyles;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x5,
      children: [
        Column(
          spacing: AppSpacing.x2,
          children: [
            const AppModalHeader(title: '일정을 삭제할까요?', centered: true),
            Text(
              '${monthDayLabel(schedule.date)} ${schedule.title}',
              textAlign: TextAlign.center,
              style: textStyles.body1SemiBold.copyWith(
                color: colors.labelNeutral,
              ),
            ),
            Text(
              schedule.visibility == ScheduleVisibility.all
                  ? '삭제하면 참여 팀 모두의 일정에서 사라져요.'
                  : '삭제하면 우리 팀 일정에서 사라져요.',
              textAlign: TextAlign.center,
              style: textStyles.body1Regular.copyWith(
                color: colors.labelAlternative,
              ),
            ),
          ],
        ),
        Row(
          spacing: AppSpacing.x2,
          children: [
            Expanded(
              child: AppButton(
                key: ScheduleDeleteSheet.cancelKey,
                label: '취소',
                variant: AppButtonVariant.weak,
                onPressed: () => _close(false),
              ),
            ),
            Expanded(
              child: AppButton(
                key: ScheduleDeleteSheet.confirmKey,
                label: '삭제하기',
                variant: AppButtonVariant.danger,
                onPressed: () => _close(true),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
