import 'package:flutter/material.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/widgets/message/inquiry_list_item.dart';
import '../../../../shared/widgets/message/message_tag.dart';
import '../../models/chat_inbox_item.dart';

class ChatInboxList extends StatelessWidget {
  const ChatInboxList({
    super.key,
    required this.items,
    required this.onOpenRoom,
  });

  final List<ChatInboxItem> items;
  final ValueChanged<String> onOpenRoom;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Center(
        key: const ValueKey('chat_inbox_empty'),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.x5),
          child: Text(
            '아직 대화가 없어요.\n모집 공고에서 문의를 시작해 보세요.',
            textAlign: TextAlign.center,
            style: context.textStyles.body1Regular.copyWith(
              color: context.colors.labelAlternative,
            ),
          ),
        ),
      );
    }
    return ListView.builder(
      key: const PageStorageKey('chat_inbox_list'),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final local = item.updatedAt?.toLocal();
        final hour = local == null
            ? null
            : local.hour % 12 == 0
            ? 12
            : local.hour % 12;
        final minute = local?.minute.toString().padLeft(2, '0');
        return InquiryListItem(
          key: ValueKey('chat_inbox_room_${item.roomId}'),
          name: item.name,
          subtitle: item.subtitle,
          message: item.message,
          time: local == null
              ? ''
              : '${local.hour < 12 ? '오전' : '오후'} $hour:$minute',
          unreadCount: item.unreadCount,
          tag: switch (item.tab) {
            ChatInboxTab.received => MessageTag(
              label: '받은 문의',
              statusLabel: item.statusLabel,
            ),
            ChatInboxTab.sent => MessageTag(
              label: '보낸 문의',
              statusLabel: item.statusLabel,
            ),
            ChatInboxTab.concert || ChatInboxTab.all => null,
          },
          onTap: () => onOpenRoom(item.roomId),
        );
      },
    );
  }
}
