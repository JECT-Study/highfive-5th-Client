import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../models/chat_room.dart';

/// Figma 1332:4123. 현재 roster를 그대로 보여 주며 역할 변경 명령은 없다.
class ConcertChatParticipants extends StatelessWidget {
  const ConcertChatParticipants({super.key, required this.room, this.onClose});

  final ChatRoom room;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final styles = context.textStyles;
    Widget badge(String label) => Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.x1_5,
        vertical: AppSpacing.x0_5,
      ),
      decoration: BoxDecoration(
        color: colors.labelStrong,
        borderRadius: BorderRadius.circular(AppRadius.xs),
      ),
      child: Text(
        label,
        style: styles.tag2.copyWith(color: colors.staticWhite),
      ),
    );
    return Drawer(
      // Figma 참여자 패널은 375 화면에서 왼쪽 dim 영역 60을 남긴다.
      width: MediaQuery.sizeOf(context).width - AppSpacing.x5 * 3,
      backgroundColor: colors.backgroundNormal,
      shape: const RoundedRectangleBorder(),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.x5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      room.participants.isEmpty
                          ? '참여 팀 ${room.teams.length}팀'
                          : '참여자 ${room.participants.length}명',
                      style: styles.body1Bold,
                    ),
                  ),
                  AppIconButton(
                    icon: const AppIcon(AppIcons.close),
                    tooltip: '참여자 닫기',
                    onPressed: onClose ?? () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Text(
                '대표자만 채팅할 수 있어요.',
                style: styles.caption1Regular.copyWith(
                  color: colors.labelAssistive,
                ),
              ),
              const SizedBox(height: AppSpacing.x5),
              Expanded(
                child: ListView(
                  children: [
                    for (final team in room.teams) ...[
                      Row(
                        spacing: AppSpacing.x3,
                        children: [
                          Flexible(
                            child: Text(team.name, style: styles.body1Bold),
                          ),
                          if (team.id == room.target.host.id) badge('주최'),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.x2),
                      for (final actor in room.participants.where(
                        (actor) => actor.teamId == team.id,
                      ))
                        Padding(
                          key: ValueKey('concert_participant_${actor.id}'),
                          padding: const EdgeInsets.only(bottom: AppSpacing.x2),
                          child: Row(
                            spacing: AppSpacing.x2_5,
                            children: [
                              CircleAvatar(
                                radius: AppSpacing.x3_5,
                                backgroundColor: colors.lineStrong,
                              ),
                              Flexible(
                                child: Text(
                                  actor.name,
                                  style: styles.caption1Regular,
                                ),
                              ),
                              if (actor.role == ChatRole.leader) badge('대표자'),
                            ],
                          ),
                        ),
                      const SizedBox(height: AppSpacing.x5),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
