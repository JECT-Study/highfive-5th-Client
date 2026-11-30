import 'package:flutter/material.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/message/message_input_bar.dart';

/// 권한은 저장소가 계산하고 화면은 그 결과만 표시한다.
/// Figma 1608:9330 / 1681:11570: 멤버에게는 입력창 자체가 없다.
class ConcertChatFooter extends StatelessWidget {
  const ConcertChatFooter({
    super.key,
    required this.canSend,
    required this.controller,
    required this.onSend,
  });

  final bool canSend;
  final TextEditingController controller;
  final VoidCallback? onSend;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.x5,
          0,
          AppSpacing.x5,
          AppSpacing.x5,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (canSend) ...[
              const AppNotice(
                message: '확정된 내용은 정보, 피드, 일정 탭에 기록해 주세요.',
                icon: AppIcon(AppIcons.exclamation),
              ),
              MessageInputBar(
                key: const ValueKey('concert_chat_composer'),
                controller: controller,
                hintText: '궁금한 점을 입력해 주세요.',
                sendLabel: '메시지 보내기',
                enabled: onSend != null,
                onSend: onSend,
              ),
            ] else
              const AppNotice(
                key: ValueKey('concert_chat_read_only'),
                message: '대표자만 메시지를 보낼 수 있어요.\n하고 싶은 말은 우리 팀 대표자에게 전해주세요.',
                icon: AppIcon(AppIcons.lock),
              ),
          ],
        ),
      ),
    );
  }
}
