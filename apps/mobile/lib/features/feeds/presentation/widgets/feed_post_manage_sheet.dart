import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../models/feed_post.dart';
import '../view_models/feed_list_view_model.dart';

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

/// 내 글 관리: 시트 (Figma 1372:5666) → 공지 전환, 수정 화면, 삭제 확인.
/// 피드 카드의 더보기와 내 공지 줄(글 상세가 생기기 전까지)이 같이 쓴다.
Future<void> manageFeedPost(
  BuildContext context,
  WidgetRef ref, {
  required FeedPost post,
  required bool isHostLeader,
  required Future<void> Function(int feedId)? onEditPost,
}) async {
  final notifier = ref.read(feedListProvider(post.concertId).notifier);
  final choice = await showFeedPostManageSheet(
    context,
    canNotice: isHostLeader,
    isNotice: post.isNotice,
  );
  if (!context.mounted || choice == null) return;
  switch (choice) {
    case FeedPostManageChoice.notice:
      await notifier.setNotice(post, notice: !post.isNotice);
    case FeedPostManageChoice.edit:
      await onEditPost?.call(post.feedId);
    case FeedPostManageChoice.delete:
      // 삭제 확인 Figma가 없어 공용 팝업을 쓴다 (docs/api/concert-feed.md).
      if (await showAppDialog(
        context,
        title: '글을 삭제할까요?',
        message: '댓글과 하트도 함께 지워지고 되돌릴 수 없어요.',
        cancelLabel: '취소',
        confirmLabel: '삭제하기',
        destructive: true,
      )) {
        await notifier.delete(post);
      }
  }
}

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
