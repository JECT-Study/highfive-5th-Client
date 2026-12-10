import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../models/chat_room.dart';
import '../../models/inquiry_decision.dart';
import '../providers/chat_providers.dart';
import '../view_models/inquiry_decision_view_model.dart';
import '../widgets/chat_status.dart';
import '../widgets/inquiry_decision_panel.dart';
import 'chat_concert_participant_view.dart';
import 'chat_room_view.dart';

/// 문의 채팅에만 참가 결정을 조합한다. 실서비스 공연 라우트는 주입 경계다.
class InquiryChatView extends ConsumerWidget {
  const InquiryChatView({
    super.key,
    required this.roomId,
    required this.onBack,
    required this.onBrowseRecruitments,
    this.onViewPost,
    this.postDetails,
    this.onMore,
    this.onLeft,
    this.demoControls,
    this.onOpenConcert,
  });

  final String roomId;
  final VoidCallback onBack;
  final VoidCallback onBrowseRecruitments;
  final ValueChanged<InquiryTarget>? onViewPost;
  final List<String>? postDetails;
  final VoidCallback? onMore;
  final VoidCallback? onLeft;
  final Widget? demoControls;

  /// 합동 공연 페이지로 가는 경계. 주입되지 않으면 바로가기를 비활성으로 둔다.
  /// fake 세션([demoControls]가 있을 때)만 참여 밴드 데모 화면으로 대신한다.
  final ValueChanged<ConcertMembershipGrant>? onOpenConcert;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(chatRepositoryProvider);
    final command = ref.watch(inquiryDecisionProvider(roomId));

    Widget panel(BuildContext roomContext, ChatRoom room) {
      final decision = room.decision;
      if (decision == null) return const SizedBox.shrink();
      final revision = room.access.roleRevision;
      return Padding(
        padding: decision == InquiryDecision.pending
            ? const EdgeInsets.all(AppSpacing.x5)
            : const EdgeInsets.only(top: AppSpacing.x6),
        child: InquiryDecisionPanel(
          key: ValueKey((repository, room.id)),
          decision: decision,
          applicantName: room.target.applicant.name,
          canDecide: room.access.canDecide,
          busy: command.isLoading,
          onDecision: (decision) {
            if (identical(repository, ref.read(chatRepositoryProvider))) {
              ref
                  .read(inquiryDecisionProvider(room.id).notifier)
                  .decide(decision, expectedRevision: revision);
            }
          },
          onOpenConcert:
              room.membershipGrant == null ||
                  (onOpenConcert == null && demoControls == null)
              ? null
              : () async {
                  final route = ModalRoute.of(roomContext);
                  final grant = await ref
                      .read(inquiryDecisionProvider(room.id).notifier)
                      .membershipGrant();
                  if (!roomContext.mounted ||
                      !identical(
                        repository,
                        ref.read(chatRepositoryProvider),
                      ) ||
                      route?.isCurrent != true ||
                      grant == null) {
                    return;
                  }
                  if (onOpenConcert case final open?) {
                    open(grant);
                  } else {
                    final container = ProviderScope.containerOf(roomContext);
                    await Navigator.of(roomContext).push<void>(
                      MaterialPageRoute(
                        builder: (_) => UncontrolledProviderScope(
                          container: container,
                          child: ChatConcertParticipantView(
                            roomId: room.id,
                            grant: grant,
                          ),
                        ),
                      ),
                    );
                  }
                },
          onBrowseRecruitments: onBrowseRecruitments,
        ),
      );
    }

    return ChatRoomView(
      key: ValueKey((repository, roomId)),
      roomId: roomId,
      onBack: onBack,
      onViewPost: onViewPost,
      postDetails: postDetails,
      onMore: onMore,
      onLeft: onLeft,
      demoControls: demoControls,
      commandStatus: command.hasError
          ? ChatStatus(error: command.error!)
          : null,
      decisionBuilder: (context, room) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (room.decision == InquiryDecision.pending && room.access.canDecide)
            panel(context, room),
        ],
      ),
      resultBuilder: (context, room) => room.decision == InquiryDecision.pending
          ? const SizedBox.shrink()
          : panel(context, room),
    );
  }
}
