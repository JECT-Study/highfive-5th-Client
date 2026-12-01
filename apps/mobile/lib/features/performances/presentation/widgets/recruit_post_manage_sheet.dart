import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';

/// 공고 관리 시트에서 고른 것.
enum RecruitPostManageChoice { edit, close, delete }

/// "공고 관리" 시트 (Figma `공고관리-메뉴 탭` 1330:3818). 그냥 닫으면 null.
/// 마감된 공고([closed])는 수정·마감을 누를 수 없고 삭제만 된다 (서버 `RECRUIT_004`).
Future<RecruitPostManageChoice?> showRecruitPostManageSheet(
  BuildContext context, {
  required String concertTitle,
  required bool closed,
}) => showAppBottomSheet<RecruitPostManageChoice>(
  context,
  builder: (_) =>
      RecruitPostManageSheet(concertTitle: concertTitle, closed: closed),
);

class RecruitPostManageSheet extends StatelessWidget {
  const RecruitPostManageSheet({
    super.key,
    required this.concertTitle,
    required this.closed,
  });

  final String concertTitle;
  final bool closed;

  static ValueKey<String> choiceKey(RecruitPostManageChoice choice) =>
      ValueKey('recruitPostManage_${choice.name}');

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;

    Widget row(RecruitPostManageChoice choice, String label, {Color? color}) {
      final enabled = !closed || choice == RecruitPostManageChoice.delete;
      return InkWell(
        key: choiceKey(choice),
        onTap: enabled ? () => Navigator.of(context).pop(choice) : null,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: colors.lineAlternative)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.x3_5),
            child: Text(
              label,
              style: textStyles.body1SemiBold.copyWith(
                color: enabled
                    ? color ?? colors.labelNormal
                    : colors.labelDisable,
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x4,
      children: [
        Text(
          '공고 관리',
          style: textStyles.title2Bold.copyWith(color: colors.labelNormal),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.backgroundAlternative,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.x4),
            child: Text(
              concertTitle,
              style: textStyles.body1SemiBold.copyWith(
                color: colors.labelNormal,
              ),
            ),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            row(RecruitPostManageChoice.edit, '공고 수정'),
            row(RecruitPostManageChoice.close, '모집 마감'),
            row(
              RecruitPostManageChoice.delete,
              '공고 삭제',
              color: colors.statusDestructive,
            ),
          ],
        ),
      ],
    );
  }
}
