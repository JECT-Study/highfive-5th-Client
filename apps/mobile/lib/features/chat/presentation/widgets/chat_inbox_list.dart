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
    this.tab = ChatInboxTab.all,
  });

  final List<ChatInboxItem> items;
  final ValueChanged<String> onOpenRoom;
  final ChatInboxTab tab;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Center(
        key: const ValueKey('chat_inbox_empty'),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.x5),
          child: Text(
            switch (tab) {
              ChatInboxTab.all => '아직 대화가 없어요.\n팀의 문의와 공연 채팅이 여기에 표시돼요.',
              ChatInboxTab.sent => '아직 보낸 문의가 없어요.\n팀에서 보낸 문의가 여기에 표시돼요.',
              ChatInboxTab.received => '아직 받은 문의가 없어요.\n공고에 문의가 오면 여기에 표시돼요.',
              ChatInboxTab.concert => '아직 공연 채팅이 없어요.\n참여 중인 공연의 채팅이 여기에 표시돼요.',
            },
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
          unreadCount: item.unreadCount ?? 0,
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
