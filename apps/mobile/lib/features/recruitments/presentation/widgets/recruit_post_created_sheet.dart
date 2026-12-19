import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';

/// 공고를 올린 뒤 고르는 다음 행동.
enum RecruitPostCreatedAction { viewRecruitments, backToConcert }

/// "모집 공고를 올렸어요" 시트 (Figma `모집공고-공고 올리기->업로드완료` 1770:19893).
/// 그냥 닫으면(바깥 누르기·끌어내리기) 공연 페이지로 돌아가는 것으로 본다.
Future<RecruitPostCreatedAction> showRecruitPostCreatedSheet(
  BuildContext context,
) async =>
    await showAppBottomSheet<RecruitPostCreatedAction>(
      context,
      // 저장 직후 키보드가 내려가는 동안에도 마지막 선택지까지 닿게 한다.
      scrollable: true,
      builder: (_) => const RecruitPostCreatedSheet(),
    ) ??
    RecruitPostCreatedAction.backToConcert;

class RecruitPostCreatedSheet extends StatelessWidget {
  const RecruitPostCreatedSheet({super.key});

  static const viewRecruitmentsKey = ValueKey('recruitPostCreated_view');
  static const backKey = ValueKey('recruitPostCreated_back');

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    void close(RecruitPostCreatedAction action) =>
        Navigator.of(context).pop(action);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x4,
      children: [
        const Center(child: AppIcon(AppIcons.checkCircleLarge, size: 60)),
        const AppModalHeader(
          title: '모집 공고를 올렸어요',
          subtitle: '팀 모집에서 공고가 보여요.\n관심 있는 팀이 문의하면 알림으로 알려드려요.',
          centered: true,
        ),
        AppButton(
          key: viewRecruitmentsKey,
          label: '팀 모집에서 보기',
          onPressed: () => close(RecruitPostCreatedAction.viewRecruitments),
        ),
        Center(
          child: InkWell(
            key: backKey,
            onTap: () => close(RecruitPostCreatedAction.backToConcert),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.x1),
              child: Text(
                '공연 페이지로 돌아가기',
                style: context.textStyles.body1Medium.copyWith(
                  color: colors.labelAlternative,
                  decoration: TextDecoration.underline,
                  decorationColor: colors.labelAlternative,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
