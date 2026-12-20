import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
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
      tooltip: '${participant.name} 빼기',
      onPressed: command.submitting || command.deleted
          ? null
          : () async {
              final owner = ConcertManagementFeedback.ownerOf(context);
              final confirmed = await showConcertManagementPopup(
                context,
                ref,
                ShowConfirmPopup(
                  title: local
                      ? '이 세션에서 ${participant.name}를 숨길까요?'
                      : '${participant.name} 밴드를 공연에서 뺄까요?',
                  message: local
                      ? '현재 로그인한 앱의 목록에서만 숨겨요.'
                      : '공연 라인업과 공연 채팅방의 참여 밴드 목록에서 빠져요.',
                  cancelLabel: '취소',
                  confirmLabel: local ? '숨기기' : '빼기',
                  destructive: true,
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
