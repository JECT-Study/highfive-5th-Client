import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/message/chat_list_row.dart';
import '../../models/chat_room.dart';

/// Figma 2216:138416. 375pt 화면에서 왼쪽 56pt는 닫기 영역이다.
class ConcertChatParticipants extends StatelessWidget {
  const ConcertChatParticipants({super.key, required this.room, this.onClose});

  static const _maxPanelWidth = 320.0;

  final ChatRoom room;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final styles = context.textStyles;
    final width =
        (MediaQuery.sizeOf(context).width - AppSpacing.x8 - AppSpacing.x6)
            .clamp(0.0, _maxPanelWidth)
            .toDouble();
    final close = onClose ?? () => Navigator.of(context).pop();
    return Row(
      children: [
        Expanded(
          child: Tooltip(
            message: '참여자 닫기',
            excludeFromSemantics: true,
            child: Semantics(
              label: '참여자 닫기',
              button: true,
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(onTap: close, child: const SizedBox.expand()),
              ),
            ),
          ),
        ),
        Drawer(
          width: width,
          backgroundColor: colors.fillNormal,
          shape: const RoundedRectangleBorder(),
          elevation: 0,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.x5,
                AppSpacing.x5 + AppSpacing.x0_5,
                AppSpacing.x5,
                AppSpacing.x5,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    room.participants.isEmpty
                        ? '참여 팀 ${room.teams.length}팀'
                        : '참여자 ${room.participants.length}명',
                    style: styles.title2SemiBold.copyWith(
                      color: colors.labelNormal,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.x7_5 / 2),
                  Text(
                    '대표자만 채팅 할 수 있어요.',
                    style: styles.caption1Regular.copyWith(
                      color: colors.labelAlternative,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.x7_5),
                  Expanded(
                    child: ListView.separated(
                      padding: EdgeInsets.zero,
                      itemCount: room.teams.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.x7_5),
                      itemBuilder: (context, index) {
                        final team = room.teams[index];
                        return _Team(
                          team: team,
                          isHost: team.id == room.target.host.id,
                          members: room.participants.where(
                            (member) => member.teamId == team.id,
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Team extends StatelessWidget {
  const _Team({
    required this.team,
    required this.isHost,
    required this.members,
  });

  final InquiryTeam team;
  final bool isHost;
  final Iterable<ChatActor> members;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: AppSpacing.x4,
    children: [
      Row(
        spacing: AppSpacing.x2_5,
        children: [
          Flexible(
            child: Text(
              team.name,
              style: context.textStyles.body1SemiBold.copyWith(
                color: context.colors.labelNormal,
              ),
            ),
          ),
          if (isHost) const _RoleBadge(leader: false),
        ],
      ),
      if (members.isNotEmpty)
        Column(
          spacing: AppSpacing.x2_5,
          children: [
            for (final member in members)
              ChatListRow(
                key: ValueKey('concert_participant_${member.id}'),
                name: member.name,
                leaderBadge: member.role == ChatRole.leader
                    ? const _RoleBadge(leader: true)
                    : null,
              ),
          ],
        ),
    ],
  );
}

class _RoleBadge extends StatelessWidget {
  const _RoleBadge({required this.leader});

  final bool leader;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final styles = context.textStyles;
    return Container(
      constraints: BoxConstraints(
        minHeight: leader ? AppSpacing.x5 : AppSpacing.x5 + AppSpacing.x0_5,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.x2,
        vertical: AppSpacing.x1,
      ),
      decoration: BoxDecoration(
        color: leader ? colors.actionFill : colors.fillEmphasis,
        borderRadius: BorderRadius.circular(AppRadius.xs),
      ),
      child: Text(
        leader ? '대표자' : '주최',
        style: (leader ? styles.tag1 : styles.tag2).copyWith(
          color: leader ? colors.actionForeground : colors.labelNormal,
        ),
      ),
    );
  }
}
