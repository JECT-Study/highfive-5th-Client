import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/show/show_confirm_popup.dart';
import '../../models/concert_access.dart';
import '../../models/concert_participant.dart';
import '../providers/concert_detail_providers.dart';
import '../providers/concert_management_providers.dart';
import '../view_models/concert_management_view_model.dart';
import 'concert_management_feedback.dart';
import 'concert_management_popup.dart';

class ConcertParticipantRemoveButton extends ConsumerWidget {
  const ConcertParticipantRemoveButton({
    super.key,
    required this.concertId,
    required this.participant,
  });

  final int concertId;
  final ConcertParticipant participant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teamName = participant.name.trim().isEmpty
        ? '이 팀'
        : participant.name.trim();
    final detail = ref.watch(concertDetailProvider(concertId)).asData?.value;
    if (detail == null ||
        participant.isHost ||
        !ConcertAccess(detail).canRemoveBand(participant.bandId)) {
      return const SizedBox.shrink();
    }
    final command = ref.watch(concertManagementViewModelProvider(concertId));
    if (command.removedBandIds.contains(participant.bandId)) {
      return const SizedBox.shrink();
    }
    final local = ref
        .watch(concertManagementRepositoryProvider)
        .usesLocalManagement(concertId);
    return AppIconButton(
      key: ValueKey('concert_remove_${participant.bandId}'),
      // 터치 영역은 프로필 안에 두고 빼기 표시만 오른쪽 위에 맞춘다.
      // Figma 편집 시안: 지름 16 원의 가운데가 아바타 오른쪽 끝 근처(x≈44)라 영역 밖으로 조금 그린다.
      icon: Align(
        alignment: Alignment.topRight,
        child: Transform.translate(
          offset: const Offset(AppSpacing.x1_5, 0),
          child: Container(
            width: AppSpacing.x4,
            height: AppSpacing.x4,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: context.colors.statusDestructive,
            ),
            alignment: Alignment.center,
            child: SizedBox(
              width: AppSpacing.x2_5,
              height: AppSpacing.x0_5,
              child: ColoredBox(color: context.colors.staticWhite),
            ),
          ),
        ),
      ),
      tooltip: local ? '$teamName 숨기기' : '$teamName 빼기',
      onPressed: command.submitting || command.deleted
          ? null
          : () async {
              final owner = ConcertManagementFeedback.ownerOf(context);
              final confirmed = await showConcertManagementPopup(
                context,
                ref,
                local
                    ? ShowConfirmPopup(
                        title: '$teamName${_objectParticle(teamName)} 숨길까요?',
                        message:
                            '로그아웃할 때까지 이 기기에서만 숨겨요.\n'
                            '공연 참여는 유지되고 알림은 가지 않아요.',
                        cancelLabel: '취소',
                        confirmLabel: '숨기기',
                        destructive: true,
                      )
                    : ConcertParticipantRemovePopup(
                        title:
                            '$teamName${_objectParticle(teamName)} 공연에서 뺄까요?',
                        teamName: teamName,
                      ),
              );
              if (!confirmed || !context.mounted) return;
              await ref
                  .read(concertManagementViewModelProvider(concertId).notifier)
                  .removeBand(participant.bandId, owner: owner);
            },
    );
  }
}

/// 팀 제거에 따라 함께 정리되는 항목을 보여 주는 Figma 팝업.
String _objectParticle(String value) {
  final lastRune = value.runes.last;
  final hasFinalConsonant =
      lastRune >= 0xac00 && lastRune <= 0xd7a3 && (lastRune - 0xac00) % 28 != 0;
  return hasFinalConsonant ? '을' : '를';
}

class ConcertParticipantRemovePopup extends StatelessWidget {
  const ConcertParticipantRemovePopup({
    super.key,
    required this.title,
    required this.teamName,
  });

  static const dialogWidth = 320.0;

  final String title;

  final String teamName;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    var closing = false;

    return StatefulBuilder(
      builder: (context, setState) {
        void close(bool confirmed) {
          if (closing || ModalRoute.of(context)?.isCurrent != true) return;
          setState(() => closing = true);
          Navigator.of(context).pop(confirmed);
        }

        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.x5,
            vertical: AppSpacing.x6,
          ),
          backgroundColor: colors.backgroundNormal,
          surfaceTintColor: colors.backgroundNormal,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.xxl),
          ),
          child: SizedBox(
            key: const ValueKey('concert-participant-remove-dialog-content'),
            width: dialogWidth,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.x4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.x2,
                children: [
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: AppSpacing.x3,
                        children: [
                          Text(
                            title,
                            textAlign: TextAlign.center,
                            style: textStyles.title1Bold.copyWith(
                              color: colors.infoForeground,
                            ),
                          ),
                          Text(
                            '빼면 아래 내용이 함께 정리돼요.',
                            key: const ValueKey(
                              'concert-participant-remove-summary',
                            ),
                            textAlign: TextAlign.center,
                            style: textStyles.body1Regular.copyWith(
                              color: colors.labelAlternative,
                            ),
                          ),
                          Container(
                            key: const ValueKey(
                              'concert-participant-remove-impact-card',
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.x3,
                              vertical: AppSpacing.x2_5,
                            ),
                            decoration: BoxDecoration(
                              color: colors.fillStrong,
                              borderRadius: BorderRadius.circular(AppRadius.md),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: AppSpacing.x0_5,
                              children: [
                                for (final detail in [
                                  '라인업과 셋리스트에서 빠져요',
                                  '공연 대표자 채팅방에서 나가요',
                                  '나를 제외한 $teamName 멤버 모두에게\n알림이 가요',
                                ])
                                  Text(
                                    detail,
                                    style: textStyles.caption1Regular.copyWith(
                                      color: colors.labelAlternative,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Row(
                    spacing: AppSpacing.x2,
                    children: [
                      Expanded(
                        child: AppButton(
                          label: '취소',
                          variant: AppButtonVariant.weak,
                          size: AppButtonSize.large,
                          onPressed: () => close(false),
                        ),
                      ),
                      Expanded(
                        child: AppButton(
                          label: '빼기',
                          variant: AppButtonVariant.danger,
                          size: AppButtonSize.large,
                          onPressed: () => close(true),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
