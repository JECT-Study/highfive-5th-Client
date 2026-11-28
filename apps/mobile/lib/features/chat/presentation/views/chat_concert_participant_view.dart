import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../data/repositories/chat_repository.dart';
import '../../models/chat_room.dart';
import '../../models/inquiry_decision.dart';
import '../providers/chat_providers.dart';
import '../widgets/chat_status.dart';

/// 실제 공연 상세가 연결되지 않은 동안만 사용하는 세션 내 참여 밴드 화면.
/// grant는 라우트에 전달하는 타입이며, 열린 뒤에도 원래 세션·방을 구독한다.
class ChatConcertParticipantView extends ConsumerWidget {
  const ChatConcertParticipantView({
    super.key,
    required this.roomId,
    required this.repository,
    required this.grant,
  });

  final String roomId;
  final ChatRepository repository;
  final ConcertMembershipGrant grant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(chatRepositoryProvider);
    final room = ref.watch(chatRoomProvider(roomId));
    return Scaffold(
      appBar: AppBar(title: const Text('공연 참여 밴드 · 데모')),
      body: !identical(current, repository)
          ? const Center(
              child: ChatStatus(error: ChatException(ChatFailure.sessionEnded)),
            )
          : room.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => Center(child: ChatStatus(error: error)),
              data: (room) {
                if (!identical(room.membershipGrant, grant)) {
                  return const Center(
                    child: ChatStatus(
                      error: ChatException(ChatFailure.forbidden),
                    ),
                  );
                }
                return ListView(
                  key: const ValueKey('demo_concert_participants'),
                  padding: const EdgeInsets.all(AppSpacing.x5),
                  children: [
                    Text(
                      room.target.title,
                      style: context.textStyles.title1Bold,
                    ),
                    const SizedBox(height: AppSpacing.x4),
                    const Text('데모 세션의 참여 밴드예요. 실제 공연이나 서버 권한에는 반영되지 않아요.'),
                    const SizedBox(height: AppSpacing.x6),
                    ListTile(
                      key: ValueKey(grant.hostTeamId),
                      title: Text(room.target.host.name),
                      subtitle: const Text('주최 밴드'),
                    ),
                    ListTile(
                      key: ValueKey(grant.applicantTeamId),
                      title: Text(room.target.applicant.name),
                      subtitle: const Text('참여 밴드'),
                    ),
                  ],
                );
              },
            ),
    );
  }
}
