import 'package:flutter/material.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/message/invitation_card.dart';
import '../../../../shared/widgets/message/join_result_card.dart';
import '../../models/inquiry_decision.dart';

/// Figma 1539:8765 / 1548:8410·8501·8580. 권한 판단은 저장소에서 다시 한다.
class InquiryDecisionPanel extends StatelessWidget {
  const InquiryDecisionPanel({
    super.key,
    required this.decision,
    required this.applicantName,
    required this.canDecide,
    required this.onDecision,
    required this.onOpenConcert,
    required this.onBrowseRecruitments,
    this.busy = false,
  });

  final InquiryDecision decision;
  final String applicantName;
  final bool canDecide;
  final bool busy;
  final ValueChanged<InquiryDecision> onDecision;
  final VoidCallback? onOpenConcert;
  final VoidCallback onBrowseRecruitments;

  String _withParticle(String vowel, String consonant) {
    final last = applicantName.runes.last;
    final hasFinal =
        last >= 0xAC00 && last <= 0xD7A3 && (last - 0xAC00) % 28 != 0;
    return '$applicantName${hasFinal ? consonant : vowel}';
  }

  @override
  Widget build(BuildContext context) => switch (decision) {
    InquiryDecision.pending when canDecide => InvitationCard(
      key: const ValueKey('inquiry_decision_actions'),
      title: '${_withParticle('와', '과')} 함께 공연할까요?',
      declineLabel: '거절하기',
      acceptLabel: '함께 공연하기',
      onDecline: busy ? null : () => onDecision(InquiryDecision.rejected),
      onAccept: busy ? null : () => _confirm(context),
    ),
    InquiryDecision.pending => const SizedBox.shrink(),
    InquiryDecision.accepted => JoinResultCard(
      key: const ValueKey('inquiry_accepted'),
      title: '${_withParticle('가', '이')} 합류했어요!',
      message: '합동 공연 페이지에서 일정을 등록해보세요!',
      actionLabel: '합동 공연 페이지 가기',
      onAction: onOpenConcert,
    ),
    InquiryDecision.rejected => LayoutBuilder(
      builder: (context, constraints) => JoinResultCard(
        key: const ValueKey('inquiry_rejected'),
        // 좁은 폰에서 마지막 '요' 한 글자가 떨어지지 않도록 절 단위로 줄바꿈한다.
        title: constraints.maxWidth < 320
            ? '이번 공연은\n함께하지 못하게 됐어요'
            : '이번 공연은 함께하지 못하게 됐어요',
        message: '다른 공고에서 잘 맞는 팀을 찾아보세요.',
        actionLabel: '다른 공고 둘러보기',
        onAction: onBrowseRecruitments,
      ),
    ),
  };

  Future<void> _confirm(BuildContext context) async {
    final confirmed = await showAppBottomSheet<bool>(
      context,
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.x4,
        children: [
          AppModalHeader(
            title: '${_withParticle('를', '을')} 합동 공연 페이지에 초대해요.',
            subtitle: '참여 밴드와 라인업에 추가돼요.\n대표자 채팅에서 이야기 나눌 수 있어요.',
          ),
          Row(
            spacing: AppSpacing.x2,
            children: [
              Expanded(
                child: AppButton(
                  key: const ValueKey('inquiry_invitation_cancel'),
                  label: '닫기',
                  variant: AppButtonVariant.weak,
                  onPressed: () => Navigator.of(sheetContext).pop(false),
                ),
              ),
              Expanded(
                child: AppButton(
                  key: const ValueKey('inquiry_invitation_confirm'),
                  label: '초대하기',
                  onPressed: () => Navigator.of(sheetContext).pop(true),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    // 방·세션 전환으로 이 패널이 제거되면 열린 시트의 결과를 적용하지 않는다.
    if (context.mounted && confirmed == true) {
      onDecision(InquiryDecision.accepted);
    }
  }
}
