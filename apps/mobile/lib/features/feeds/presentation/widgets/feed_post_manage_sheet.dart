import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../models/feed_post.dart';

/// 글 관리 시트에서 고른 것.
enum FeedPostManageChoice { notice, edit, delete }

/// 내 글의 더보기 시트 (Figma 3104:58686): 공지로 올리기·수정·삭제·취소. 그냥 닫으면 null.
/// 공지 줄은 공연 대표자([canNotice])에게만 보이고, 이미 공지인 글([isNotice])은 "공지 내리기"다.
Future<FeedPostManageChoice?> showFeedPostManageSheet(
  BuildContext context, {
  required bool canNotice,
  required bool isNotice,
}) => showAppBottomSheet<FeedPostManageChoice>(
  context,
  scrollable: true,
  builder: (_) => FeedPostManageSheet(canNotice: canNotice, isNotice: isNotice),
);

/// 내 글 관리: 시트 (Figma 1372:5666) → 공지 전환, 수정 화면, 삭제 확인.
/// 피드 카드의 더보기와 글 상세의 더보기가 같이 쓴다. 요청은 [onSetNotice]·[onDelete]로 ViewModel에 보낸다.
Future<void> manageFeedPost(
  BuildContext context, {
  required FeedPost post,
  required bool isHostLeader,
  required Future<void> Function(int feedId)? onEditPost,
  required Future<void> Function(bool notice) onSetNotice,
  required Future<void> Function() onDelete,
}) async {
  final choice = await showFeedPostManageSheet(
    context,
    canNotice: isHostLeader,
    isNotice: post.isNotice,
  );
  if (!context.mounted || choice == null) return;
  switch (choice) {
    case FeedPostManageChoice.notice:
      await onSetNotice(!post.isNotice);
    case FeedPostManageChoice.edit:
      await onEditPost?.call(post.feedId);
    case FeedPostManageChoice.delete:
      // 글 삭제 확인 Figma가 없어 댓글 삭제 팝업(2655:70870)과 같은 모양으로 묻는다.
      if (await showAppDialog(
        context,
        title: '글을 삭제할까요?',
        message: '댓글과 하트도 함께 지워지고 되돌릴 수 없어요.',
        cancelLabel: '취소',
        confirmLabel: '삭제',
        destructive: true,
      )) {
        await onDelete();
      }
  }
}

/// 내 댓글 더보기 (Figma 2655:70834 삭제 시트 → 2655:70870 확인 팝업). 지우기로 했으면 true.
Future<bool> confirmFeedCommentDelete(BuildContext context) async {
  final picked = await showAppBottomSheet<bool>(
    context,
    scrollable: true,
    builder: (context) => _ChoiceSheet(
      rows: [
        _SheetRow(
          key: FeedPostManageSheet.commentDeleteKey,
          icon: AppIcons.trash,
          label: '삭제',
          destructive: true,
          onTap: () => Navigator.of(context).pop(true),
        ),
      ],
    ),
  );
  if (picked != true || !context.mounted) return false;
  return showAppDialog(
    context,
    title: '댓글을 삭제할까요?',
    message: '삭제한 댓글은 되돌릴 수 없어요.',
    cancelLabel: '취소',
    confirmLabel: '삭제',
    destructive: true,
  );
}

/// 다른 사람 글·댓글 더보기: 신고하기. 신고 API가 아직 없어 안내만 한다 (docs/api/concert-feed.md).
Future<void> reportFeedContent(BuildContext context) async {
  final picked = await showAppBottomSheet<bool>(
    context,
    scrollable: true,
    builder: (context) => _ChoiceSheet(
      rows: [
        _SheetRow(
          key: FeedPostManageSheet.reportKey,
          // Figma 3104:59115: 신고 아이콘 + 흰 글자.
          icon: AppIcons.report,
          label: '신고하기',
          onTap: () => Navigator.of(context).pop(true),
        ),
      ],
    ),
  );
  if (picked == true && context.mounted) {
    showAppToast(context, '신고는 준비 중이에요.');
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
  static const commentDeleteKey = ValueKey('feedPostManage_commentDelete');
  static const reportKey = ValueKey('feedPostManage_report');

  @override
  Widget build(BuildContext context) {
    _SheetRow row(
      FeedPostManageChoice choice,
      AppIcons icon,
      String label, {
      bool destructive = false,
    }) => _SheetRow(
      key: choiceKey(choice),
      icon: icon,
      label: label,
      destructive: destructive,
      onTap: () => Navigator.of(context).pop(choice),
    );

    return _ChoiceSheet(
      rows: [
        if (canNotice)
          row(
            FeedPostManageChoice.notice,
            AppIcons.megaphone,
            isNotice ? '공지 내리기' : '공지로 올리기',
          ),
        row(FeedPostManageChoice.edit, AppIcons.write, '수정'),
        // Figma 3104:58686: 글 시트의 삭제는 흰 글자다 (뒤에 확인 팝업이 있다). 댓글 시트는 빨간 글자.
        row(FeedPostManageChoice.delete, AppIcons.trash, '삭제'),
      ],
    );
  }
}

/// 줄 목록과 아래 취소 버튼. 줄 사이 10, 선 없음 (Figma 3104:58686).
class _ChoiceSheet extends StatelessWidget {
  const _ChoiceSheet({required this.rows});

  final List<_SheetRow> rows;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x4,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.x2_5,
          children: rows,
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

/// 시트 한 줄 (Figma ListRow): 높이 44, (있으면) 아이콘 20 + Title/2(SB) 글자.
/// 댓글 삭제처럼 [destructive]면 빨간색이다 (Figma 3104:58989).
class _SheetRow extends StatelessWidget {
  const _SheetRow({
    super.key,
    this.icon,
    required this.label,
    this.destructive = false,
    required this.onTap,
  });

  final AppIcons? icon;
  final String label;
  final bool destructive;
  final VoidCallback onTap;

  static const _height = 44.0; // Figma: ListRow 높이
  static const _iconSize = 20.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final color = destructive ? colors.statusDestructive : colors.labelNormal;
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: _height,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x1_5),
          child: Row(
            spacing: AppSpacing.x2_5,
            children: [
              if (icon case final icon?)
                AppIcon(icon, size: _iconSize, color: color),
              Text(
                label,
                style: context.textStyles.title2SemiBold.copyWith(color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
