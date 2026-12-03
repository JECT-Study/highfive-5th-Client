import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';

/// 글 관리 시트에서 고른 것.
enum FeedPostManageChoice { notice, edit, delete }

/// 내 글의 더보기 시트 (Figma 1372:5666): 공지로 올리기·수정·삭제·취소. 그냥 닫으면 null.
/// 공지 줄은 공연 대표자([canNotice])에게만 보이고, 이미 공지인 글([isNotice])은 "공지 내리기"다.
Future<FeedPostManageChoice?> showFeedPostManageSheet(
  BuildContext context, {
  required bool canNotice,
  required bool isNotice,
}) => showAppBottomSheet<FeedPostManageChoice>(
  context,
  builder: (_) => FeedPostManageSheet(canNotice: canNotice, isNotice: isNotice),
);

class FeedPostManageSheet extends StatelessWidget {
  const FeedPostManageSheet({
    super.key,
    required this.canNotice,
    required this.isNotice,
  });

  final bool canNotice;
  final bool isNotice;

  static ValueKey<String> choiceKey(FeedPostManageChoice choice) =>
      ValueKey('feedPostManage_${choice.name}');

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;

    Widget row(
      FeedPostManageChoice choice,
      AppIcons icon,
      String label, {
      required bool divider,
    }) => InkWell(
      key: choiceKey(choice),
      onTap: () => Navigator.of(context).pop(choice),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: divider
              ? Border(bottom: BorderSide(color: colors.lineAlternative))
              : null,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.x4),
          child: Row(
            spacing: AppSpacing.x2_5,
            children: [
              AppIcon(icon, size: 20, color: colors.labelNormal),
              Text(
                label,
                style: textStyles.body1Medium.copyWith(
                  color: colors.labelNormal,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x4,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (canNotice)
              row(
                FeedPostManageChoice.notice,
                AppIcons.megaphone,
                isNotice ? '공지 내리기' : '공지로 올리기',
                divider: true,
              ),
            row(FeedPostManageChoice.edit, AppIcons.write, '수정', divider: true),
            row(
              FeedPostManageChoice.delete,
              AppIcons.trash,
              '삭제',
              divider: false,
            ),
          ],
        ),
        AppButton(
          label: '취소',
          variant: AppButtonVariant.weak,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
